# Cognoscenti Harvest Protocol

A decentralized smart contract for crowdsourced data collection with built-in validation and merit-based rewards on the Stacks blockchain.

## Overview

The Cognoscenti Harvest Protocol enables orchestrators to create intelligence-gathering expeditions where scribes (contributors) can submit data in exchange for bounties. All submissions undergo validation before rewards are distributed, ensuring data quality and integrity.

## Key Features

- **Expedition Creation**: Orchestrators fund data collection missions with customizable parameters
- **Decentralized Submission**: Scribes contribute data with IPFS storage references
- **Quality Validation**: Orchestrators review and approve/reject submissions
- **Automated Rewards**: Approved scribes claim bounties with built-in protocol levy (5% default)
- **Reputation Tracking**: Persistent prestige scores track scribe performance
- **Time-Bounded Missions**: Expeditions have configurable expiration blocks

## Core Components

### Expeditions
Data collection campaigns with the following properties:
- **Orchestrator**: Creator and validator of the expedition
- **Bounty**: STX reward per approved chronicle
- **Endowment**: Total STX budget (bounty × max chronicles)
- **Thresholds**: Minimum and maximum chronicle limits
- **Duration**: Block-height based expiration

### Chronicles
Individual data submissions containing:
- **Scribe**: Contributor's principal address
- **Data Hash**: SHA-256 hash for verification
- **IPFS CID**: Decentralized storage reference
- **Validation Status**: Approval state and adjudicator

### Prestige System
Tracks scribe reputation across all expeditions:
- Total chronicles submitted
- Approved chronicles count
- Total STX accrued from bounties

## Primary Functions

### For Orchestrators

#### `initiate-expedition`
Creates a new data collection expedition.
```clarity
(initiate-expedition 
  title 
  description 
  bounty-per-chronicle 
  min-chronicles 
  max-chronicles 
  duration-blocks)
```
- Locks total endowment in contract
- Returns expedition ID
- Requires: `bounty-per-chronicle > 0`, `max-chronicles > min-chronicles`

#### `adjudicate-chronicle`
Validates a submitted chronicle.
```clarity
(adjudicate-chronicle chronicle-id approve)
```
- Only orchestrator can validate
- Sets approval status (true/false)
- Updates scribe prestige on approval

#### `terminate-expedition`
Closes an active expedition.
```clarity
(terminate-expedition expedition-id)
```
- Returns remaining endowment to orchestrator
- Prevents new submissions

### For Scribes

#### `inscribe-chronicle`
Submits data to an expedition.
```clarity
(inscribe-chronicle expedition-id data-hash ipfs-cid)
```
- Requires active expedition within expiration
- Increments expedition chronicle count
- Updates scribe metrics

#### `claim-bounty`
Claims reward for an approved chronicle.
```clarity
(claim-bounty chronicle-id)
```
- Requires validation and approval
- Transfers net bounty to scribe
- Transfers protocol levy to sovereign
- Updates prestige and metrics

### Read-Only Functions

- `get-expedition`: Retrieve expedition details
- `get-chronicle`: Retrieve chronicle details
- `get-scribe-metrics`: View scribe stats for specific expedition
- `get-scribe-prestige`: View overall scribe reputation
- `calculate-bounty`: Preview gross/net bounty and levy breakdown

### Administrative Functions

#### `set-protocol-levy`
Adjusts the protocol fee percentage (max 20%).
```clarity
(set-protocol-levy new-levy)
```
- Only callable by protocol-sovereign
- Default: 5%

#### `emergency-reclamation`
Emergency withdrawal of expedition funds.
```clarity
(emergency-reclamation expedition-id)
```
- Only callable by protocol-sovereign
- Terminates expedition and transfers remaining endowment

## Workflow Example

1. **Orchestrator** initiates expedition with 1,000 STX endowment (10 STX × 100 max chronicles)
2. **Scribe** discovers expedition and inscribes chronicle with data hash and IPFS link
3. **Orchestrator** reviews submission and adjudicates (approves/rejects)
4. **Scribe** claims bounty if approved (receives 9.5 STX after 5% levy)
5. **Orchestrator** terminates expedition when complete or expired
6. Remaining endowment returns to orchestrator

## Economic Model

### Bounty Distribution
- **Gross Bounty**: Set by orchestrator per chronicle
- **Protocol Levy**: 5% default (configurable 0-20%)
- **Net Bounty**: 95% to approved scribe

### Example Calculation
For 10 STX bounty:
- Gross: 10 STX
- Levy: 0.5 STX (5%)
- Net to Scribe: 9.5 STX

## Security Features

- **Access Control**: Orchestrator-only validation and termination
- **Double-Claim Prevention**: Chronicles can only be paid once
- **Budget Validation**: Ensures sufficient endowment before payouts
- **Time Constraints**: Block-height based expiration enforcement
- **Immutable Records**: On-chain audit trail of all chronicles

## Error Codes

- `u100`: Sovereign-only operation
- `u101`: Expedition/chronicle not found
- `u102`: Unauthorized access
- `u103`: Already exists/paid
- `u104`: Invalid amount/parameters
- `u105`: Expedition inactive/expired
- `u106`: Already submitted
- `u107`: Insufficient funds
- `u108`: Invalid validation status
- `u109`: No submissions available
- `u110`: Already validated

## Use Cases

- **Research Data Collection**: Academic studies requiring crowdsourced observations
- **Market Intelligence**: Gathering pricing data, reviews, or competitive analysis
- **Environmental Monitoring**: Distributed sensor data from geographic locations
- **Content Curation**: Quality-controlled aggregation of specific content types
- **Training Data**: Machine learning datasets with human validation

## Integration Guide

### Deployment
Deploy contract to Stacks blockchain with desired protocol-sovereign address.

### Frontend Integration
1. Query active expeditions using `get-expedition-nonce` and `get-expedition`
2. Display expedition details and bounty calculations
3. Enable scribes to submit via `inscribe-chronicle` with file upload to IPFS
4. Orchestrators validate through `adjudicate-chronicle` interface
5. Scribes claim rewards via `claim-bounty` button

### IPFS Integration
Store submission data on IPFS and reference CID in chronicles:
```javascript
const cid = await ipfs.add(dataFile)
await contract.inscribeChronicle(expeditionId, dataHash, cid)
```

## Future Enhancements

- Multi-signature validation for complex approval workflows
- Reputation-weighted bounties based on scribe prestige
- Automated validation using oracle services
- Dispute resolution mechanisms
- Staking requirements for high-value expeditions

