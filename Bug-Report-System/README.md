# Bug Bounty Smart Contract

A decentralized platform for managing security bug bounties on the Stacks blockchain.

## Overview

This smart contract provides a trustless system for security researchers to submit bug reports and receive bounties based on the severity of discovered vulnerabilities. The contract supports multiple severity levels, authorized verifiers for bug review, and automated bounty payments.

## Features

- **Bug Report Submission**: Security researchers can submit detailed bug reports with severity classifications
- **Multi-tier Severity System**: Four severity levels (Critical, High, Medium, Low) with corresponding bounty amounts
- **Authorized Verifiers**: Designated reviewers who can approve or reject bug submissions
- **Automated Bounty Payments**: Owner-initiated payments to approved bug reporters
- **Reporter Statistics**: Track individual reporter performance and earnings
- **Configurable Bounties**: Owner can adjust bounty amounts for each severity level
- **Contract Pause Mechanism**: Emergency pause functionality for contract maintenance
- **Fund Management**: Secure funding and withdrawal mechanisms

## Contract Constants

### Error Codes
- `u100`: Owner only operation
- `u101`: Bug not found
- `u102`: Unauthorized access
- `u103`: Already exists
- `u104`: Invalid status
- `u105`: Insufficient funds
- `u106`: Already paid
- `u107`: Invalid severity
- `u108`: Invalid amount
- `u109`: Bug not approved
- `u110`: Cannot verify own bug
- `u111`: Invalid input
- `u112`: Invalid principal

### Severity Levels
- **Critical** (u4): 50 STX default bounty
- **High** (u3): 20 STX default bounty
- **Medium** (u2): 5 STX default bounty
- **Low** (u1): 1 STX default bounty

### Bug Status Values
- **Submitted** (u1): Initial submission state
- **Under Review** (u2): Bug is being evaluated
- **Approved** (u3): Bug approved for payment
- **Rejected** (u4): Bug rejected
- **Paid** (u5): Bounty has been paid

## Data Structures

### Bug Report
```clarity
{
    reporter: principal,
    title: string-ascii 100,
    description: string-ascii 500,
    severity: uint,
    status: uint,
    bounty-amount: uint,
    verifier: optional principal,
    submitted-at: uint,
    verified-at: optional uint,
    paid-at: optional uint
}
```

### Reporter Statistics
```clarity
{
    total-bugs: uint,
    approved-bugs: uint,
    total-earned: uint
}
```

## Public Functions

### Administrative Functions

#### add-verifier
```clarity
(add-verifier (verifier principal))
```
Adds an authorized verifier who can review and approve bug reports. Owner only.

#### remove-verifier
```clarity
(remove-verifier (verifier principal))
```
Removes verifier authorization. Owner only.

#### set-contract-paused
```clarity
(set-contract-paused (paused bool))
```
Pauses or unpauses the contract. When paused, new bug submissions are disabled. Owner only.

#### update-bounty-amount
```clarity
(update-bounty-amount (severity uint) (amount uint))
```
Updates the default bounty amount for a specific severity level. Owner only.

#### set-min-bounty
```clarity
(set-min-bounty (amount uint))
```
Sets the minimum bounty amount that can be awarded. Owner only.

#### withdraw-funds
```clarity
(withdraw-funds (amount uint) (recipient principal))
```
Withdraws STX from the contract to a specified recipient. Owner only.

### Reporter Functions

#### submit-bug
```clarity
(submit-bug (title string-ascii 100) (description string-ascii 500) (severity uint))
```
Submits a new bug report with title, description, and severity level. Returns the bug ID.

Requirements:
- Contract must not be paused
- Title and description must not be empty
- Severity must be valid (1-4)

### Verifier Functions

#### mark-under-review
```clarity
(mark-under-review (bug-id uint))
```
Changes bug status to "under review". Owner or authorized verifier only.

#### approve-bug
```clarity
(approve-bug (bug-id uint) (final-bounty uint))
```
Approves a bug report and sets the final bounty amount. Owner or authorized verifier only.

Requirements:
- Cannot approve own bug report
- Bug must be in submitted or under-review status
- Final bounty must meet minimum amount

#### reject-bug
```clarity
(reject-bug (bug-id uint))
```
Rejects a bug report. Owner or authorized verifier only.

Requirements:
- Cannot reject own bug report
- Bug must be in submitted or under-review status

### Payment Functions

#### pay-bounty
```clarity
(pay-bounty (bug-id uint))
```
Pays the bounty to the bug reporter. Owner only.

Requirements:
- Bug must be approved
- Bug must not have been paid already
- Contract must have sufficient balance

#### fund-contract
```clarity
(fund-contract (amount uint))
```
Deposits STX into the contract to fund bounty payments. Anyone can call this function.

## Read-Only Functions

### get-bug
```clarity
(get-bug (bug-id uint))
```
Returns complete details for a specific bug report.

### get-reporter-stats
```clarity
(get-reporter-stats (reporter principal))
```
Returns statistics for a specific reporter including total bugs submitted, approved bugs, and total earnings.

### is-verifier
```clarity
(is-verifier (address principal))
```
Checks if an address is an authorized verifier.

### get-contract-owner
```clarity
(get-contract-owner)
```
Returns the contract owner's address.

### get-bug-count
```clarity
(get-bug-count)
```
Returns the total number of bugs submitted.

### is-contract-paused
```clarity
(is-contract-paused)
```
Returns whether the contract is currently paused.

### get-bounty-amounts
```clarity
(get-bounty-amounts)
```
Returns the current bounty amounts for all severity levels.

### get-min-bounty
```clarity
(get-min-bounty)
```
Returns the minimum bounty amount.

### get-contract-balance
```clarity
(get-contract-balance)
```
Returns the current STX balance of the contract.