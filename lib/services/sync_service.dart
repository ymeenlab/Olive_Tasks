import '../models/task_model.dart';
import '../models/user_model.dart';
import 'api_service.dart';
import 'local_db_service.dart';

enum SyncStatus { online, offline, localAccount, expired, error }

/// Offline-first rules: SQLite is written first, the server is updated when possible.
class SyncService {
  SyncService(this.db, this.api);

  final LocalDbService db;
  final ApiService api;

  Future<SyncStatus> _queue = Future.value(SyncStatus.online);

  Future<AppUser> signup(String name, String email, String password) async {
    String? token;
    try {
      token = (await api.signup(name, email, password)).token;
    } on ApiOffline {
      if (await db.findUser(email) != null) {
        throw const ApiException(409, 'This email is already registered on this device');
      }
    }
    final existing = await db.findUser(email);
    final user = await db.saveUser(name: name, email: email, password: password, token: token);
    if (existing != null) await db.requeueAll(user.id);
    await db.startSession(user.id);
    return user;
  }

  Future<AppUser> login(String email, String password) async {
    final cached = await db.findUser(email);
    // The cached account, but only if the typed password matches it.
    final known = cached != null && hashPassword(password, cached.salt) == cached.passwordHash
        ? cached
        : null;

    String name;
    String? token;
    try {
      try {
        final result = await api.login(email, password);
        name = result.name;
        token = result.token;
      } on ApiException catch (error) {
        // Account made offline (or server database reset): register it now.
        if (error.status != 401 || known == null) rethrow;
        try {
          token = (await api.signup(known.name, email, password)).token;
        } on ApiException catch (signupError) {
          if (signupError.status == 409) throw error;
          rethrow;
        }
        name = known.name;
        await db.requeueAll(known.id);
      }
    } on ApiOffline {
      if (known == null) {
        throw const ApiException(
          401,
          'Server unreachable. Offline login needs an account already used on this device.',
        );
      }
      name = known.name;
      token = known.token;
    }

    final user = await db.saveUser(name: name, email: email, password: password, token: token);
    await db.startSession(user.id);
    return user;
  }

  Future<void> logout() => db.endSession();

  /// Runs one sync at a time, in the order requested.
  Future<SyncStatus> sync(AppUser user) => _queue = _queue.then((_) => _sync(user));

  Future<SyncStatus> _sync(AppUser user) async {
    final token = user.token;
    if (token == null) return SyncStatus.localAccount;
    try {
      for (final task in await db.pendingTasks(user.id)) {
        await _push(token, task);
      }
      await db.applyServerTasks(user.id, await api.fetchTasks(token, user.id));
      return SyncStatus.online;
    } on ApiOffline {
      return SyncStatus.offline;
    } on ApiException catch (error) {
      return error.status == 401 ? SyncStatus.expired : SyncStatus.error;
    } catch (_) {
      return SyncStatus.error;
    }
  }

  Future<void> _push(String token, Task task) async {
    final serverId = task.serverId;
    if (task.syncState == SyncState.pendingDelete) {
      if (serverId != null) {
        try {
          await api.deleteTask(token, serverId);
        } on ApiException catch (error) {
          if (error.status != 404) rethrow;
        }
      }
      await db.purge(task.id!);
      return;
    }

    if (serverId != null) {
      try {
        await api.updateTask(token, task);
        await db.markSynced(task, serverId);
        return;
      } on ApiException catch (error) {
        if (error.status != 404) rethrow; // 404: recreate it below.
      }
    }
    await db.markSynced(task, await api.createTask(token, task));
  }
}
