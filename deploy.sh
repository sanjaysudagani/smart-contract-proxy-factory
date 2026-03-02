#!/usr/bin/env bash
set -euo pipefail

if [ -f ".env" ]; then
  set -a
  . ./.env
  set +a
fi

if ! command -v forge >/dev/null 2>&1; then
  echo "forge is not installed. Install Foundry and try again."
  exit 1
fi

if ! command -v cast >/dev/null 2>&1; then
  echo "cast is not installed. Install Foundry and try again."
  exit 1
fi

if [ -z "${RPC_URL:-}" ] || [ -z "${PRIVATE_KEY:-}" ]; then
  echo "Set RPC_URL and PRIVATE_KEY in .env before deploying."
  exit 1
fi

echo "Deploying SmartContractProxyFactory..."
factory_output=$(forge create src/SmartContractProxyFactory.sol:SmartContractProxyFactory --json --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY" "$@")
factory_address=$(python3 -c 'import json, sys; print(json.load(sys.stdin)["deployedTo"])' <<<"$factory_output")

echo "Deploying ManagedTreasuryVault implementation..."
implementation_output=$(forge create src/ManagedTreasuryVault.sol:ManagedTreasuryVault --json --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY")
implementation_address=$(python3 -c 'import json, sys; print(json.load(sys.stdin)["deployedTo"])' <<<"$implementation_output")

echo "Factory deployed at: $factory_address"
echo "Implementation deployed at: $implementation_address"

if [ "${AUTO_REGISTER_IMPLEMENTATION:-true}" = "true" ]; then
  echo "Registering implementation in factory..."
  cast send "$factory_address" \
    "registerImplementation(address,string,string)" \
    "$implementation_address" \
    "${IMPLEMENTATION_NAME:-Managed Treasury Vault}" \
    "${IMPLEMENTATION_VERSION:-1.0.0}" \
    --rpc-url "$RPC_URL" \
    --private-key "$PRIVATE_KEY" >/dev/null
  echo "Implementation registered."
fi

echo
echo "Deployment summary:"
echo "  SmartContractProxyFactory: $factory_address"
echo "  ManagedTreasuryVault:      $implementation_address"
