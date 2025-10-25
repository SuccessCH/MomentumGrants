# MomentumGrants

A decentralized quadratic funding protocol built on Stacks that enables democratic allocation of grants to community projects.

## Overview

MomentumGrants implements a quadratic funding mechanism where community contributions are amplified by a matching pool. The protocol ensures that projects with broader community support receive proportionally larger matching funds, promoting democratic resource allocation.

## Key Features

- **Quadratic Funding**: Projects are matched based on the square root of their backer count, amplifying grassroots support
- **Time-bound Rounds**: Funding rounds have defined start and end blocks for transparent coordination
- **Matching Pools**: Community members can contribute to matching pools to amplify individual contributions
- **Direct Payouts**: Grant recipients claim their funds directly after round finalization
- **Transparent Records**: All contributions and applications are recorded on-chain

## How It Works

### For Round Coordinators

1. **Create a Funding Round**: Initialize a new round with a title, description, and duration
2. **Build Matching Pool**: Accept contributions to the matching pool from sponsors
3. **Accept Applications**: Projects submit grant applications during the open period
4. **Finalize Round**: Close the round after the end block and enable payouts

### For Grant Applicants

1. **Submit Application**: Propose your project with a title and description
2. **Gather Support**: Community members contribute STX to support your application
3. **Claim Grant**: After round finalization, claim your contributions plus matching funds

### For Community Backers

1. **Review Applications**: Browse projects seeking funding
2. **Contribute**: Support projects with STX contributions
3. **Amplify Impact**: Your contribution is matched quadratically from the pool

## Contract Functions

### Public Functions

- `create-funding-round` - Initialize a new funding round
- `fund-matching-pool` - Contribute to the matching pool
- `submit-application` - Submit a grant application
- `contribute-to-grant` - Back a specific application
- `finalize-round` - Close the round and enable payouts (coordinator only)
- `claim-grant` - Claim awarded funds (applicant only)

### Read-Only Functions

- `get-funding-round` - Retrieve round details
- `get-grant-application` - Get application information
- `get-contribution-record` - View individual contributions
- `calculate-matching-amount` - Calculate quadratic matching for an application

## Quadratic Funding Formula

The matching amount for each application is calculated as:

```
matching_amount = sqrt(backer_count) × base_amount
```

This ensures that projects with more unique backers (regardless of contribution size) receive larger matches, preventing plutocratic influence.

## Security Features

- Time-locked rounds prevent premature actions
- Duplicate contribution prevention
- Authorization checks for coordinators and applicants
- Transparent on-chain record keeping
- Maximum platform fee cap (10%)

## Example Usage

```clarity
;; Create a funding round
(contract-call? .momentum-grants create-funding-round 
  "Q1 2025 Community Grants" 
  "Supporting innovative Stacks ecosystem projects"
  u2016) ;; ~2 weeks in blocks

;; Fund the matching pool
(contract-call? .momentum-grants fund-matching-pool u1 u10000000000) ;; 10,000 STX

;; Submit an application
(contract-call? .momentum-grants submit-application
  u1
  "DeFi Education Platform"
  "Building comprehensive tutorials for Stacks DeFi protocols")

;; Contribute to a grant
(contract-call? .momentum-grants contribute-to-grant u1 u1 u5000000) ;; 5 STX

;; After round ends, finalize
(contract-call? .momentum-grants finalize-round u1)

;; Applicant claims their grant
(contract-call? .momentum-grants claim-grant u1 u1)
```