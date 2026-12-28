"""End-to-end check of signup, login, CRUD and search. Run: pytest -q"""

import os
import tempfile

os.environ["TODO_DB_PATH"] = os.path.join(tempfile.mkdtemp(), "test.db")
os.environ["TODO_SECRET_KEY"] = "test-only-secret-key-that-is-long-enough"

from fastapi.testclient import TestClient  # noqa: E402

from main import app  # noqa: E402

client = TestClient(app)


def test_full_flow():
    account = {"name": "Demo Student", "email": "demo@example.com", "password": "secret123"}
    assert client.post("/auth/signup", json=account).status_code == 201
    assert client.post("/auth/signup", json=account).status_code == 409
    assert client.post("/auth/login", json={**account, "password": "wrongpass1"}).status_code == 401

    token = client.post("/auth/login", json=account).json()["access_token"]
    headers = {"Authorization": f"Bearer {token}"}
    assert client.get("/tasks").status_code == 401

    new_task = {"client_uid": "abc12345", "title": "Prepare viva", "priority": 2}
    created = client.post("/tasks", json=new_task, headers=headers)
    assert created.status_code == 201
    task_id = created.json()["id"]

    # A retried POST must not create a second row.
    client.post("/tasks", json=new_task, headers=headers)
    assert len(client.get("/tasks", headers=headers).json()) == 1

    assert len(client.get("/tasks?q=viva", headers=headers).json()) == 1
    assert client.get("/tasks?q=zzz", headers=headers).json() == []
    assert client.get("/tasks?q=%25", headers=headers).json() == []

    updated = client.put(
        f"/tasks/{task_id}", json={"title": "Viva done", "is_done": True}, headers=headers
    )
    assert updated.json()["is_done"] is True

    assert client.post("/tasks", json={**new_task, "title": "  "}, headers=headers).status_code == 422
    assert client.delete(f"/tasks/{task_id}", headers=headers).status_code == 204
    assert client.delete(f"/tasks/{task_id}", headers=headers).status_code == 404
