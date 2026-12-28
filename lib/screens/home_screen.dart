import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../models/user_model.dart';
import '../services/local_db_service.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/lifecycle_observer_mixin.dart';
import '../widgets/server_dialog.dart';
import 'task_form_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.sync, required this.user, required this.onLogout});

  final SyncService sync;
  final AppUser user;
  final VoidCallback onLogout;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver, LifecycleObserverMixin<HomeScreen> {
  final _search = TextEditingController();
  List<Task> _tasks = [];
  bool? _doneFilter; // null = all
  bool _loading = true;
  SyncStatus? _status;
  int _loadCount = 0;

  LocalDbService get _db => widget.sync.db;

  @override
  String get screenName => 'Home';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void onAppResumed() => _refresh();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Reads SQLite. Fast and works without a network.
  Future<void> _load() async {
    final request = ++_loadCount;
    final tasks = await _db.tasks(widget.user.id, query: _search.text, done: _doneFilter);
    // Ignore a slow, outdated search result.
    if (!mounted || request != _loadCount) return;
    setState(() {
      _tasks = tasks;
      _loading = false;
    });
  }

  /// Shows cached rows first, then exchanges changes with the server.
  Future<void> _refresh() async {
    await _load();
    final status = await widget.sync.sync(widget.user);
    if (!mounted) return;
    setState(() => _status = status);
    await _load();
  }

  Future<void> _openForm([Task? task]) async {
    final draft = await showTaskForm(context, task: task);
    if (draft == null) return;
    if (task == null) {
      await _db.addTask(Task(
        userId: widget.user.id,
        clientUid: randomHex(16),
        title: draft.title,
        description: draft.description,
        priority: draft.priority,
        dueDate: draft.dueDate,
        updatedAt: DateTime.now().toUtc().toIso8601String(),
      ));
    } else {
      await _db.editTask(
        task.id!,
        title: draft.title,
        description: draft.description,
        priority: draft.priority,
        isDone: task.isDone,
        dueDate: draft.dueDate,
      );
    }
    await _refresh();
  }

  Future<void> _toggle(Task task) async {
    await _db.editTask(
      task.id!,
      title: task.title,
      description: task.description,
      priority: task.priority,
      isDone: !task.isDone,
      dueDate: task.dueDate,
    );
    await _refresh();
  }

  Future<void> _delete(Task task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text(task.title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    await _db.markDeleted(task.id!);
    await _refresh();
  }

  void _showLifecycleLog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Lifecycle log'),
        content: SizedBox(
          width: 320,
          height: 360,
          child: ListView(
            children: [
              for (final entry in LifecycleObserverMixin.entries.reversed) Text(entry),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );
  }

  Future<void> _onMenu(String choice) async {
    switch (choice) {
      case 'server':
        await showServerDialog(context, widget.sync);
        await _refresh();
      case 'log':
        _showLifecycleLog();
      case 'logout':
        widget.onLogout();
    }
  }

  String get _statusText => switch (_status) {
        null => 'Syncing…',
        SyncStatus.online => 'Synced with server',
        SyncStatus.offline => 'Offline: changes are saved on this device',
        SyncStatus.localAccount => 'Offline account: log out and log in to sync',
        SyncStatus.expired => 'Session expired: log out and log in again',
        SyncStatus.error => 'Sync failed: will retry on refresh',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.user.name}’s tasks', overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(tooltip: 'Sync now', icon: const Icon(Icons.sync), onPressed: _refresh),
          PopupMenuButton<String>(
            onSelected: _onMenu,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'server', child: Text('Server address')),
              PopupMenuItem(value: 'log', child: Text('Lifecycle log')),
              PopupMenuItem(value: 'logout', child: Text('Log out')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add task'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                color: AppColors.sand,
                padding: const EdgeInsets.all(6),
                child: Text(_statusText, textAlign: TextAlign.center),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => _load(),
                  decoration: InputDecoration(
                    hintText: 'Search title or description',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _search.clear();
                        _load();
                      },
                    ),
                  ),
                ),
              ),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'all', label: Text('All')),
                  ButtonSegment(value: 'active', label: Text('Active')),
                  ButtonSegment(value: 'done', label: Text('Done')),
                ],
                selected: {_doneFilter == null ? 'all' : (_doneFilter! ? 'done' : 'active')},
                onSelectionChanged: (value) {
                  _doneFilter = value.first == 'all' ? null : value.first == 'done';
                  _load();
                },
              ),
              Expanded(child: RefreshIndicator(onRefresh: _refresh, child: _buildList())),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_tasks.isEmpty) {
      final filtered = _search.text.trim().isNotEmpty || _doneFilter != null;
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 60),
          const Icon(Icons.checklist, size: 64, color: AppColors.sage),
          const SizedBox(height: 12),
          Text(
            filtered ? 'No matching tasks' : 'No tasks yet. Tap “Add task”.',
            textAlign: TextAlign.center,
          ),
        ],
      );
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
      itemCount: _tasks.length,
      itemBuilder: (context, index) {
        final task = _tasks[index];
        final details = [
          if (task.description.isNotEmpty) task.description,
          [
            '${Task.priorityLabels[task.priority]} priority',
            if (task.dueDate != null) 'due ${task.dueDate}',
            if (task.syncState != SyncState.synced) 'not synced',
          ].join(' · '),
        ].join('\n');
        return Card(
          key: ValueKey(task.clientUid),
          child: ListTile(
            onTap: () => _openForm(task),
            leading: Checkbox(value: task.isDone, onChanged: (_) => _toggle(task)),
            title: Text(
              task.title,
              style: TextStyle(decoration: task.isDone ? TextDecoration.lineThrough : null),
            ),
            subtitle: Text(details, maxLines: 3, overflow: TextOverflow.ellipsis),
            trailing: IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline, color: AppColors.danger),
              onPressed: () => _delete(task),
            ),
          ),
        );
      },
    );
  }
}
