# Smart Contract Proxy Factory

Production-style proxy factory built with Solidity, Python, and DevOps tooling.

This repository gives you a practical way to register audited implementation contracts, deploy EIP-1167 clones, predict deterministic clone addresses before deployment, and generate repeatable deployment plans for teams that want clear operational workflows.

## Why This Project Is Useful

You can use this project to:
- deploy many lightweight proxy instances from one implementation contract
- keep clone deployments organized by implementation, creator, label, and salt
- predict deterministic clone addresses before broadcasting transactions
- generate initialization calldata and batch deployment plans with Python
- package the planning API with Docker, Prometheus, GitHub Actions, and Kubernetes

This is especially useful for:
- Solidity engineers building clone-based systems
- DevOps teams preparing contract rollout plans
- protocol teams deploying per-customer vaults or service modules
- platform teams that want reproducible deployment metadata

## What The Repository Includes

The repository contains:
- a Solidity factory that registers implementations and deploys clones
- deterministic and non-deterministic clone deployment flows
- an example cloneable contract called `ManagedTreasuryVault`
- a Python FastAPI service that predicts clone addresses and builds deployment plans
- a CLI script that exports JSON deployment plans
- Docker, Docker Compose, Prometheus, GitHub Actions CI, and Kubernetes manifests

## What The Solidity Contracts Do

### `SmartContractProxyFactory`

The factory:
- lets the owner register approved implementation contracts
- lets the owner enable or disable implementations
- deploys standard EIP-1167 clones
- deploys deterministic clones with creator-scoped salts
- stores deployment records for each clone
- exposes lookups by implementation and by creator

### `ManagedTreasuryVault`

The example cloneable contract:
- is initialized once per clone
- tracks `owner`, `operator`, `payoutAddress`, `vaultName`, and `metadataURI`
- accepts native token deposits
- lets the owner or operator sweep funds to the payout address
- lets the owner pause operations, transfer ownership, and update metadata

This makes the project easy to understand for people who want a realistic clone target instead of a toy counter example.

## Safety And Scope

This repository is safe by default.

It does:
- deploy clone contracts
- build initialization calldata
- predict deterministic addresses
- generate deployment manifests

It does not:
- move funds automatically
- require private keys for local API usage
- expose upgradeable admin backdoors
- include a frontend or hidden automation

If you want to broadcast transactions, you must provide your own RPC endpoint and deployment key in `.env`.

## API Endpoints

- `GET /health`
- `GET /state`
- `GET /implementations`
- `POST /preview/clone`
- `POST /preview/batch`
- `GET /metrics`

Example checks:

```bash
curl http://localhost:8000/health
curl http://localhost:8000/state
curl http://localhost:8000/implementations
curl http://localhost:8000/metrics
```

Preview one deterministic deployment:

```bash
curl -X POST http://localhost:8000/preview/clone \
  -H "Content-Type: application/json" \
  -d '{
    "factory_address": "0xF000000000000000000000000000000000000001",
    "implementation_address": "0x1111111111111111111111111111111111111111",
    "creator_address": "0x2222222222222222222222222222222222222222",
    "owner_address": "0x3333333333333333333333333333333333333333",
    "operator_address": "0x4444444444444444444444444444444444444444",
    "payout_address": "0x5555555555555555555555555555555555555555",
    "user_salt": "team-alpha-mainnet",
    "vault_name": "Team Alpha Treasury",
    "metadata_uri": "ipfs://team-alpha",
    "label": "team-alpha-vault"
  }'
```

Generate a batch deployment plan:

```bash
curl -X POST http://localhost:8000/preview/batch \
  -H "Content-Type: application/json" \
  -d @config/sample_deployments.json
```

## Quick Start For Beginners (macOS / Linux)

1. Download the repository.
2. Open a terminal in the project folder.
3. Run:

```bash
chmod +x easy_start.sh
./easy_start.sh
```

After startup:
- API health: `http://localhost:8000/health`
- service state: `http://localhost:8000/state`
- Prometheus metrics: `http://localhost:8000/metrics`

## Manual Setup

### macOS / Linux

Runtime only:

```bash
cp .env.example .env
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install --upgrade pip
pip3 install -r requirements.txt
python3 -m app.main
```

Development setup:

