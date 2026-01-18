# FounderScore

A decentralized founder reputation tracking system built on the Stacks blockchain. FounderScore enables transparent tracking of venture success rates, capital deployment efficiency, and ecosystem contributions with comprehensive historical scorecard mechanics.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Considerations](#security-considerations)
- [License](#license)

## Overview

FounderScore provides a trustless reputation system for project founders within the Stacks ecosystem. By recording venture outcomes, capital utilization, and ecosystem contributions on-chain, the contract creates an immutable track record that can be used by investors, partners, and community members to evaluate founder credibility.

### Problem Statement

Traditional venture evaluation relies heavily on off-chain reputation, personal networks, and subjective assessments. This creates information asymmetry and makes it difficult for new participants to assess founder track records objectively.

### Solution

FounderScore addresses this by:

- Recording venture outcomes (success/failure) immutably on-chain
- Tracking capital raised vs. deployed for efficiency metrics
- Enabling authorized evaluators to record ecosystem contributions
- Generating weighted reputation scores based on multiple factors
- Creating historical scorecard snapshots for trend analysis

## Features

### Founder Management

- Self-registration with customizable profile names
- Profile updates and deactivation capabilities
- Active status tracking for founder profiles

### Venture Tracking

- Create ventures with initial capital raised amounts
- Record capital deployment incrementally
- Finalize ventures as successful (with metrics) or failed
- Complete venture lifecycle management

### Reputation Scoring

The weighted scoring system evaluates founders across three dimensions:

| Metric | Weight | Description |
|--------|--------|-------------|
| Success Rate | 40% | Ratio of successful to total ventures |
| Capital Efficiency | 35% | Ratio of capital deployed to capital raised |
| Ecosystem Contribution | 25% | Evaluator-assigned contribution scores |

### Historical Scorecards

- Point-in-time score snapshots tied to block height
- Track reputation trends over time
- Retrieve historical performance data

### Ecosystem Contributions

- Authorized evaluators can record contributions
- Rolling average calculation for ecosystem scores
- Detailed contribution records with descriptions

### Access Control

- Contract owner administration
- Evaluator authorization system
- Self-evaluation prevention

## Technical Specifications

| Attribute | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Maximum Score | 100 |

### Constants

```clarity
;; Score weights (out of 100)
WEIGHT-SUCCESS-RATE: u40
WEIGHT-CAPITAL-EFFICIENCY: u35
WEIGHT-ECOSYSTEM-CONTRIBUTION: u25

;; Venture status values
STATUS-ACTIVE: u1
STATUS-SUCCESSFUL: u2
STATUS-FAILED: u3
```

### Error Codes

| Code | Name | Description |
|------|------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-FOUNDER-NOT-FOUND | Founder profile does not exist |
| u102 | ERR-FOUNDER-ALREADY-EXISTS | Founder profile already registered |
| u103 | ERR-VENTURE-NOT-FOUND | Venture ID does not exist |
| u104 | ERR-VENTURE-ALREADY-EXISTS | Venture already exists |
| u105 | ERR-INVALID-SCORE | Score exceeds maximum value |
| u106 | ERR-INVALID-AMOUNT | Invalid capital amount (zero) |
| u107 | ERR-VENTURE-ALREADY-FINALIZED | Venture already closed |
| u108 | ERR-NOT-EVALUATOR | Caller is not an authorized evaluator |
| u109 | ERR-SELF-EVALUATION | Cannot evaluate own contributions |

### Data Structures

**Founder Profile:**
```clarity
{
    name: (string-ascii 64),
    registered-at: uint,
    total-ventures: uint,
    successful-ventures: uint,
    failed-ventures: uint,
    total-capital-raised: uint,
    total-capital-deployed: uint,
    ecosystem-score: uint,
    is-active: bool
}
```

**Venture Record:**
```clarity
{
    founder: principal,
    name: (string-ascii 64),
    capital-raised: uint,
    capital-deployed: uint,
    status: uint,
    created-at: uint,
    finalized-at: uint,
    success-metrics: uint
}
```

**Scorecard Snapshot:**
```clarity
{
    success-rate-score: uint,
    capital-efficiency-score: uint,
    ecosystem-score: uint,
    total-weighted-score: uint,
    ventures-at-snapshot: uint
}
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v16 or higher) - For running tests
- Git

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-username/FounderScore.git
cd FounderScore
```

2. Navigate to the contract directory:

```bash
cd FounderScore_contract
```

3. Install dependencies:

```bash
npm install
```

4. Verify the installation:

```bash
clarinet check
```

## Usage

### Local Development

Start a local Clarinet console session:

```bash
clarinet console
```

### Running Tests

Execute the test suite:

```bash
npm test
```

Or with Vitest directly:

```bash
npx vitest run
```

### Example Workflows

#### Registering as a Founder

```clarity
;; Register with your name
(contract-call? .FounderScore register-founder "Alice Johnson")
```

#### Creating and Managing a Venture

```clarity
;; Create a new venture with 1,000,000 uSTX raised
(contract-call? .FounderScore create-venture "DeFi Protocol X" u1000000)

;; Deploy capital incrementally
(contract-call? .FounderScore deploy-capital u1 u250000)
(contract-call? .FounderScore deploy-capital u1 u500000)

;; Mark venture as successful
(contract-call? .FounderScore finalize-venture-success u1 u95)
```

#### Checking Reputation Scores

```clarity
;; Get founder's current calculated score
(contract-call? .FounderScore get-founder-score 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Create a scorecard snapshot
(contract-call? .FounderScore create-scorecard 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### Recording Ecosystem Contributions (Evaluator)

```clarity
;; Add an evaluator (contract owner only)
(contract-call? .FounderScore add-evaluator 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)

;; Record a contribution (as evaluator)
(contract-call? .FounderScore record-ecosystem-contribution
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
    "Led workshop on Clarity best practices"
    u85)
```

## Contract Functions

### Administrative Functions

| Function | Access | Description |
|----------|--------|-------------|
| `add-evaluator (evaluator principal)` | Owner | Authorize an address to record ecosystem contributions |
| `remove-evaluator (evaluator principal)` | Owner | Revoke evaluator authorization |

### Founder Management

| Function | Access | Description |
|----------|--------|-------------|
| `register-founder (name string-ascii)` | Public | Register a new founder profile |
| `update-founder-name (new-name string-ascii)` | Founder | Update founder's display name |
| `deactivate-founder` | Founder | Deactivate founder profile |

### Venture Management

| Function | Access | Description |
|----------|--------|-------------|
| `create-venture (name string-ascii) (capital-raised uint)` | Founder | Create a new venture record |
| `deploy-capital (venture-id uint) (amount uint)` | Venture Owner | Record capital deployment |
| `finalize-venture-success (venture-id uint) (success-metrics uint)` | Venture Owner | Mark venture as successful |
| `finalize-venture-failure (venture-id uint)` | Venture Owner | Mark venture as failed |

### Ecosystem Contributions

| Function | Access | Description |
|----------|--------|-------------|
| `record-ecosystem-contribution (founder principal) (description string-ascii) (score uint)` | Evaluator/Owner | Record a founder's ecosystem contribution |

### Scorecard

| Function | Access | Description |
|----------|--------|-------------|
| `create-scorecard (founder principal)` | Public | Create a point-in-time score snapshot |

### Read-Only Functions

| Function | Returns | Description |
|----------|---------|-------------|
| `get-founder (founder principal)` | Founder profile | Retrieve founder's complete profile |
| `get-venture (venture-id uint)` | Venture record | Retrieve venture details |
| `get-founder-score (founder principal)` | Score breakdown | Calculate current reputation score |
| `get-scorecard (founder principal) (snapshot-block uint)` | Scorecard | Retrieve historical scorecard |
| `get-latest-scorecard-block (founder principal)` | Block height | Get most recent scorecard block |
| `get-ecosystem-contribution (founder principal) (contribution-id uint)` | Contribution | Retrieve specific contribution |
| `get-founder-contribution-count (founder principal)` | Count | Total contributions for founder |
| `get-founder-venture-count (founder principal)` | Count | Total ventures for founder |
| `is-authorized-evaluator (address principal)` | Boolean | Check evaluator authorization |
| `get-global-stats` | Statistics | Platform-wide metrics |
| `get-contract-owner` | Principal | Contract owner address |
| `is-founder-active (founder principal)` | Boolean | Check founder active status |
| `get-venture-status-name (status uint)` | String | Convert status code to name |

## Deployment Guide

### Testnet Deployment

1. Configure your Clarinet.toml for testnet:

```toml
[network]
name = "testnet"

[accounts.deployer]
mnemonic = "your testnet mnemonic phrase"
```

2. Deploy to testnet:

```bash
clarinet deployments apply -p deployments/testnet.yaml
```

### Mainnet Deployment

1. Update Clarinet.toml for mainnet:

```toml
[network]
name = "mainnet"

[accounts.deployer]
mnemonic = "your mainnet mnemonic phrase"
```

2. Deploy to mainnet:

```bash
clarinet deployments apply -p deployments/mainnet.yaml
```

### Post-Deployment Steps

1. Verify contract deployment on the Stacks Explorer
2. Add initial evaluators using `add-evaluator`
3. Document the deployed contract address
4. Update front-end configurations with contract address

## Security Considerations

### Access Control

- **Contract Owner**: The deploying address becomes the permanent contract owner with exclusive rights to manage evaluators. Store the deployer keys securely.
- **Evaluators**: Only trusted parties should be added as evaluators. They can influence ecosystem scores but cannot modify other data.
- **Self-Evaluation Prevention**: The contract prevents evaluators from rating their own contributions.

### Data Integrity

- **Immutable Records**: Once a venture is finalized, its status cannot be changed.
- **Capital Tracking**: Capital deployment can only be recorded for active ventures owned by the caller.
- **Score Bounds**: All scores are capped at the maximum value (100) to prevent overflow attacks.

### Best Practices

1. **Key Management**: Use hardware wallets for the contract owner account
2. **Evaluator Vetting**: Implement off-chain governance for evaluator selection
3. **Monitoring**: Set up alerts for administrative function calls
4. **Upgrade Path**: Consider deploying through a proxy pattern for future upgrades
5. **Input Validation**: All user inputs are validated before processing

### Known Limitations

- Venture names and founder names are limited to 64 ASCII characters
- Contribution descriptions are limited to 128 ASCII characters
- Historical scorecards require knowing the exact block height
- No built-in mechanism for disputing evaluator ratings

### Audit Recommendations

Before mainnet deployment, consider:

1. Professional security audit of the Clarity contract
2. Formal verification of score calculation logic
3. Stress testing with simulated high-volume usage
4. Community review period for feedback

## License

This project is open source. See the LICENSE file for details.

---

For questions, issues, or contributions, please open an issue in the repository.
