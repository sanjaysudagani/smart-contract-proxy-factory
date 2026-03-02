from __future__ import annotations

import logging
from pathlib import Path

import uvicorn
from fastapi import FastAPI
from fastapi.responses import PlainTextResponse
from prometheus_client import CONTENT_TYPE_LATEST, Counter, generate_latest

from app.config import get_settings
from app.models import (
    BatchPreviewRequest,
    ClonePreviewRequest,
    HealthResponse,
    ServiceState,
)
from app.service import build_batch_preview, build_preview, load_implementation_catalog

settings = get_settings()
logging.basicConfig(level=getattr(logging, settings.log_level.upper(), logging.INFO))

REQUEST_COUNTER = Counter(
    "proxy_factory_api_requests_total",
    "Total requests handled by the smart contract proxy factory API.",
    ["endpoint"],
)

app = FastAPI(
    title="Smart Contract Proxy Factory API",
    description="Predicts clone addresses and generates deployment plans for the included Solidity factory.",
    version="1.0.0",
)

catalog_path = Path("config/implementations.json")
implementation_catalog = load_implementation_catalog(catalog_path)


@app.get("/health", response_model=HealthResponse)
def health() -> HealthResponse:
    REQUEST_COUNTER.labels(endpoint="/health").inc()
    return HealthResponse(status="ok")


@app.get("/state", response_model=ServiceState)
def state() -> ServiceState:
    REQUEST_COUNTER.labels(endpoint="/state").inc()
    return ServiceState(
        service="smart-contract-proxy-factory",
        implementation_catalog_entries=len(implementation_catalog),
        max_batch_size=settings.max_batch_size,
        plan_output_directory=str(settings.plan_output_directory),
    )


@app.get("/implementations")
def implementations() -> list[dict[str, str]]:
    REQUEST_COUNTER.labels(endpoint="/implementations").inc()
    return [entry.model_dump() for entry in implementation_catalog]


@app.post("/preview/clone")
def preview_clone(request: ClonePreviewRequest) -> dict[str, str]:
    REQUEST_COUNTER.labels(endpoint="/preview/clone").inc()
    return build_preview(request).model_dump()


@app.post("/preview/batch")
def preview_batch(request: BatchPreviewRequest) -> dict[str, object]:
    REQUEST_COUNTER.labels(endpoint="/preview/batch").inc()
    return build_batch_preview(request, settings.max_batch_size).model_dump()


@app.get("/metrics")
def metrics() -> PlainTextResponse:
    REQUEST_COUNTER.labels(endpoint="/metrics").inc()
    return PlainTextResponse(
        generate_latest().decode("utf-8"), media_type=CONTENT_TYPE_LATEST
    )


if __name__ == "__main__":
    uvicorn.run(app, host=settings.api_host, port=settings.api_port, reload=False)
