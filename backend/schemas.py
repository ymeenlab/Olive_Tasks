"""Pydantic request and response shapes. Invalid input is rejected with HTTP 422."""

from datetime import date

from pydantic import BaseModel, ConfigDict, Field, field_validator

EMAIL_PATTERN = r"^[^@\s]+@[^@\s]+\.[^@\s]{2,}$"


class Credentials(BaseModel):
    email: str = Field(max_length=120, pattern=EMAIL_PATTERN)
    password: str = Field(min_length=8, max_length=72)

    @field_validator("email", mode="before")
    @classmethod
    def normalise_email(cls, value):
        return value.strip().lower() if isinstance(value, str) else value

    @field_validator("password")
    @classmethod
    def fits_bcrypt(cls, value: str) -> str:
        if len(value.encode()) > 72:
            raise ValueError("password must be at most 72 bytes")
        return value


class SignupRequest(Credentials):
    name: str = Field(min_length=2, max_length=60)

    @field_validator("name", mode="before")
    @classmethod
    def trim_name(cls, value):
        return value.strip() if isinstance(value, str) else value


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    name: str
    email: str


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut


class TaskFields(BaseModel):
    title: str = Field(min_length=1, max_length=100)
    description: str = Field(default="", max_length=500)
    priority: int = Field(default=1, ge=0, le=2)
    is_done: bool = False
    due_date: date | None = None

    @field_validator("title", "description", mode="before")
    @classmethod
    def trim_text(cls, value):
        return value.strip() if isinstance(value, str) else value


class TaskCreate(TaskFields):
    client_uid: str = Field(min_length=8, max_length=64)


class TaskUpdate(TaskFields):
    """PUT replaces the whole editable part of a task."""


class TaskOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    client_uid: str
    title: str
    description: str
    priority: int
    is_done: bool
    due_date: date | None
    updated_at: str