```bash
cp .env.example .env
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install --upgrade pip
pip3 install -r requirements-dev.txt
python3 -m app.main
```

### Windows PowerShell

```powershell
Copy-Item .env.example .env
py -m venv .venv
.\.venv\Scripts\Activate.ps1
py -m pip install --upgrade pip
py -m pip install -r requirements-dev.txt
py -m app.main
```

### Windows Command Prompt

```cmd
copy .env.example .env
py -m venv .venv
.\.venv\Scripts\activate.bat
py -m pip install --upgrade pip
py -m pip install -r requirements-dev.txt
py -m app.main
```

## Foundry Build And Test

Build the contracts:

```bash
forge build
```

Run the Solidity tests:

```bash
forge test -vv
```

## Docker Quick Start

1. Copy the environment file:

```bash
cp .env.example .env
```

2. Start the API and Prometheus:

```bash
docker compose up -d --build
```

3. Check the services:

```bash
docker compose ps
curl http://localhost:8000/health
```

Open:
- API: `http://localhost:8000/health`
- state: `http://localhost:8000/state`
- metrics: `http://localhost:8000/metrics`
- Prometheus: `http://localhost:9090`

Stop the stack:

```bash
docker compose down
```

## Environment Variables

Copy `.env.example` to `.env`:

```env
API_HOST=0.0.0.0
API_PORT=8000
LOG_LEVEL=INFO
PLAN_OUTPUT_DIRECTORY=data/plans
MAX_BATCH_SIZE=25
RPC_URL=https://your-rpc-endpoint
PRIVATE_KEY=your_private_key_without_0x
AUTO_REGISTER_IMPLEMENTATION=true
IMPLEMENTATION_NAME=Managed Treasury Vault
IMPLEMENTATION_VERSION=1.0.0
```

Meaning of each value:
- `API_HOST`: HTTP bind host for the planning API
- `API_PORT`: FastAPI port
- `LOG_LEVEL`: application log level
- `PLAN_OUTPUT_DIRECTORY`: directory where exported JSON plans are written
- `MAX_BATCH_SIZE`: maximum number of items allowed in a batch planning request
- `RPC_URL`: EVM RPC endpoint used only for live deployment
- `PRIVATE_KEY`: deployer private key without `0x`
- `AUTO_REGISTER_IMPLEMENTATION`: if `true`, `deploy.sh` registers the example implementation after deployment
- `IMPLEMENTATION_NAME`: human-readable implementation name stored in the factory registry
- `IMPLEMENTATION_VERSION`: human-readable implementation version stored in the factory registry

## Example Deployment Plan Export

You can export a JSON plan from the included sample file:

```bash
python scripts/generate_deployment_plan.py \
  --input config/sample_deployments.json \
  --output data/plans/sample-plan.json
```

The generated report includes:
- checksum-normalized addresses
- creator-scoped salts
- predicted deterministic clone addresses
- initialization calldata for `ManagedTreasuryVault`
- duplicate salt detection

## Live Contract Deployment

Deploy the factory and example implementation:

```bash
./deploy.sh
```

What the deploy script does:
- deploys `SmartContractProxyFactory`
- deploys `ManagedTreasuryVault`
- optionally registers the implementation in the factory
- prints the deployed addresses

Before broadcasting:
- confirm your RPC network
- confirm the private key belongs to the intended deployer
- review gas fees
- audit the contracts for your production use case

## Project Structure

```text
app/
  config.py
  main.py
  models.py
  service.py

config/
  implementations.json
  sample_deployments.json

deploy/
  kubernetes/
    smart-contract-proxy-factory.yaml

prometheus/
  prometheus.yml

scripts/
  generate_deployment_plan.py

src/
  CloneFactoryLib.sol
  ManagedTreasuryVault.sol
  SmartContractProxyFactory.sol

test/
  SmartContractProxyFactory.t.sol

tests/
  test_api.py

.env.example
Dockerfile
Makefile
docker-compose.yml
easy_start.sh
deploy.sh
foundry.toml
README.md
```

## Security Notes

- audit the contracts before using them in production
- never commit `.env` files or private keys
- register only implementations you trust
- verify initialization calldata before deploying clones
- pause or disable implementations if you suspect operational issues

## License

MIT. See [LICENSE](./LICENSE).
