"""Password hashing (bcrypt) and signed, expiring access tokens (JWT)."""

import os
import secrets
from datetime import datetime, timedelta, timezone
from pathlib import Path

import bcrypt
import jwt

ALGORITHM = "HS256"
TOKEN_LIFETIME = timedelta(days=7)
KEY_FILE = Path(__file__).with_name(".secret_key")


def _load_secret() -> str:
    """Use TODO_SECRET_KEY if set, otherwise create a random key once and reuse it."""
    if key := os.getenv("TODO_SECRET_KEY"):
        return key
    if not KEY_FILE.exists():
        KEY_FILE.write_text(secrets.token_hex(32))
    return KEY_FILE.read_text().strip()


SECRET_KEY = _load_secret()


def hash_password(password: str) -> str:
    return bcrypt.hashpw(password.encode(), bcrypt.gensalt()).decode()


def verify_password(password: str, password_hash: str) -> bool:
    return bcrypt.checkpw(password.encode(), password_hash.encode())


def create_token(user_id: int) -> str:
    expires = datetime.now(timezone.utc) + TOKEN_LIFETIME
    return jwt.encode({"sub": str(user_id), "exp": expires}, SECRET_KEY, algorithm=ALGORITHM)


def read_token(token: str) -> int | None:
    """Returns the user id, or None if the token is forged, malformed or expired."""
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        return int(payload["sub"])
    except (jwt.PyJWTError, KeyError, ValueError):
        return None
