"""A small production-style FastAPI service used to demo AKS CI/CD.

Endpoints
---------
GET  /healthz        Liveness probe target (process is up).
GET  /readyz         Readiness probe target (service can take traffic).
GET  /version        Build/version metadata injected at deploy time.
GET  /metrics        Prometheus exposition format.
GET  /items          List items from the in-memory store.
POST /items          Create an item.
GET  /items/{id}     Fetch one item.
DELETE /items/{id}   Delete one item.
"""

from __future__ import annotations

import os
import threading
import time
from itertools import count

from fastapi import FastAPI, HTTPException, Request, Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest
from pydantic import BaseModel, Field

APP_NAME = os.getenv("APP_NAME", "azure-aks-gitops-cicd")
APP_VERSION = os.getenv("APP_VERSION", "0.1.0")
GIT_SHA = os.getenv("GIT_SHA", "dev")
ENVIRONMENT = os.getenv("ENVIRONMENT", "local")

app = FastAPI(title=APP_NAME, version=APP_VERSION)

REQUEST_COUNT = Counter(
    "http_requests_total",
    "Total HTTP requests by method, path and status code.",
    ["method", "path", "status"],
)
REQUEST_LATENCY = Histogram(
    "http_request_duration_seconds",
    "HTTP request latency in seconds.",
    ["method", "path"],
)


@app.middleware("http")
async def metrics_middleware(request: Request, call_next):
    start = time.perf_counter()
    response = await call_next(request)
    path = request.url.path
    REQUEST_LATENCY.labels(request.method, path).observe(time.perf_counter() - start)
    REQUEST_COUNT.labels(request.method, path, str(response.status_code)).inc()
    return response


class ItemIn(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    description: str = Field(default="", max_length=500)


class Item(ItemIn):
    id: int


_lock = threading.Lock()
_ids = count(1)
_items: dict[int, Item] = {}


def _seed() -> None:
    for name, description in (
        ("welcome", "Seed item created at startup"),
        ("aks", "Deployed to Azure Kubernetes Service"),
    ):
        item_id = next(_ids)
        _items[item_id] = Item(id=item_id, name=name, description=description)


_seed()


@app.get("/healthz")
def healthz() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/readyz")
def readyz() -> dict[str, str]:
    return {"status": "ready"}


@app.get("/version")
def version() -> dict[str, str]:
    return {
        "app": APP_NAME,
        "version": APP_VERSION,
        "git_sha": GIT_SHA,
        "environment": ENVIRONMENT,
    }


@app.get("/metrics")
def metrics() -> Response:
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/items", response_model=list[Item])
def list_items() -> list[Item]:
    with _lock:
        return sorted(_items.values(), key=lambda item: item.id)


@app.post("/items", response_model=Item, status_code=201)
def create_item(payload: ItemIn) -> Item:
    with _lock:
        item = Item(id=next(_ids), **payload.model_dump())
        _items[item.id] = item
        return item


@app.get("/items/{item_id}", response_model=Item)
def get_item(item_id: int) -> Item:
    with _lock:
        item = _items.get(item_id)
    if item is None:
        raise HTTPException(status_code=404, detail="item not found")
    return item


@app.delete("/items/{item_id}", status_code=204)
def delete_item(item_id: int) -> Response:
    with _lock:
        removed = _items.pop(item_id, None)
    if removed is None:
        raise HTTPException(status_code=404, detail="item not found")
    return Response(status_code=204)
