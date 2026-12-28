---
title: "Olive Tasks: An Offline-First To-Do Application"
subtitle: "MNS University of Agriculture, Multan, Institute of Computing"
---

| Field | Details |
|:--------------|:------------------------------------------|
| Name | ______________________________ |
| Roll Number | ______________________________ |
| Semester | 7th Semester BSIT |
| Course Name | Mobile Application Development |
| Course Code | ______________________________ |
| Instructor | ______________________________ |

# 1. Overview

Olive Tasks is an individual semester project for managing personal tasks. A user can sign up, log in, and add, edit, complete, search and delete tasks. The client is written in Flutter (Dart, Material 3) with an olive and beige theme, and the server is a Python FastAPI service. Every change is saved in SQLite on the device first, so the app remains usable without a network and synchronises later.

The design has four layers. Screens handle input and display. `SyncService` decides when to use the network. `LocalDbService` and `ApiService` deal with SQLite and HTTP respectively. On the server, FastAPI routes validate requests and call a repository class that owns all SQL.

# 2. Activity and Widget Lifecycle

A Flutter app on Android normally runs inside a single Activity, and screens are widgets drawn within it. Two lifecycles therefore exist: that of each `StatefulWidget`'s `State` object, and that of the whole application, reported through `WidgetsBindingObserver`. The mapping below is approximate, because Flutter's states do not correspond one to one with Android callbacks.

| Android Activity | Flutter equivalent | Use in this app |
|:------------|:----------------------|:----------------------------|
| `onCreate` | `initState` | Register observer, load tasks |
| `onStart` | `didChangeDependencies`, `build` | Read theme and screen size |
| `onResume` | `AppLifecycleState.resumed` | Synchronise with the server |
| `onPause` | `inactive` | Logged |
| `onStop` | `hidden`, then `paused` | Logged |
| `onDestroy` | `dispose`; `detached` | Remove observer, free controllers |

`initState` runs once per `State` object, `build` may run many times, and `dispose` is the final call. A widget removed from the tree receives `deactivate` before `dispose`. I placed the logging in a reusable mixin, `LifecycleObserverMixin`, used by the home screen and the task form. Its entries appear in the console and in the in-app *Lifecycle log* menu, which allows the behaviour to be shown on a phone without a computer.

# 3. Database Design

## 3.1 Entity relationship

One user owns zero or many tasks (`users.id` 1 : N `tasks.user_id`). The device also keeps a one-row `session` table that references the logged-in user, and a `settings` table for the server address.

## 3.2 Device schema (SQLite through `sqflite`)

```sql
CREATE TABLE users (
  id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
  email TEXT NOT NULL UNIQUE, password_hash TEXT NOT NULL,
  salt TEXT NOT NULL, token TEXT );

CREATE TABLE tasks (
  id INTEGER PRIMARY KEY AUTOINCREMENT, server_id INTEGER,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  client_uid TEXT NOT NULL, title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  priority INTEGER NOT NULL DEFAULT 1,
  is_done INTEGER NOT NULL DEFAULT 0,
  due_date TEXT, updated_at TEXT NOT NULL,
  sync_state INTEGER NOT NULL DEFAULT 1,
  UNIQUE (user_id, client_uid) );

CREATE INDEX idx_tasks_user_title ON tasks (user_id, title);

CREATE TABLE session (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE );

CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);
```

The server has `users` and `tasks` tables with the same core columns. It has no `server_id`, `sync_state` or `salt` (bcrypt stores its salt inside the hash), and adds `CHECK` constraints on `priority` and `is_done`.

## 3.3 Indexing and search

The composite index begins with `user_id`, so SQLite can narrow a query to one user's rows. The search itself uses `LIKE '%text%'`; a leading wildcard prevents the index from being used to match the title, so the remaining rows are scanned. This is acceptable for a personal task list. SQLite's FTS5 extension would be the next step for large data. User input is passed as a bound parameter, and `%` and `_` are escaped.

# 4. Front-End and Back-End Connectivity

