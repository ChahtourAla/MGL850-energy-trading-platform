# Peer-to-Peer Energy Trading Platform on Hedera

**MGL850 · École de technologie supérieure (ÉTS)**  
Academic research prototype | Simulated household energy market | Hedera Testnet

![Python](https://img.shields.io/badge/Python-3.11%2B-3776AB?logo=python&logoColor=white) ![NestJS](https://img.shields.io/badge/NestJS-Backend-E0234E?logo=nestjs&logoColor=white) ![Next.js](https://img.shields.io/badge/Next.js-Frontend-000000?logo=nextdotjs&logoColor=white) ![PostgreSQL](https://img.shields.io/badge/PostgreSQL-17-4169E1?logo=postgresql&logoColor=white) ![Solidity](https://img.shields.io/badge/Solidity-0.8.34-363636?logo=solidity&logoColor=white) ![Hedera](https://img.shields.io/badge/Hedera-Testnet-222222)

## Overview

This project is a peer-to-peer (P2P) energy trading platform that allows simulated households to buy and sell electricity within a local energy market. A household with extra electricity can sell it to another household that needs electricity.

The platform generates hourly energy data, identifies buyers and sellers, finds suitable trading partners, and calculates the payment for each energy trade. It then uses smart contracts on **Hedera Testnet** to transfer payment tokens directly from buyers to sellers. The results and transaction evidence are stored in PostgreSQL and displayed in a web dashboard.

The goal is to demonstrate how energy simulation, automated market matching and blockchain-based payments can work together in one system. The electricity data is synthetic, but the verified payments are real transactions on a blockchain test network. No physical electricity or real money is exchanged.

### Project objectives

- Simulate electricity production and consumption in a community of households.
- Match local energy supply with demand using a transparent scoring algorithm.
- Automate the market workflow and calculate payments with consistent rules.
- Execute and verify peer-to-peer token payments on Hedera Testnet.
- Provide a dashboard for understanding energy data, trades and blockchain evidence.
- Make experiments reproducible and prevent duplicate payments.

## Table of contents

- [System architecture](#system-architecture)
- [Technology stack](#technology-stack)
- [How the platform works](#how-the-platform-works)
- [Energy matching algorithm](#energy-matching-algorithm)
- [Hedera and smart contracts](#hedera-and-smart-contracts)
- [Database and backend](#database-and-backend)
- [Frontend dashboard](#frontend-dashboard)
- [Repository structure](#repository-structure)
- [Installation and configuration](#installation-and-configuration)
- [Running the platform](#running-the-platform)
- [Testing and experimental results](#testing-and-experimental-results)
- [Security and reliability](#security-and-reliability)
- [Current limitations and future work](#current-limitations-and-future-work)
- [Technical documentation](#technical-documentation)

## System architecture

The platform separates energy simulation and matching from financial settlement. Python generates the energy data and calculates matches. The backend coordinates the market, validates the results and manages the database. Solidity smart contracts execute the payments. The frontend presents the results through the backend API.

```mermaid
flowchart TD
    R[Daily simulation runner] --> G[Python energy generator]
    G --> S[Hourly energy snapshots]
    S --> E[NestJS energy import and validation]
    E --> DB[(PostgreSQL)]
    E --> M[Python matching engine]
    M --> P[Market validation and persistence]
    P --> DB
    P --> W[Settlement worker]
    DB --> W
    W --> H[Hedera Testnet smart contracts]
    H --> V[Receipt and token transfer verification]
    V --> DB
    DB --> A[NestJS read APIs]
    A --> F[Next.js dashboard]
```

| Layer | Main responsibility |
| --- | --- |
| Energy simulation | Generate household profiles, electricity measurements and market roles. |
| Matching engine | Select eligible buyers and sellers and calculate energy allocations. |
| Backend and workers | Validate data, persist markets, coordinate payments and recover interrupted operations. |
| Database | Store users, wallets, energy records, matching results and payment evidence. |
| Hedera | Execute authorized token transfers and provide verifiable transaction receipts. |
| Frontend | Display energy activity, trades, balances and payment verification. |
| Automation | Coordinate the full daily workflow from a PowerShell command. |

The platform is a **hybrid architecture**: market calculation and data storage are off-chain, while payment execution is on-chain. The market operator coordinates trading; it is not a fully decentralized market. This design keeps energy calculations separate from blockchain transactions.

## Technology stack

| Area | Technology | Why it is used |
| --- | --- | --- |
| Energy simulation and matching | Python 3.11+, Pydantic | Deterministic data generation, matching logic and validated data models. |
| Backend | Node.js 22.22.3+, TypeScript, NestJS | Modular REST API and application services. |
| Frontend | Next.js 16, React 19, Tailwind CSS 4 | Web dashboard and server-side API access. |
| Database | PostgreSQL 17, Prisma 7 | Relational storage, transactions and database migrations. |
| Smart contracts | Solidity 0.8.34, OpenZeppelin Contracts | Token transfers, access control and secure settlement logic. |
| Blockchain | Hedera Testnet, EVM-compatible smart contracts | Execute and verify payments on a distributed ledger. |
| Blockchain integration | ethers.js 6, Hiero SDK | Smart contract interaction, transaction signing and Hedera account management. |
| Data contracts | JSON Schema, AJV, Pydantic | Consistent data exchange between Python and Node.js. |
| Development tools | pnpm, Docker Compose, PowerShell | Dependency management, local database and workflow automation. |
| Testing | pytest, Node.js test runner, Vitest, Hardhat/Mocha | Regression, API and smart contract tests. |

The repository is a monorepo: the frontend, backend, Python services, smart contracts and shared schemas are maintained together.

## How the platform works

The main workflow processes a completed UTC day, divided into 24 hourly intervals. The validated experiment uses 12 simulated households.

```mermaid
flowchart LR
    A[Households] --> B[Generate energy data]
    B --> C[Identify buyers and sellers]
    C --> D[Match energy supply and demand]
    D --> E[Validate and save allocations]
    E --> F[Authorize and settle payments]
    F --> G[Verify and display results]
```

### 1. Household registration and wallets

A reproducible registry defines each simulated household's identity, location, energy preference and reputation. The backend imports these households into PostgreSQL and links them to Hedera accounts and EVM wallet addresses. Wallet provisioning is a separate, controlled operation. The simulation uses existing wallet-ready households.

### 2. Hourly energy generation

The Python generator uses configurable production and consumption profiles, a random seed and the selected hour. Solar production varies throughout the day. Consumption follows a household demand profile. The same inputs produce the same simulated observations.

The market role depends on the difference between production and consumption:

| Condition | Role | Energy quantity |
| --- | --- | --- |
| Production > consumption | Seller | Surplus = production − consumption |
| Production < consumption | Buyer | Demand = consumption − production |
| Production = consumption | Neutral | No energy to buy or sell |

For example, a household that produces 5 kWh and consumes 3 kWh can offer 2 kWh to the market. A household producing 1 kWh and consuming 3 kWh needs to buy 2 kWh.

The generator also produces seller asking prices and buyer maximum prices. Energy is stored in integer watt-hours (Wh) for exact calculations.

### 3. Energy matching

The matching engine evaluates eligible sellers for each buyer using energy quantity, price, distance and reputation. It produces matches and identifies buyers that cannot be matched. An hour with no matches is also a valid market result.

### 4. Market validation and storage

The backend checks data against shared schemas, verifies that the saved measurements match the input snapshot, and replays the matching algorithm. It creates authoritative market allocations with stable identifiers and commitments to the source data and economic terms. The daily review must be approved before the platform persists these allocations for payment.

### 5. Payment authorization and settlement

The settlement worker checks the trusted Testnet deployment, wallet identities, token balances, allowances and gas budget. A buyer authorizes the payment using an EIP-712 typed signature and an exact token allowance. The operator submits the settlement transaction, and the smart contract transfers TEUSD directly from the buyer to the seller.

### 6. Verification and visualization

The backend verifies blockchain receipts and the expected contract events and token transfers. It records the settlement evidence in PostgreSQL. The dashboard distinguishes matched energy allocations from confirmed payments and displays the available blockchain verification information.

## Energy matching algorithm

The Python matching engine uses a deterministic greedy algorithm. It first filters sellers that do not meet the buyer's requirements, including available energy, accepted energy type, maximum price and maximum distance. A household cannot trade with itself or its own wallet.

Eligible sellers receive a normalized score from 0 to 1. The default configuration is:

| Criterion | Weight | Meaning |
| --- | ---: | --- |
| Quantity compatibility | 30% | How well the seller's remaining energy fits the buyer's demand. |
| Price attractiveness | 30% | How attractive the asking price is compared with the buyer's maximum price. |
| Distance | 25% | How close the seller is to the buyer. |
| Reputation | 15% | The seller's reputation score. |

**Final score = 0.30 × quantity score + 0.30 × price score + 0.25 × distance score + 0.15 × reputation score**

The default maximum distance is 10 km. These settings are defined in [the matching configuration](packages/shared/fixtures/matching-config.sample.json).

The algorithm processes buyers with the largest demand first, selects the highest-ranked eligible seller and deducts the allocated quantity from that seller's remaining inventory. Ties are resolved consistently using the price, distance and user identifier. A buyer is matched to one seller for its full demand; if no individual seller can supply it, the buyer remains unmatched. This prevents overselling but does not guarantee a globally optimal market outcome.

## Hedera and smart contracts

### Network configuration

| Property | Value |
| --- | --- |
| Network | **Hedera Testnet** |
| EVM chain ID | `296` |
| Default Testnet RPC example | `https://testnet.hashio.io/api` |
| Native network fee currency | HBAR (Testnet) |
| Payment token | TestEnergyUSD (TEUSD), an ERC-20 test token |
| Token precision | 6 decimals (1 TEUSD = 1,000,000 base units) |
| Token contract used in the validated experiment | `0x5B529135D699244D1247877353EaFdC429892bed` |
| Transaction explorer | [HashScan Testnet](https://hashscan.io/testnet) |

Hedera is used for the payment layer because it supports EVM-compatible smart contracts, public transaction verification and network fees paid in HBAR. TEUSD is a project-specific test token, not a real USD-backed stablecoin. HBAR is used for network fees, not as the energy payment token.

### Smart contracts

The contracts are located in [`packages/contracts/contracts`](packages/contracts/contracts).

| Contract | Purpose |
| --- | --- |
| `TestEnergyUSD.sol` | ERC-20 payment token with controlled minting and six decimal places. |
| `EnergyTradingDirectSettlementHalfEven.sol` | Current direct-settlement contract, with half-even payment rounding and buyer authorization. |
| `EnergyTradingDirectSettlement.sol` | Earlier direct-settlement implementation retained for compatibility and tests. |
| `EnergyTradingEscrow.sol` | Alternative escrow workflow, with funding, delivery confirmation, settlement, expiration and refunds. |

The current daily simulation uses **direct settlement**, not the escrow contract. The separate escrow and delivery simulation implementations are retained, but physical delivery is not a prerequisite for payment in the demonstrated daily workflow.

### Payment calculation

The payment is calculated from the matched quantity and the agreed unit price (the selected seller's asking price).

**Payment (TEUSD) = Energy quantity (kWh) × Unit price (TEUSD/kWh)**

For example, 2 kWh at 0.15 TEUSD/kWh costs 0.30 TEUSD. Internally, the calculation uses integer Wh and micro-USD per kWh, with half-even rounding when a result falls between token base units. The smart contract validates the amount independently.

```mermaid
sequenceDiagram
    participant B as Buyer wallet
    participant W as Settlement worker / operator
    participant T as TEUSD token
    participant C as Settlement contract
    participant S as Seller wallet
    B->>T: Approve exact token amount
    B->>W: Sign payment terms (EIP-712)
    W->>C: Submit allocation and authorization
    C->>C: Validate terms, signature and replay protection
    C->>T: Transfer tokens from buyer to seller
    T-->>S: Credit TEUSD
    C-->>W: Settlement event / receipt
    W->>W: Verify evidence and store in PostgreSQL
```

The authorization is bound to the payment terms and deployment domain. The contract prevents the same allocation, settlement identity or buyer nonce from being used twice. It also checks the exact buyer debit and seller credit.

## Database and backend

PostgreSQL stores both the energy market data and the settlement history. Prisma defines the relational schema and migrations. NestJS provides REST APIs, authentication, data import, wallet services, market and trading read models, and health checks. Operational Node.js workers coordinate the daily market and Hedera integration.

| Main data model | Purpose |
| --- | --- |
| `User`, `Wallet` | Household identities and wallet information. |
| `EnergySnapshotImport`, `EnergyRecord` | Imported hourly energy observations and their source identity. |
| `MatchingRun`, `Match` | Matching execution for each hour, including zero-match outcomes. |
| `V2Market`, `V2Snapshot`, `V2Position` | Authoritative market and participant data. |
| `V2Allocation`, `V2AllocationPlan` | Validated buyer-seller allocations and market plan. |
| `V2SettlementIntent`, `V2SettlementAttempt`, `V2SettlementEvidence` | Payment intent, transaction attempts and verified blockchain evidence. |
| `Trade`, `DeliveryRecord` | Separate historical escrow and delivery workflow. |

See the [Prisma schema](database/schema.prisma) for the full model. Historical migrations and protocol identifiers are intentionally preserved to maintain existing data and transaction compatibility.

Useful local API endpoints:

| Endpoint | Purpose |
| --- | --- |
| `/health/ready` | Check backend and database readiness. |
| `/docs` | Swagger/OpenAPI documentation when enabled. |
| `/internal/v2/demo/users` | Read the simulation household list. |
| `/internal/v2/demo/day-coverage?day=2026-11-20` | Read daily market and payment coverage. |

The internal demo endpoints require the configured dashboard read credential. The frontend calls them server-side; private signing keys are not sent to the browser.

## Frontend dashboard

The Next.js dashboard provides a single place to inspect the experiment. It supports selecting a date and household and viewing:

- Hourly energy production and consumption.
- Energy surplus, demand and market activity.
- Matching and trading history, including unmatched outcomes.
- Live TEUSD wallet balance when the network is reachable.
- Recorded settlement evidence and on-chain verification status.
- Daily coverage of energy imports, matching runs and payments.

Open [http://localhost:3000](http://localhost:3000) when the frontend is running. For the validated experiment, select **November 20, 2026 (UTC)**. A confirmed transaction can be inspected on HashScan through the supported explorer links in the dashboard.

## Repository structure

```text
p2p-energy-trading-platform/
├── apps/
│   ├── backend/
│   │   ├── src/                 # NestJS modules and REST APIs
│   │   ├── scripts/             # Market, settlement and operational workers
│   │   └── test/                # Backend integration tests
│   └── frontend/                # Next.js dashboard
├── services/
│   ├── data-generator/          # Python energy and household simulation
│   └── matching-engine/         # Python buyer-seller matching
├── packages/
│   ├── contracts/               # Solidity contracts, deployment tools and tests
│   └── shared/                  # JSON schemas, Python models and validation vectors
├── database/
│   ├── schema.prisma            # Database data model
│   ├── migrations/              # Historical database migrations
│   └── ops/                     # Restricted database roles and operations
├── infra/                       # Docker Compose configuration
├── docs/                        # Technical design and compatibility documentation
├── scripts/                     # Cross-language validation utility
├── tests/                       # Repository-level tests
├── tools/                       # Development and validation utilities
├── run-daily-matching.ps1        # Energy and matching workflow
├── run-daily-simulation.ps1      # Full daily market and settlement workflow
└── verify-repository.ps1         # Regression tests and read-only payment audit
```

## Installation and configuration

### Prerequisites

- Windows PowerShell for the supplied automation scripts.
- Node.js 22.22.3 or newer, pnpm 10.33.4 and Python 3.11 or newer.
- Docker Desktop with Docker Compose (or a compatible local PostgreSQL 17 installation).
- For live settlement: a configured Hedera Testnet deployment, funded simulated wallets, database roles and the matching deployment evidence.

### 1. Install dependencies

Clone the repository, select the branch containing this README, and open PowerShell at its root. Run:

```powershell
pnpm install --frozen-lockfile
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -e packages/shared/python -e services/data-generator -e services/matching-engine -r packages/shared/requirements-dev.txt
```

### 2. Configure the local environment

For a new checkout, create `.env` in the repository root and `apps/backend/.env` from their respective `.env.example` templates. Do not overwrite an existing working environment. The examples contain placeholders; they do not include real credentials or all the live settlement settings.

Configure PostgreSQL connection details, API credentials, wallet encryption and the approved Hedera Testnet configuration. These are the main settings:

| Setting | Purpose |
| --- | --- |
| `DATABASE_URL` | PostgreSQL connection string. |
| `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB`, `POSTGRES_PORT` | Local database container settings. |
| `BACKEND_PORT`, `CORS_ORIGINS`, `SWAGGER_ENABLED` | Local API configuration. |
| `JWT_ACCESS_SECRET` | Authentication signing secret. |
| `INTERNAL_IMPORT_API_KEY`, `SIMULATION_WALLET_ADMIN_KEY` | Separate internal import and wallet administration credentials. |
| `TRADING_API_READ_ADMIN_KEY` | Internal dashboard read credential. |
| `HEDERA_NETWORK`, `HEDERA_TESTNET_RPC_URL`, `HEDERA_JSON_RPC_URL` | Testnet network and RPC settings used by the relevant clients. |
| `HEDERA_OPERATOR_ID`, `HEDERA_OPERATOR_KEY` | Hedera account provisioning operator. |
| `WALLET_ENCRYPTION_KEY_B64` | Encryption key for protected wallet material. |

The settlement worker also requires the existing EVM operator signing credential under its compatibility configuration name. See [compatibility notes](docs/COMPATIBILITY.md) and [`hedera-settlement-client.mjs`](apps/backend/scripts/hedera-settlement-client.mjs) for the exact runtime configuration. Never use Mainnet credentials in this project.

For the frontend, create `apps/frontend/.env.local` with the server-side API URL and the same configured read credential as the backend:

```dotenv
BACKEND_API_URL=http://127.0.0.1:3001
TRADING_API_READ_ADMIN_KEY=<your configured dashboard read key>
```

Keep all real `.env` files, private keys and database backups outside Git.

### 3. Start PostgreSQL and prepare the backend

For a **new local database** only, after filling in the environment configuration:

```powershell
docker compose --env-file .env -f infra/docker-compose.yml up -d postgres
pnpm exec prisma migrate deploy --config prisma7.config.ts
pnpm exec prisma generate --config prisma7.config.ts
pnpm --dir apps/backend build
```

For the **existing experiment database**, start the existing container instead. Do not reset it, remove Docker volumes, or change applied migrations to reproduce an experiment.

```powershell
docker compose --env-file .env -f infra/docker-compose.yml start postgres
docker compose --env-file .env -f infra/docker-compose.yml ps
```

A new empty database is not automatically a live market. Before enabling Testnet payments, the operator must import the household registry, provision and verify wallets, install the required restricted roles, deploy or verify the trusted contract set, and fund the required wallets. The repository includes tools for these operations, including [`simulation-wallet-onboard.mjs`](apps/backend/scripts/simulation-wallet-onboard.mjs), [`market-writer-provisioning.mjs`](apps/backend/scripts/market-writer-provisioning.mjs), and the [contract scripts](packages/contracts/scripts). These are controlled operations, not steps to repeat on an existing deployment. The current project has not been validated as a fully automatic fresh installation with live payments.

## Running the platform

### Option A — Explore the existing experiment

Start the backend and frontend in two separate terminals from the repository root:

```powershell
# Terminal 1
pnpm --dir apps/backend start:dev
```

```powershell
# Terminal 2
pnpm --dir apps/frontend dev
```

| Service | Local address |
| --- | --- |
| Frontend | [http://localhost:3000](http://localhost:3000) |
| Backend readiness | [http://localhost:3001/health/ready](http://localhost:3001/health/ready) |
| API documentation | [http://localhost:3001/docs](http://localhost:3001/docs) |

This option is suitable for demonstrating previously recorded data without making new payments. It requires the original experiment database and Testnet configuration to display verified historical results.

### Option B — Run a complete daily simulation

With PostgreSQL running, the original household registry and wallet/deployment prerequisites ready, execute the following command from the repository root:

```powershell
.\run-daily-simulation.ps1 -Day "2026-11-20" -MaxGasHBAR 2
```

The runner generates or reuses hourly snapshots, imports energy and matching results, creates reviewed market allocations, validates wallet balances, executes approved payments and verifies the results. It starts the backend and frontend when necessary and opens the dashboard by default.

The selected day must be a completed UTC day. To run a different day, change the date. Use `-RegistryPath` to specify the original generated registry if it is not at `services/data-generator/output/user-registry.generated.json`. The registry must match the existing database household identities; the backend supplies verified wallet information.

The current workflow requires explicit operator approval. Review the payment summary before typing `SETTLE_TESTNET_<YYYY-MM-DD>` when prompted. `-MaxGasHBAR 2` is the maximum estimated fee allowed **per transaction**, not a fixed fee or a daily budget. The runner stops rather than proceeding if funding or authorization is insufficient.

For an interrupted run, investigate the journal and use `-Resume` for the same day when appropriate. Do not remove recovery locks or resubmit uncertain transactions manually. A read-only audit is preferred when reviewing an already completed day.

### Option C — Preview energy and matching only

Use the matching runner with the original registry, without making blockchain payments:

```powershell
.\run-daily-matching.ps1 -Day "2026-11-20" `
    -RegistryPath "services/data-generator/output/user-registry.generated.json" `
    -Mode Preview
```

`-Mode CommitMatching` imports the reviewed results into the database, subject to its approval and integrity checks. Keep the date, registry, seed and original snapshot files unchanged between preview and commit. The default daily energy seed is `20271127`.

## Testing and experimental results

### Run the regression tests

For local tests, compilation, syntax checks and TypeScript validation, without live blockchain payments:

```powershell
.\verify-repository.ps1 -OfflineOnly
```

To also verify the existing experiment against PostgreSQL and Hedera Testnet:

```powershell
.\verify-repository.ps1 -Day "2026-11-20"
```

The second command requires the original daily review and audit artifacts in `%LOCALAPPDATA%\MGL850\simulation-days\2026-11-20\`, as well as the original database and approved deployment. It replays the market and verifies existing receipts without broadcasting payments. The historical artifacts are not included in the source repository.

### Validated experiment: November 20, 2026 (UTC)

| Metric | Observed result |
| --- | ---: |
| Simulated households | 12 |
| Hourly energy intervals | 24 |
| Household energy observations | 288 |
| Hourly matching runs | 24 |
| Hours with trades | 9 |
| Hours without trades | 15 |
| Matched energy allocations | 18 |
| Confirmed Hedera settlements | 18 / 18 |
| Total payment volume | 2.098365 TEUSD |
| Remaining unsettled allocations | 0 |

The experiment completed with 100% of its 18 approved allocations settled. The post-refactoring validation reproduced the same market review digest and verified all 18 original transactions without sending any new blockchain transactions.

Example: [Inspect the first confirmed settlement (0.136438 TEUSD) on HashScan](https://hashscan.io/testnet/transaction/0xa0acfc2fb5d616a1c459f566afb4b4a04498eed062a2a5cabf01408e1c2c0560).

### Regression validation

The repository cleanup was checked using the following test suites:

| Test suite | Passed |
| --- | ---: |
| Python energy generator | 273 |
| Python matching engine | 170 |
| Shared Python validation | 165 |
| JavaScript regression suites | 1,610 |
| NestJS unit and integration tests | 196 |
| Selected local Solidity contract suites | 88 |

The Python counts were recorded during offline validation. The JavaScript, NestJS and Solidity counts were recorded during the local post-cleanup verification. Backend compilation and frontend TypeScript validation also passed. These are regression test results, not proof of production readiness or real-world energy delivery. The live audit reported:

```text
PASS: Existing 18 settlements verified; 2098365 base units; no broadcasts.
PASS: Repository validation completed.
```

## Security and reliability

| Mechanism | Purpose |
| --- | --- |
| Role-based contract access | Only authorized roles may execute restricted contract operations. |
| EIP-712 buyer signatures | Tie payment authorization to exact terms and the intended contract domain. |
| Replay protection | Reject reused allocation identities, settlement IDs and buyer nonces. |
| Exact integer payment calculation | Avoid floating-point errors in financial values. |
| Encrypted wallet material | Protect stored simulated-wallet private keys. |
| Restricted database roles | Limit operations that market and settlement workers may perform. |
| Transaction journaling | Record transaction identities before submission and preserve recovery evidence. |
| Receipt verification | Confirm the expected contract execution, token transfer and recorded payment evidence. |
| Explicit approval and gas checks | Prevent unapproved Testnet spending and excessive estimated per-transaction fees. |

The platform uses a local simulation operator and custodial signing for the simulated accounts. The operator must protect credentials and restrict access to administrative endpoints. Database and blockchain records are kept separate but reconciled using transaction evidence. Local recovery locks help avoid concurrent runs on the same machine; they are not a distributed lock.

## Current limitations and future work

The current system demonstrates an end-to-end simulated market with verified Testnet payments. Its research and engineering boundaries are important:

- Energy measurements are synthetic, not readings from physical smart meters. Direct payment does not prove electricity delivery.
- The current full-day runner expects 12 households. Larger participant counts need further integration and testing.
- Greedy matching uses one seller per buyer. Multi-seller matching and market-wide optimization are possible improvements.
- Wallet provisioning and initial funding are separate operations. The daily runner does not automatically mint TEUSD or top up insufficient HBAR.
- Recovery stops safely on expired authorization or uncertain outcomes; full automatic recovery and distributed locking are future improvements.
- The November 20 experiment and its read-only post-cleanup audit are validated. A fresh-date end-to-end run with the cleaned runner and a browser-based visual check remain separate validation tasks.
- Continuous autonomous operation, large-scale performance, real-world metering, grid constraints and production security require additional work before real deployment.

## Technical documentation

| Document | Description |
| --- | --- |
| [Market architecture](docs/ARCHITECTURE-V2-AUTOMATED-HOURLY-MARKET.md) | Market design and intended hourly automation. |
| [Market data design](docs/MARKET-DATA-DESIGN.md) | Data models and market identity rules. |
| [Python and backend integration](docs/python-services-backend-contract.md) | Shared data exchange between services. |
| [Direct settlement design](docs/DIRECT-SETTLEMENT-DESIGN.md) | Payment terms and smart contract responsibilities. |
| [Settlement and reconciliation](docs/SETTLEMENT-AND-RECONCILIATION-DESIGN.md) | Transaction lifecycle and recovery design. |
| [Wallet security](docs/COMPLETE-WALLET-SECURITY-DESIGN.md) | Wallet custody and security design. |
| [Smart contract interface](packages/contracts/docs/SMART_CONTRACT_INTERFACE.md) | Contract interfaces and technical details. |
| [Compatibility notes](docs/COMPATIBILITY.md) | Historical data, migrations and preserved protocol identities. |

Some design documents describe target or historical workflows rather than the currently active daily runner. This README describes the demonstrated implementation and identifies its remaining limitations.

---

**MGL850 — Peer-to-Peer Energy Trading Platform on Hedera**  
Developed as an academic research prototype at École de technologie supérieure (ÉTS).
