"""SQLite repository. All SQL lives here, so moving to PostgreSQL only changes this file."""

import os
import sqlite3
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path

from models import TaskRecord, UserRecord

DEFAULT_DB = Path(__file__).with_name("tasks.db")

SCHEMA = """
CREATE TABLE IF NOT EXISTS users (
    id            INTEGER PRIMARY KEY AUTOINCREMENT,
    name          TEXT NOT NULL,
    email         TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    created_at    TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS tasks (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id     INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    client_uid  TEXT NOT NULL,
    title       TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    priority    INTEGER NOT NULL DEFAULT 1 CHECK (priority BETWEEN 0 AND 2),
    is_done     INTEGER NOT NULL DEFAULT 0 CHECK (is_done IN (0, 1)),
    due_date    TEXT,
    updated_at  TEXT NOT NULL,
    UNIQUE (user_id, client_uid)
);
CREATE INDEX IF NOT EXISTS idx_tasks_user_title ON tasks (user_id, title);
"""


def _now() -> str:
    return datetime.now(timezone.utc).isoformat()


class Repository:
    def __init__(self, path: str | os.PathLike | None = None) -> None:
        self.path = str(path or os.getenv("TODO_DB_PATH") or DEFAULT_DB)
        with self._connect() as db:
            db.executescript(SCHEMA)

    @contextmanager
    def _connect(self):
        db = sqlite3.connect(self.path, timeout=10)
        db.row_factory = sqlite3.Row
        db.execute("PRAGMA foreign_keys = ON")
        try:
            yield db
            db.commit()
        finally:
            db.close()

    # Users

    def create_user(self, name: str, email: str, password_hash: str) -> UserRecord | None:
        """Returns None when the email is already registered."""
        try:
            with self._connect() as db:
                cur = db.execute(
                    "INSERT INTO users (name, email, password_hash, created_at) VALUES (?, ?, ?, ?)",
                    (name, email, password_hash, _now()),
                )
                return UserRecord(cur.lastrowid, name, email, password_hash)
        except sqlite3.IntegrityError:
            return None

    def find_user_by_email(self, email: str) -> UserRecord | None:
        return self._find_user("email", email)

    def find_user_by_id(self, user_id: int) -> UserRecord | None:
        return self._find_user("id", user_id)

    def _find_user(self, column: str, value) -> UserRecord | None:
        # `column` is only ever one of the two literals above, never user input.
        with self._connect() as db:
            row = db.execute(
                f"SELECT id, name, email, password_hash FROM users WHERE {column} = ?", (value,)
            ).fetchone()
        return UserRecord(**dict(row)) if row else None

    # Tasks (every query is scoped to the owner)

    @staticmethod
    def _to_task(row: sqlite3.Row) -> TaskRecord:
        data = dict(row)
        data["is_done"] = bool(data["is_done"])
        return TaskRecord(**data)

    def list_tasks(self, user_id: int, query: str | None = None) -> list[TaskRecord]:
        sql = "SELECT * FROM tasks WHERE user_id = ?"
        params: list = [user_id]
        if query and query.strip():
            escaped = query.strip().replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_")
            sql += " AND (title LIKE ? ESCAPE '\\' OR description LIKE ? ESCAPE '\\')"
            params += [f"%{escaped}%"] * 2
        sql += " ORDER BY is_done, priority DESC, id DESC"
        with self._connect() as db:
            return [self._to_task(row) for row in db.execute(sql, params)]

    def get_task(self, user_id: int, task_id: int) -> TaskRecord | None:
        with self._connect() as db:
            row = db.execute(
                "SELECT * FROM tasks WHERE id = ? AND user_id = ?", (task_id, user_id)
            ).fetchone()
        return self._to_task(row) if row else None

    def save_task(self, user_id: int, data: dict) -> TaskRecord:
        """Insert, or overwrite the row with the same client_uid, so a retried POST never duplicates."""
        with self._connect() as db:
            db.execute(
                """
                INSERT INTO tasks (user_id, client_uid, title, description, priority, is_done, due_date, updated_at)
                VALUES (:user_id, :client_uid, :title, :description, :priority, :is_done, :due_date, :updated_at)
                ON CONFLICT (user_id, client_uid) DO UPDATE SET
                    title = excluded.title, description = excluded.description,
                    priority = excluded.priority, is_done = excluded.is_done,
                    due_date = excluded.due_date, updated_at = excluded.updated_at
                """,
                {**data, "user_id": user_id, "updated_at": _now()},
            )
            row = db.execute(
                "SELECT * FROM tasks WHERE user_id = ? AND client_uid = ?",
                (user_id, data["client_uid"]),
            ).fetchone()
        return self._to_task(row)

    def update_task(self, user_id: int, task_id: int, changes: dict) -> TaskRecord | None:
        allowed = {"title", "description", "priority", "is_done", "due_date"}
        fields = {key: value for key, value in changes.items() if key in allowed}
        fields["updated_at"] = _now()
        assignments = ", ".join(f"{key} = :{key}" for key in fields)
        with self._connect() as db:
            cur = db.execute(
                f"UPDATE tasks SET {assignments} WHERE id = :task_id AND user_id = :user_id",
                {**fields, "task_id": task_id, "user_id": user_id},
            )
        return self.get_task(user_id, task_id) if cur.rowcount else None

    def delete_task(self, user_id: int, task_id: int) -> bool:
        with self._connect() as db:
            cur = db.execute("DELETE FROM tasks WHERE id = ? AND user_id = ?", (task_id, user_id))
        return cur.rowcount > 0
