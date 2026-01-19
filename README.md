# BotMetric

On-chain performance metrics and legitimacy scoring for trading bot addresses on the Stacks blockchain. BotMetric creates a transparent bot derivative by tracking trade performance, calculating legitimacy scores, and enabling a decentralized vouch-based reputation system.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

BotMetric provides a decentralized reputation layer for trading bots operating on the Stacks blockchain. By tracking on-chain metrics including trade success rates, volume, and community vouches, the contract calculates a legitimacy score (0-100) that helps users assess bot reliability before interacting with them.

The system supports both verified registration through authorized reporters and permissionless self-registration, with different initial trust levels. Bots that consistently fail trades are automatically suspended when their score falls below the threshold.

## Features

- **Legitimacy Scoring**: Dynamic scoring algorithm (0-100) based on trade success rate and community vouches
- **Trade Metrics Tracking**: Records successful trades, failed trades, and total volume per bot
- **Vouch System**: Community-driven reputation where users can vouch for trusted bots
- **Auto-Suspension**: Bots with legitimacy scores at or below 20 are automatically suspended
- **Dual Registration**: Verified registration (score: 50) via authorized reporters or self-registration (score: 30)
- **Batch Operations**: Efficient batch recording of multiple trades in a single transaction
- **Metadata Support**: Optional URI field for off-chain bot metadata storage
- **Access Control**: Role-based permissions with owner and authorized reporter roles

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Max Legitimacy Score | 100 |
| Min Legitimacy Score | 0 |
| Suspension Threshold | 20 |
| Vouch Score Bonus | 5 points |
| Verified Registration Initial Score | 50 |
| Self-Registration Initial Score | 30 |

### Data Structures

**Bot Metrics**
```clarity
{
    registered-at: uint,
    total-trades: uint,
    successful-trades: uint,
    failed-trades: uint,
    total-volume: uint,
    legitimacy-score: uint,
    vouch-count: uint,
    last-activity: uint,
    is-suspended: bool,
    metadata-uri: (optional (string-utf8 256))
}
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-BOT-NOT-FOUND | Bot address not registered |
| u102 | ERR-BOT-ALREADY-REGISTERED | Bot address already exists |
| u103 | ERR-INVALID-SCORE | Score exceeds maximum (100) |
| u104 | ERR-INVALID-VOLUME | Volume must be greater than 0 |
| u105 | ERR-SELF-VOUCH-NOT-ALLOWED | Cannot vouch for yourself |
| u106 | ERR-ALREADY-VOUCHED | Already vouched for this bot |
| u107 | ERR-BOT-SUSPENDED | Bot is currently suspended |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/BotMetric.git
cd BotMetric
```

2. Install dependencies:
```bash
cd BotMetric_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Register a Bot (Authorized Reporter)

```clarity
;; Register a new bot with metadata URI
(contract-call? .BotMetric register-bot
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9GE5P
    (some u"https://example.com/bot-metadata.json"))
```

### Self-Register as a Bot

```clarity
;; Self-register with optional metadata
(contract-call? .BotMetric self-register
    (some u"https://example.com/my-bot-info.json"))
```

### Record Trades

```clarity
;; Record a successful trade with volume
(contract-call? .BotMetric record-successful-trade
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9GE5P
    u1000000)

;; Record a failed trade
(contract-call? .BotMetric record-failed-trade
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9GE5P)

;; Batch record multiple trades
(contract-call? .BotMetric batch-record-trades
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9GE5P
    u10   ;; successful trades
    u2    ;; failed trades
    u5000000)  ;; total volume
```

### Vouch for a Bot

```clarity
;; Vouch for a bot's legitimacy (adds 5 points to their score)
(contract-call? .BotMetric vouch-for-bot
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9GE5P)
```

### Query Bot Information

```clarity
;; Get full bot metrics
(contract-call? .BotMetric get-bot-metrics
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9GE5P)

;; Get legitimacy score only
(contract-call? .BotMetric get-legitimacy-score
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9GE5P)

;; Get success rate (0-100%)
(contract-call? .BotMetric get-success-rate
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9GE5P)

