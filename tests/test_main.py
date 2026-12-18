from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_healthz():
    response = client.get("/healthz")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_readyz():
    response = client.get("/readyz")
    assert response.status_code == 200
    assert response.json() == {"status": "ready"}


def test_version():
    response = client.get("/version")
    assert response.status_code == 200
    body = response.json()
    assert body["app"]
    assert body["version"]
    assert "git_sha" in body
    assert "environment" in body


def test_metrics_exposes_prometheus_format():
    client.get("/healthz")
    response = client.get("/metrics")
    assert response.status_code == 200
    assert "http_requests_total" in response.text
    assert "http_request_duration_seconds" in response.text


def test_items_crud_round_trip():
    created = client.post("/items", json={"name": "demo", "description": "from tests"})
    assert created.status_code == 201
    item_id = created.json()["id"]

    fetched = client.get(f"/items/{item_id}")
    assert fetched.status_code == 200
    assert fetched.json()["name"] == "demo"

    listed = client.get("/items")
    assert listed.status_code == 200
    assert any(item["id"] == item_id for item in listed.json())

    deleted = client.delete(f"/items/{item_id}")
    assert deleted.status_code == 204
    assert client.get(f"/items/{item_id}").status_code == 404


def test_missing_item_returns_404():
    assert client.get("/items/999999").status_code == 404
    assert client.delete("/items/999999").status_code == 404


def test_create_item_validation():
    assert client.post("/items", json={"name": ""}).status_code == 422
