"""Plain records returned by the repository."""

from dataclasses import dataclass


@dataclass(frozen=True)
class UserRecord:
    id: int
    name: str
    email: str
    password_hash: str


@dataclass(frozen=True)
class TaskRecord:
    id: int
    user_id: int
    client_uid: str
    title: str
    description: str
    priority: int
    is_done: bool
    due_date: str | None
    updated_at: str