;; Get performance summary
(contract-call? .BotMetric get-performance-summary
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKQ9GE5P)
```

## Contract Functions

### Admin Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `transfer-ownership` | `new-owner: principal` | Transfer contract ownership to a new address |
| `add-reporter` | `reporter: principal` | Grant authorized reporter permissions |
| `remove-reporter` | `reporter: principal` | Revoke authorized reporter permissions |
| `adjust-score` | `bot-address: principal, new-score: uint` | Manually set a bot's legitimacy score |
| `suspend-bot` | `bot-address: principal` | Suspend a bot from the system |
| `reinstate-bot` | `bot-address: principal` | Reinstate a suspended bot |

### Registration Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-bot` | `bot-address: principal, metadata-uri: (optional (string-utf8 256))` | Register a bot (requires reporter/owner) |
| `self-register` | `metadata-uri: (optional (string-utf8 256))` | Self-register as a bot (lower initial score) |

### Metrics Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `record-successful-trade` | `bot-address: principal, volume: uint` | Record a successful trade |
| `record-failed-trade` | `bot-address: principal` | Record a failed trade |
| `batch-record-trades` | `bot-address: principal, successful-count: uint, failed-count: uint, volume: uint` | Batch record multiple trades |
| `update-metadata-uri` | `bot-address: principal, new-uri: (optional (string-utf8 256))` | Update bot metadata URI |

### Vouch Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `vouch-for-bot` | `bot-address: principal` | Vouch for a bot's legitimacy |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-bot-metrics` | `bot-address: principal` | Full bot metrics tuple or none |
| `get-legitimacy-score` | `bot-address: principal` | Legitimacy score (0-100) or none |
| `get-success-rate` | `bot-address: principal` | Success rate percentage or none |
| `get-performance-summary` | `bot-address: principal` | Summary tuple with key metrics |
| `is-bot-registered` | `bot-address: principal` | Boolean |
| `is-bot-suspended` | `bot-address: principal` | Boolean |
| `has-vouched` | `voucher: principal, bot-address: principal` | Boolean |
| `get-vouch` | `voucher: principal, bot-address: principal` | Vouch details or none |
| `get-total-bots` | - | Total registered bot count |
| `get-total-vouches` | - | Total vouches issued |
| `get-contract-owner` | - | Owner principal |
| `is-reporter` | `address: principal` | Boolean |

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
cd BotMetric_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Apply the deployment:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Generate and review the deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Apply the deployment:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

1. Add authorized reporters:
```clarity
(contract-call? .BotMetric add-reporter 'SP_REPORTER_ADDRESS)
```

2. Verify contract state:
```clarity
(contract-call? .BotMetric get-contract-owner)
(contract-call? .BotMetric get-total-bots)
```

## Security Notes

### Access Control

- **Contract Owner**: Has full administrative privileges including transferring ownership, managing reporters, adjusting scores, and suspending/reinstating bots
- **Authorized Reporters**: Can register bots and record trade metrics; cannot perform admin functions
- **General Users**: Can self-register, vouch for bots, and query data

### Trust Assumptions

- Authorized reporters are trusted to submit accurate trade data
- Self-registered bots start with a lower score (30 vs 50) to reflect lower initial trust
- The vouch system relies on honest community participation

### Scoring Algorithm

The legitimacy score combines:
- Historical success rate (weighted)
- Current score (weighted for stability)
- Vouch bonuses (capped at max score)

Bots are automatically suspended when their score falls to 20 or below.

### Best Practices

1. **Reporter Management**: Carefully vet addresses before granting reporter privileges
2. **Score Monitoring**: Monitor for unusual score patterns that may indicate manipulation
3. **Vouch Verification**: Consider implementing additional off-chain verification for high-value vouches
4. **Metadata Validation**: Validate metadata URIs point to legitimate resources before trusting

### Known Limitations

- Trade data is reported by authorized parties; the contract does not verify trades on-chain
- Vouch sybil attacks are possible if an attacker controls multiple addresses
- Score calculation uses integer division which may result in minor precision loss

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

Built on Stacks | Powered by Clarity
