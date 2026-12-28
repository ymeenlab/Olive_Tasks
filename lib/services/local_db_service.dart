import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/task_model.dart';
import '../models/user_model.dart';

String randomHex(int bytes) {
  final random = Random.secure();
  return List.generate(bytes, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

/// Salted, repeated SHA-256 used only to allow offline login on this device.
String hashPassword(String password, String salt) {
  var digest = sha256.convert(utf8.encode('$salt:$password'));
  for (var round = 0; round < 10000; round++) {
    digest = sha256.convert([...digest.bytes, ...utf8.encode(salt)]);
  }
  return digest.toString();
}

class LocalDbService {
  Future<Database>? _opening;

  Future<Database> get _db => _opening ??= _open();

  Future<Database> _open() async {
    final path = kIsWeb ? 'olive_tasks.db' : p.join(await getDatabasesPath(), 'olive_tasks.db');
    return openDatabase(
      path,
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            email TEXT NOT NULL UNIQUE,
            password_hash TEXT NOT NULL,
            salt TEXT NOT NULL,
            token TEXT
          )''');
        await db.execute('''
          CREATE TABLE tasks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            server_id INTEGER,
            user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            client_uid TEXT NOT NULL,
            title TEXT NOT NULL,
            description TEXT NOT NULL DEFAULT '',
            priority INTEGER NOT NULL DEFAULT 1,
            is_done INTEGER NOT NULL DEFAULT 0,
            due_date TEXT,
            updated_at TEXT NOT NULL,
            sync_state INTEGER NOT NULL DEFAULT 1,
            UNIQUE (user_id, client_uid)
          )''');
        await db.execute('CREATE INDEX idx_tasks_user_title ON tasks (user_id, title)');
        // One-row table that remembers who is logged in.
        await db.execute('''
          CREATE TABLE session (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE
          )''');
        await db.execute('CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
      },
    );
  }

  // Settings

  Future<String?> readSetting(String key) async {
    final rows = await (await _db).query('settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> writeSetting(String key, String value) async {
    await (await _db).insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Users and session

  Future<AppUser?> findUser(String email) async {
    final rows = await (await _db).query('users', where: 'email = ?', whereArgs: [email]);
    return rows.isEmpty ? null : AppUser.fromMap(rows.first);
  }

  /// Creates the account, or refreshes it while keeping its id (and therefore its tasks).
  Future<AppUser> saveUser({
    required String name,
    required String email,
    required String password,
    String? token,
  }) async {
    final db = await _db;
    final salt = randomHex(16);
    final values = {
      'name': name,
      'email': email,
      'password_hash': hashPassword(password, salt),
      'salt': salt,
      'token': token,
    };
    final existing = await findUser(email);
    if (existing == null) {
      await db.insert('users', values);
    } else {
      await db.update('users', values, where: 'id = ?', whereArgs: [existing.id]);
    }
    return (await findUser(email))!;
  }

  Future<AppUser?> currentUser() async {
    final rows = await (await _db).rawQuery(
      'SELECT users.* FROM users JOIN session ON session.user_id = users.id',
    );
    return rows.isEmpty ? null : AppUser.fromMap(rows.first);
  }

  Future<void> startSession(int userId) async {
    await (await _db).insert(
      'session',
      {'id': 1, 'user_id': userId},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> endSession() async {
    await (await _db).delete('session');
  }

  // Tasks

  Future<List<Task>> tasks(int userId, {String query = '', bool? done}) async {
    final where = <String>['user_id = ?', 'sync_state != ?'];
    final args = <Object?>[userId, SyncState.pendingDelete.index];
    final text = query.trim();
    if (text.isNotEmpty) {
      final escaped = text.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_');
      where.add("(title LIKE ? ESCAPE '\\' OR description LIKE ? ESCAPE '\\')");
      args.addAll(['%$escaped%', '%$escaped%']);
    }
    if (done != null) {
      where.add('is_done = ?');
      args.add(done ? 1 : 0);
    }
    final rows = await (await _db).query(
      'tasks',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'is_done, priority DESC, id DESC',
    );
    return rows.map(Task.fromMap).toList();
  }

  Future<void> addTask(Task task) async {
    await (await _db).insert('tasks', task.toMap());
  }

  /// Saves an edit. A row the server has never seen stays "pending create".
  Future<void> editTask(
    int id, {
    required String title,
    required String description,
    required int priority,
    required bool isDone,
    required String? dueDate,
  }) async {
    await (await _db).rawUpdate(
      '''
      UPDATE tasks SET title = ?, description = ?, priority = ?, is_done = ?, due_date = ?,
        updated_at = ?, sync_state = CASE WHEN server_id IS NULL THEN ? ELSE ? END
      WHERE id = ?''',
      [
        title,
        description,
        priority,
        isDone ? 1 : 0,
        dueDate,
        DateTime.now().toUtc().toIso8601String(),
        SyncState.pendingCreate.index,
        SyncState.pendingUpdate.index,
        id,
      ],
    );
  }

  /// Hides the row at once; it is removed for good after the server agrees.
  Future<void> markDeleted(int id) async {
    await (await _db).update(
      'tasks',
      {'sync_state': SyncState.pendingDelete.index},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> purge(int id) async {
    await (await _db).delete('tasks', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Task>> pendingTasks(int userId) async {
    final rows = await (await _db).query(
      'tasks',
      where: 'user_id = ? AND sync_state != ?',
      whereArgs: [userId, SyncState.synced.index],
      orderBy: 'id',
    );
    return rows.map(Task.fromMap).toList();
  }

  /// Records the server id. If the row changed while uploading, it stays pending.
  Future<void> markSynced(Task sent, int serverId) async {
    await (await _db).rawUpdate(
      '''
      UPDATE tasks SET server_id = ?, sync_state = CASE
        WHEN sync_state = ? THEN sync_state
        WHEN updated_at = ? THEN ?
        ELSE ? END
      WHERE id = ?''',
      [
        serverId,
        SyncState.pendingDelete.index,
        sent.updatedAt,
        SyncState.synced.index,
        SyncState.pendingUpdate.index,
        sent.id,
      ],
    );
  }

  /// Merges the server list. Rows with unsent local changes are left alone.
  Future<void> applyServerTasks(int userId, List<Task> remote) async {
    await (await _db).transaction((txn) async {
      final rows = await txn.query('tasks', where: 'user_id = ?', whereArgs: [userId]);
      final local = {for (final row in rows) row['client_uid'] as String: Task.fromMap(row)};

      for (final task in remote) {
        final existing = local.remove(task.clientUid);
        if (existing == null) {
          await txn.insert('tasks', task.toMap());
        } else if (existing.syncState == SyncState.synced) {
          await txn.update('tasks', task.toMap(), where: 'id = ?', whereArgs: [existing.id]);
        }
      }
      // Whatever is left and already synced was deleted on the server.
      for (final gone in local.values.where((t) => t.syncState == SyncState.synced)) {
        await txn.delete('tasks', where: 'id = ?', whereArgs: [gone.id]);
      }
    });
  }

  /// Used when the server has a new, empty account: upload everything again.
  Future<void> requeueAll(int userId) async {
    final db = await _db;
    await db.delete(
      'tasks',
      where: 'user_id = ? AND sync_state = ?',
      whereArgs: [userId, SyncState.pendingDelete.index],
    );
    await db.update(
      'tasks',
      {'server_id': null, 'sync_state': SyncState.pendingCreate.index},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }
}
