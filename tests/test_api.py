from __future__ import annotations

import json
from pathlib import Path

from fastapi.testclient import TestClient

from app.main import app
from app.models import BatchPreviewRequest
from app.service import (
    build_initialize_calldata,
    build_batch_preview,
    load_implementation_catalog,
)

client = TestClient(app)


def test_health_endpoint() -> None:
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_state_endpoint() -> None:
    response = client.get("/state")
    assert response.status_code == 200
    payload = response.json()
    assert payload["service"] == "smart-contract-proxy-factory"
    assert payload["implementation_catalog_entries"] == 1


def test_single_preview_endpoint() -> None:
    payload = {
        "factory_address": "0xF000000000000000000000000000000000000001",
        "implementation_address": "0x1111111111111111111111111111111111111111",
        "creator_address": "0x2222222222222222222222222222222222222222",
        "owner_address": "0x3333333333333333333333333333333333333333",
        "operator_address": "0x4444444444444444444444444444444444444444",
        "payout_address": "0x5555555555555555555555555555555555555555",
        "user_salt": "team-alpha-mainnet",
        "vault_name": "Team Alpha Treasury",
        "metadata_uri": "ipfs://team-alpha",
        "label": "team-alpha-vault",
    }
    response = client.post("/preview/clone", json=payload)
    assert response.status_code == 200

    preview = response.json()
    assert preview["implementation_name"] == "ManagedTreasuryVault"
    assert preview["label"] == "team-alpha-vault"
    assert preview["predicted_clone_address"].startswith("0x")
    assert preview["initializer_calldata"].startswith("0x")


def test_batch_preview_detects_duplicate_predictions() -> None:
    deployment = {
        "factory_address": "0xF000000000000000000000000000000000000001",
        "implementation_address": "0x1111111111111111111111111111111111111111",
        "creator_address": "0x2222222222222222222222222222222222222222",
        "owner_address": "0x3333333333333333333333333333333333333333",
        "operator_address": "0x4444444444444444444444444444444444444444",
        "payout_address": "0x5555555555555555555555555555555555555555",
        "user_salt": "duplicate-salt",
        "vault_name": "Team Alpha Treasury",
        "metadata_uri": "ipfs://team-alpha",
        "label": "team-alpha-vault",
    }
    response = client.post(
        "/preview/batch", json={"deployments": [deployment, deployment]}
    )
    assert response.status_code == 200
    preview = response.json()
    assert preview["deployment_count"] == 2
    assert len(preview["duplicate_predictions"]) == 1
    assert len(preview["duplicate_scoped_salts"]) == 1


def test_plan_script_inputs_match_prediction_helpers() -> None:
    config_path = Path("config/sample_deployments.json")
    request = BatchPreviewRequest.model_validate(
        json.loads(config_path.read_text(encoding="utf-8"))
    )
    preview = build_batch_preview(request, max_batch_size=25)

    assert preview.deployment_count == 2
    assert preview.duplicate_predictions == []
    assert preview.deployments[0].initializer_calldata.startswith("0x")


def test_initializer_calldata_is_encoded() -> None:
    calldata = build_initialize_calldata(
        owner_address="0x3333333333333333333333333333333333333333",
        operator_address="0x4444444444444444444444444444444444444444",
        payout_address="0x5555555555555555555555555555555555555555",
        vault_name="Team Alpha Treasury",
        metadata_uri="ipfs://team-alpha",
    )

    assert calldata.startswith("0x")
    assert len(calldata) > 10


def test_implementation_catalog_loads() -> None:
    catalog = load_implementation_catalog(Path("config/implementations.json"))
    assert len(catalog) == 1
    assert catalog[0].name == "ManagedTreasuryVault"
