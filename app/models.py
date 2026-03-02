from __future__ import annotations

from typing import Any

from pydantic import BaseModel, Field


class ImplementationCatalogEntry(BaseModel):
    name: str
    version: str
    contract_path: str
    initializer_signature: str
    notes: str


class ClonePreviewRequest(BaseModel):
    factory_address: str
    implementation_address: str
    creator_address: str
    owner_address: str
    operator_address: str | None = None
    payout_address: str
    user_salt: str = Field(
        description="Either a 0x-prefixed bytes32 value or any plain text salt that will be hashed."
    )
    vault_name: str
    metadata_uri: str = ""
    label: str = "managed-treasury-vault"


class ClonePreviewResponse(BaseModel):
    implementation_name: str
    implementation_address: str
    factory_address: str
    creator_address: str
    owner_address: str
    operator_address: str
    payout_address: str
    user_salt: str
    scoped_salt: str
    predicted_clone_address: str
    initializer_signature: str
    initializer_calldata: str
    label: str
    vault_name: str
    metadata_uri: str


class BatchPreviewRequest(BaseModel):
    deployments: list[ClonePreviewRequest]


class BatchPreviewResponse(BaseModel):
    deployment_count: int
    duplicate_predictions: list[str]
    duplicate_scoped_salts: list[str]
    deployments: list[ClonePreviewResponse]


class ServiceState(BaseModel):
    service: str
    implementation_catalog_entries: int
    max_batch_size: int
    plan_output_directory: str


class HealthResponse(BaseModel):
    status: str


class ErrorResponse(BaseModel):
    detail: str


class BatchPlanFile(BaseModel):
    deployments: list[dict[str, Any]]
