"""Olive Tasks REST API. Run from this folder: uvicorn main:app --host 0.0.0.0 --port 8000"""

from pathlib import Path

from fastapi import Depends, FastAPI, HTTPException, Query, Response, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from fastapi.staticfiles import StaticFiles

import auth
from database import Repository
from models import UserRecord
from schemas import (
    Credentials,
    SignupRequest,
    TaskCreate,
    TaskOut,
    TaskUpdate,
    TokenOut,
    UserOut,
)

app = FastAPI(title="Olive Tasks API", version="1.0.0")
# Open CORS keeps the classroom demo simple; restrict the origins before any real deployment.
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])

repo = Repository()
bearer = HTTPBearer(auto_error=False)


def current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
) -> UserRecord:
    user_id = auth.read_token(credentials.credentials) if credentials else None
    user = repo.find_user_by_id(user_id) if user_id is not None else None
    if user is None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Please log in again")
    return user


def _session(user: UserRecord) -> TokenOut:
    return TokenOut(access_token=auth.create_token(user.id), user=UserOut.model_validate(user))


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/auth/signup", response_model=TokenOut, status_code=201)
def signup(body: SignupRequest):
    user = repo.create_user(body.name, body.email, auth.hash_password(body.password))
    if user is None:
        raise HTTPException(status.HTTP_409_CONFLICT, "This email is already registered")
    return _session(user)


@app.post("/auth/login", response_model=TokenOut)
def login(body: Credentials):
    user = repo.find_user_by_email(body.email)
    if user is None or not auth.verify_password(body.password, user.password_hash):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Wrong email or password")
    return _session(user)


@app.get("/tasks", response_model=list[TaskOut])
def list_tasks(
    q: str | None = Query(default=None, max_length=100),
    user: UserRecord = Depends(current_user),
):
    return repo.list_tasks(user.id, q)


@app.post("/tasks", response_model=TaskOut, status_code=201)
def create_task(body: TaskCreate, user: UserRecord = Depends(current_user)):
    return repo.save_task(user.id, body.model_dump(mode="json"))


@app.put("/tasks/{task_id}", response_model=TaskOut)
def update_task(task_id: int, body: TaskUpdate, user: UserRecord = Depends(current_user)):
    task = repo.update_task(user.id, task_id, body.model_dump(mode="json"))
    if task is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Task not found")
    return task


@app.delete("/tasks/{task_id}", status_code=204)
def delete_task(task_id: int, user: UserRecord = Depends(current_user)):
    if not repo.delete_task(user.id, task_id):
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Task not found")
    return Response(status_code=204)


# If the Flutter web build exists, serve it from the same address as the API.
WEB_BUILD = Path(__file__).resolve().parent.parent / "build" / "web"
if WEB_BUILD.is_dir():
    app.mount("/", StaticFiles(directory=WEB_BUILD, html=True), name="web")
