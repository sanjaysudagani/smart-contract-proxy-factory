from __future__ import annotations

import json
from collections import Counter
from pathlib import Path
from typing import Iterable

from eth_abi import encode
from eth_utils import keccak, to_bytes, to_checksum_address
from fastapi import HTTPException

from app.models import (
    BatchPreviewRequest,
    BatchPreviewResponse,
    ClonePreviewRequest,
    ClonePreviewResponse,
    ImplementationCatalogEntry,
)

INITIALIZER_SIGNATURE = "initialize(address,address,address,string,string)"
EIP_1167_PREFIX = bytes.fromhex("3d602d80600a3d3981f3363d3d373d3d3d363d73")
EIP_1167_SUFFIX = bytes.fromhex("5af43d82803e903d91602b57fd5bf3")


def load_implementation_catalog(config_path: Path) -> list[ImplementationCatalogEntry]:
    with config_path.open("r", encoding="utf-8") as handle:
        raw_entries = json.load(handle)
    return [ImplementationCatalogEntry.model_validate(entry) for entry in raw_entries]


def build_preview(request: ClonePreviewRequest) -> ClonePreviewResponse:
    factory_address = normalize_address(request.factory_address)
    implementation_address = normalize_address(request.implementation_address)
    creator_address = normalize_address(request.creator_address)
    owner_address = normalize_address(request.owner_address)
    operator_address = normalize_address(
        request.operator_address or request.owner_address
    )
    payout_address = normalize_address(request.payout_address)
    user_salt = normalize_user_salt(request.user_salt)
    scoped_salt = keccak(encode(["address", "bytes32"], [creator_address, user_salt]))
    predicted_clone_address = predict_clone_address(
        factory_address=factory_address,
        implementation_address=implementation_address,
        scoped_salt=scoped_salt,
    )

    return ClonePreviewResponse(
        implementation_name="ManagedTreasuryVault",
        implementation_address=implementation_address,
        factory_address=factory_address,
        creator_address=creator_address,
        owner_address=owner_address,
        operator_address=operator_address,
        payout_address=payout_address,
        user_salt=request.user_salt,
        scoped_salt=f"0x{scoped_salt.hex()}",
        predicted_clone_address=predicted_clone_address,
        initializer_signature=INITIALIZER_SIGNATURE,
        initializer_calldata=build_initialize_calldata(
            owner_address=owner_address,
            operator_address=operator_address,
            payout_address=payout_address,
            vault_name=request.vault_name,
            metadata_uri=request.metadata_uri,
        ),
        label=request.label,
        vault_name=request.vault_name,
        metadata_uri=request.metadata_uri,
    )


def build_batch_preview(
    request: BatchPreviewRequest, max_batch_size: int
) -> BatchPreviewResponse:
    if len(request.deployments) == 0:
        raise HTTPException(
            status_code=400, detail="At least one deployment is required."
        )
    if len(request.deployments) > max_batch_size:
        raise HTTPException(
            status_code=400,
            detail=f"Batch is too large. Maximum supported deployments: {max_batch_size}.",
        )

    deployments = [build_preview(item) for item in request.deployments]
    duplicate_predictions = find_duplicates(
        item.predicted_clone_address for item in deployments
    )
    duplicate_scoped_salts = find_duplicates(item.scoped_salt for item in deployments)

    return BatchPreviewResponse(
        deployment_count=len(deployments),
        duplicate_predictions=duplicate_predictions,
        duplicate_scoped_salts=duplicate_scoped_salts,
        deployments=deployments,
    )


def normalize_address(raw_address: str) -> str:
    try:
        return to_checksum_address(raw_address)
    except ValueError as exc:
        raise HTTPException(
            status_code=400, detail=f"Invalid address: {raw_address}"
        ) from exc


def normalize_user_salt(raw_salt: str) -> bytes:
    if raw_salt.startswith("0x"):
        try:
            salt_bytes = to_bytes(hexstr=raw_salt)
        except ValueError as exc:
            raise HTTPException(
                status_code=400, detail=f"Invalid hex salt: {raw_salt}"
            ) from exc
        if len(salt_bytes) != 32:
            raise HTTPException(
                status_code=400, detail="Hex salts must be exactly 32 bytes."
            )
        return salt_bytes

    return keccak(text=raw_salt)


def build_initialize_calldata(
    owner_address: str,
    operator_address: str,
    payout_address: str,
    vault_name: str,
    metadata_uri: str,
) -> str:
    selector = keccak(text=INITIALIZER_SIGNATURE)[:4]
    encoded_args = encode(
        ["address", "address", "address", "string", "string"],
        [owner_address, operator_address, payout_address, vault_name, metadata_uri],
    )
    return f"0x{(selector + encoded_args).hex()}"


def build_clone_init_code(implementation_address: str) -> bytes:
    implementation_bytes = bytes.fromhex(implementation_address[2:])
    return EIP_1167_PREFIX + implementation_bytes + EIP_1167_SUFFIX


def predict_clone_address(
    factory_address: str, implementation_address: str, scoped_salt: bytes
) -> str:
    init_code_hash = keccak(build_clone_init_code(implementation_address))
    digest = keccak(
        b"\xff" + bytes.fromhex(factory_address[2:]) + scoped_salt + init_code_hash
    )
    return to_checksum_address(f"0x{digest[-20:].hex()}")


def find_duplicates(values: Iterable[str]) -> list[str]:
    counter = Counter(values)
    return sorted([item for item, count in counter.items() if count > 1])
