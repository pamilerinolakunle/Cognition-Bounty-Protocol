# Cognition Bounty Protocol

A decentralized smart contract built on Stacks blockchain for managing knowledge-gathering quests, contributor rewards, and insight collection.

## Overview

The Cognition Bounty Protocol enables knowledge seekers to create incentivized quests where contributors submit insights in exchange for STX rewards. The protocol handles escrow, reward distribution, and tracks metrics for all participants.

## Key Features

- **Quest Creation**: Knowledge seekers fund quests with a predetermined treasury
- **Trustless Escrow**: Funds are locked in the contract until rewards are dispersed
- **Contributor Verification**: Hash-based insight submission prevents duplicate entries
- **Batch Payouts**: Process up to 20 contributor rewards in a single transaction
- **Protocol Commission**: Configurable fee (default 5%, max 20%) on all rewards

## Contract Architecture

### Roles

| Role | Description |
|------|-------------|
| Protocol Architect | Contract deployer; receives commissions and can adjust fee rates |
| Knowledge Seeker | Creates and funds quests; approves contributor rewards |
| Contributor | Submits insights to active quests; receives bounties upon approval |

### Core Functions

**For Knowledge Seekers:**
- `initiate-quest (quest-label, bounty-per-contributor, max-contributors)` — Creates a new quest and escrows funds
- `disperse-bounty (quest-id, contributor)` — Releases reward to an approved contributor
- `mass-disperse-bounties (quest-id, contributors-roster)` — Batch reward distribution (max 20)
- `terminate-quest (quest-id)` — Closes quest and refunds remaining treasury

**For Contributors:**
- `contribute-to-quest (quest-id, insight-hash)` — Submit a 32-byte hash of your insight data

**For Protocol Architect:**
- `adjust-protocol-commission (new-commission)` — Update commission rate (max 20%)

### Read-Only Functions

| Function | Returns |
|----------|---------|
| `get-insight-quest (quest-id)` | Quest details |
| `get-contributor-record (quest-id, contributor)` | Contribution status |
| `get-seeker-metrics (seeker)` | Knowledge seeker statistics |
| `get-contributor-metrics (contributor)` | Contributor statistics |
| `get-protocol-commission-rate` | Current commission percentage |
| `has-contributed (quest-id, contributor)` | Boolean participation check |

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-architect-only` | Caller is not the protocol architect |
| u101 | `err-not-found` | Quest or record does not exist |
| u102 | `err-unauthorized` | Caller lacks permission for this action |
| u103 | `err-already-exists` | Reward already dispersed |
| u104 | `err-invalid-amount` | Zero or invalid value provided |
| u105 | `err-insufficient-funds` | Treasury cannot cover the bounty |
| u106 | `err-quest-closed` | Quest has reached max contributors |
| u107 | `err-already-contributed` | Contributor already submitted to this quest |
| u108 | `err-quest-not-active` | Quest is inactive or terminated |

## Usage Example

```clarity
;; 1. Knowledge seeker creates a quest (100 STX per contributor, max 10 contributors)
(contract-call? .cognition-bounty initiate-quest "Consumer Preferences Q4" u100000000 u10)

;; 2. Contributor submits insight hash
(contract-call? .cognition-bounty contribute-to-quest u1 0x1234...abcd)

;; 3. Knowledge seeker approves and disperses bounty
(contract-call? .cognition-bounty disperse-bounty u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; 4. Knowledge seeker closes quest and reclaims unused funds
(contract-call? .cognition-bounty terminate-quest u1)
```

## Fee Structure

Rewards are split as follows:
- **Contributor**: 95% of bounty (net bounty)
- **Protocol**: 5% commission (configurable up to 20%)

## Security Considerations

- Funds are held in contract escrow until explicitly released
- Only the quest creator can disperse rewards or terminate quests
- Contributors cannot submit multiple entries to the same quest
- Insight data is stored as hashes to preserve privacy while proving submission
