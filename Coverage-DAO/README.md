# Decentralized Insurance DAO Smart Contract

## Overview

The Decentralized Insurance DAO is a comprehensive blockchain-based insurance platform built on Stacks that enables community-driven insurance coverage through governance mechanisms. The platform allows users to create insurance policies, submit claims, and participate in governance decisions through token staking.

## Features

### Core Insurance Functions
- **Policy Creation**: Users can create insurance policies with customizable coverage amounts and durations
- **Multiple Policy Types**: Support for auto, health, home, and life insurance with different risk factors
- **Claims Management**: Submit and process insurance claims through community voting
- **Risk Assessment**: Automated premium calculation based on policy type and risk factors

### Governance System
- **Decentralized Voting**: Stakeholders vote on claims approval and governance proposals
- **Token Staking**: Users stake STX tokens to gain voting rights
- **Proposal System**: Create and vote on fee changes, parameter updates, and treasury withdrawals
- **Treasury Management**: Community-controlled fund management

### Security Features
- **Input Validation**: Comprehensive validation of all user inputs
- **Access Control**: Role-based permissions for contract operations
- **Cooldown Periods**: Protection mechanisms for token unstaking
- **Vote Tracking**: Prevention of double voting on proposals and claims

## Contract Architecture

### Data Structures

**Policies**
- Policy ID, owner, coverage amount, premium
- Start/end blocks, status, policy type
- Optional metadata for additional information

**Claims**
- Claim ID, associated policy, claimant
- Amount, description, evidence hash
- Voting tallies and status tracking

**User Stakes**
- Staked amount and voting power
- Stake timestamp for cooldown enforcement

**Governance Proposals**
- Proposal type, title, description
- Target values and voting results
- Execution status and timestamps

### Key Constants

```clarity
MINIMUM-PREMIUM: 100,000 micro-STX (0.1 STX)
MINIMUM-COVERAGE: 1,000,000 micro-STX (1 STX)
GOVERNANCE-THRESHOLD: 1,000,000 micro-STX (1 STX)
VOTING-PERIOD: 1,440 blocks (~10 days)
CLAIM-PROCESSING-PERIOD: 144 blocks (~1 day)
```

## Functions

### Public Functions

#### Governance
- `stake-for-governance(amount)` - Stake STX tokens to gain voting rights
- `unstake(amount)` - Withdraw staked tokens after cooldown period
- `create-proposal(type, title, description, target-value)` - Create governance proposal
- `vote-on-proposal(proposal-id, support)` - Vote on governance proposals
- `execute-proposal(proposal-id)` - Execute approved proposals

#### Insurance Operations
- `create-policy(coverage-amount, duration-blocks, policy-type, metadata)` - Create new insurance policy
- `submit-claim(policy-id, amount, description, evidence-hash)` - Submit insurance claim
- `vote-on-claim(claim-id, support)` - Vote on claim approval
- `process-claim(claim-id)` - Process claim after voting period
- `cancel-expired-policy(policy-id)` - Cancel expired policies

#### Administrative
- `initialize-risk-factors()` - Set up risk factors for policy types (owner only)

### Read-Only Functions

- `get-policy(policy-id)` - Retrieve policy information
- `get-claim(claim-id)` - Retrieve claim information
- `get-user-stake(user)` - Get user's stake information
- `get-proposal(proposal-id)` - Get proposal details
- `get-premium-pool(policy-type)` - Get premium pool statistics
- `get-contract-stats()` - Get overall contract statistics
- `get-risk-factors(policy-type)` - Get risk factors for policy type
- `get-premium-quote(coverage-amount, policy-type, duration-blocks)` - Calculate premium quote
- `has-active-policy(user, policy-id)` - Check if user has active policy

## Usage Examples

### Creating a Policy

```clarity
;; Create a 6-month auto insurance policy with 50 STX coverage
(contract-call? .insurance-dao create-policy 
  u50000000    ;; 50 STX coverage
  u4320        ;; ~30 days duration
  "auto"       ;; policy type
  (some u"My car insurance policy"))
```

### Submitting a Claim

```clarity
;; Submit a claim for 10 STX on policy #1
(contract-call? .insurance-dao submit-claim
  u1           ;; policy ID
  u10000000    ;; 10 STX claim amount
  u"Car accident claim with police report"
  (some 0x1234567890abcdef...)) ;; evidence hash
```

### Staking for Governance

```clarity
;; Stake 5 STX to participate in governance
(contract-call? .insurance-dao stake-for-governance u5000000)
```

## Error Codes

- `ERR-NOT-AUTHORIZED (401)` - Insufficient permissions
- `ERR-INVALID-POLICY (402)` - Invalid policy parameters
- `ERR-INSUFFICIENT-FUNDS (403)` - Insufficient balance
- `ERR-POLICY-NOT-FOUND (404)` - Policy does not exist
- `ERR-CLAIM-NOT-FOUND (405)` - Claim does not exist
- `ERR-ALREADY-EXISTS (406)` - Resource already exists
- `ERR-INVALID-AMOUNT (407)` - Invalid amount specified
- `ERR-POLICY-EXPIRED (408)` - Policy has expired
- `ERR-CLAIM-ALREADY-PROCESSED (409)` - Claim already processed
- `ERR-VOTING-PERIOD-ENDED (410)` - Voting period has ended
- `ERR-ALREADY-VOTED (411)` - User has already voted
- `ERR-INSUFFICIENT-STAKE (412)` - Insufficient staked tokens
- `ERR-INVALID-PARAMETERS (413)` - Invalid function parameters

## Risk Factors

The contract includes predefined risk factors for different policy types:

- **Auto Insurance**: 3% base rate, 120% risk multiplier, 50 STX max coverage
- **Health Insurance**: 4% base rate, 150% risk multiplier, 100 STX max coverage
- **Home Insurance**: 2.5% base rate, 110% risk multiplier, 200 STX max coverage
- **Life Insurance**: 2% base rate, 100% risk multiplier, 500 STX max coverage

## Premium Calculation

Premiums are calculated using the formula:
```
Base Premium = (Coverage × Base Rate) / 10,000
Risk Adjusted = (Base Premium × Risk Multiplier) / 100
Final Premium = Risk Adjusted + (Risk Adjusted × Duration Factor) / 10
```

## Governance Process

1. **Proposal Creation**: Stakeholders with minimum threshold create proposals
2. **Voting Period**: 10-day voting period for all proposals
3. **Vote Counting**: Votes weighted by staked token amount
4. **Execution**: Approved proposals automatically execute after voting ends

## Security Considerations

- All user inputs are validated and sanitized
- Voting power is based on staked tokens with cooldown periods
- Claims require community consensus for approval
- Treasury withdrawals require governance approval
- Role-based access control for administrative functions

## Deployment Requirements

- Stacks blockchain environment
- Clarity smart contract runtime
- Minimum STX balance for contract deployment
- Access to deploy contracts on chosen network

## Testing

Before deployment, ensure comprehensive testing of:
- Policy creation and management
- Claims submission and processing
- Governance voting mechanisms
- Token staking and unstaking
- Error handling and edge cases
- Access control mechanisms