| Method and path | Purpose | Success |
|:--------------------|:----------------------------------|:------|
| `POST /auth/signup` | Create account and return token | 201 |
| `POST /auth/login` | Check password and return token | 200 |
| `GET /tasks?q=` | List or search own tasks | 200 |
| `POST /tasks` | Create a task | 201 |
| `PUT /tasks/{id}` | Replace editable fields | 200 |
| `DELETE /tasks/{id}` | Remove a task | 204 |

**Request flow.** The form validates input, the row is written to SQLite, and `SyncService` then sends pending rows as JSON with an `Authorization: Bearer` header. FastAPI decodes the token, Pydantic validates the body, and the repository runs a parameterised query limited to that user. After uploading, the client downloads the task list and merges it.

**Validation** happens twice: in Flutter for immediate feedback, and in Pydantic because a server cannot trust its clients. Invalid data returns 422, a bad token 401 and a duplicate email 409.

**Offline fallback.** Each row carries a `sync_state` (synced, pending create, pending update or pending delete). A connection failure or six-second timeout leaves the state unchanged for the next attempt. Retrying a create cannot duplicate a task because the server treats `client_uid` as unique for each user. Rows with unsent changes are not overwritten by the download; for synced rows the server copy wins. Offline login is possible only for an account already stored on the device.

**Security.** The server stores bcrypt hashes and issues JWTs that expire after seven days. The device keeps a salted, iterated SHA-256 hash for offline login. Open CORS, local HTTP and token storage in SQLite are simplifications for a demonstration and would be changed before release.

# 5. Key Code Walkthrough

**Serialised synchronisation.** A button press and an app resume could start two uploads together. Chaining each run onto the previous one prevents this:

```dart
Future<SyncStatus> sync(AppUser user) =>
    _queue = _queue.then((_) => _sync(user));
```

**Protecting edits made during an upload.** A row is marked synced only if its timestamp still equals the one that was sent:

```sql
UPDATE tasks SET server_id = ?, sync_state = CASE
  WHEN sync_state = ? THEN sync_state   -- deleted meanwhile
  WHEN updated_at = ? THEN ?            -- unchanged: synced
  ELSE ? END                            -- edited: pending update
WHERE id = ?
```

**Ownership check on the server.** The user id comes from the verified token, never from the request body, so one user cannot change another's task:

```python
cur = db.execute(
    f"UPDATE tasks SET {assignments} "
    "WHERE id = :task_id AND user_id = :user_id",
    {**fields, "task_id": task_id, "user_id": user_id},
)
```

The column names in `assignments` come from a fixed allow-list, and all values are bound parameters.

**Lifecycle hook.** The home screen refreshes when the app returns to the foreground:

```dart
@override
void didChangeAppLifecycleState(AppLifecycleState state) {
  logLifecycle('app ${state.name}');
  if (state == AppLifecycleState.resumed) onAppResumed();
}
```

# 6. Screenshots

Replace each box with a screenshot from the running app.

| | |
|:------------------------------:|:------------------------------:|
| [Insert screenshot]| [Insert screenshot]|
| Fig. 1. Login validation | Fig. 2. Sign-up password mismatch |
| [Insert screenshot]| [Insert screenshot]|
| Fig. 3. Home, empty state | Fig. 4. Add-task form |
| [Insert screenshot]| [Insert screenshot]|
| Fig. 5. Task list | Fig. 6. Search results |
| [Insert screenshot]| [Insert screenshot]|
| Fig. 7. Offline banner | Fig. 8. Lifecycle log |

# References

[1] Flutter, "Flutter documentation." [Online]. Available: https://docs.flutter.dev. Accessed: ________.

[2] Dart, "Dart documentation." [Online]. Available: https://dart.dev/guides. Accessed: ________.

[3] FastAPI, "FastAPI documentation." [Online]. Available: https://fastapi.tiangolo.com. Accessed: ________.

[4] SQLite, "SQLite documentation." [Online]. Available: https://sqlite.org/docs.html. Accessed: ________.

[5] Tekartik, "sqflite package." [Online]. Available: https://pub.dev/packages/sqflite. Accessed: ________.
