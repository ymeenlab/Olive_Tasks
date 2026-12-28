/// What the server still has to be told about a row. Stored as the enum index.
enum SyncState { synced, pendingCreate, pendingUpdate, pendingDelete }

class Task {
  const Task({
    this.id,
    this.serverId,
    required this.userId,
    required this.clientUid,
    required this.title,
    this.description = '',
    this.priority = 1,
    this.isDone = false,
    this.dueDate,
    required this.updatedAt,
    this.syncState = SyncState.pendingCreate,
  });

  final int? id;
  final int? serverId;
  final int userId;
  final String clientUid;
  final String title;
  final String description;
  final int priority; // 0 low, 1 medium, 2 high
  final bool isDone;
  final String? dueDate; // yyyy-MM-dd
  final String updatedAt;
  final SyncState syncState;

  static const priorityLabels = ['Low', 'Medium', 'High'];

  factory Task.fromMap(Map<String, Object?> map) => Task(
        id: map['id'] as int,
        serverId: map['server_id'] as int?,
        userId: map['user_id'] as int,
        clientUid: map['client_uid'] as String,
        title: map['title'] as String,
        description: map['description'] as String,
        priority: map['priority'] as int,
        isDone: map['is_done'] == 1,
        dueDate: map['due_date'] as String?,
        updatedAt: map['updated_at'] as String,
        syncState: SyncState.values[map['sync_state'] as int],
      );

  factory Task.fromJson(Map<String, dynamic> json, int userId) => Task(
        serverId: json['id'] as int,
        userId: userId,
        clientUid: json['client_uid'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        priority: json['priority'] as int,
        isDone: json['is_done'] as bool,
        dueDate: json['due_date'] as String?,
        updatedAt: json['updated_at'] as String,
        syncState: SyncState.synced,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'server_id': serverId,
        'user_id': userId,
        'client_uid': clientUid,
        'title': title,
        'description': description,
        'priority': priority,
        'is_done': isDone ? 1 : 0,
        'due_date': dueDate,
        'updated_at': updatedAt,
        'sync_state': syncState.index,
      };

  Map<String, Object?> toJson() => {
        'client_uid': clientUid,
        'title': title,
        'description': description,
        'priority': priority,
        'is_done': isDone,
        'due_date': dueDate,
      };
}
