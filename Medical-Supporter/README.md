# Decentralized Medical Treatment Crowdfunding Platform Contract

A blockchain-based smart contract for transparent healthcare fundraising built on the Stacks blockchain using Clarity. This platform enables patients to create verified medical fundraising campaigns with automated fund distribution, contributor tracking, and refund mechanisms.

## Overview

This smart contract provides a trustless crowdfunding solution for medical treatments, featuring:

- Transparent campaign management with on-chain verification
- Automated fund distribution with platform fee handling
- Comprehensive contributor tracking and refund mechanisms
- Medical verification workflow for campaign legitimacy
- Creator and backer portfolio management

## Features

### Campaign Management
- Create campaigns with customizable funding goals and durations
- Set minimum and maximum funding targets
- Automatic status updates based on funding progress
- Campaign cancellation capabilities for creators and administrators

### Donation System
- Direct contributions to active campaigns
- Real-time tracking of raised amounts
- Automatic campaign status updates when goals are reached
- Prevention of over-funding beyond target amounts

### Fund Withdrawal
- Beneficiary-controlled withdrawals for verified campaigns
- Automatic platform fee calculation and distribution
- Support for partial withdrawals
- Withdrawal tracking and audit trail

### Refund Mechanism
- Automatic refund eligibility for failed campaigns
- Refunds available for expired campaigns below funding goals
- Refunds for cancelled or rejected campaigns
- Individual contributor refund processing

### Verification System
- Three-state medical verification workflow: pending, approved, rejected
- Administrator-controlled verification status updates
- Withdrawal restrictions based on verification status

## Constants and Configuration

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (u100)`: Unauthorized operation attempt
- `ERR-CAMPAIGN-NOT-FOUND (u101)`: Campaign does not exist
- `ERR-CAMPAIGN-ALREADY-EXISTS (u102)`: Duplicate campaign ID
- `ERR-INVALID-GOAL-AMOUNT (u103)`: Funding goal outside allowed range
- `ERR-INVALID-DURATION (u104)`: Campaign duration outside limits
- `ERR-CAMPAIGN-EXPIRED (u105)`: Campaign deadline has passed
- `ERR-CAMPAIGN-NOT-ACTIVE (u106)`: Campaign is not in active status
- `ERR-INSUFFICIENT-FUNDS (u107)`: Insufficient balance for operation
- `ERR-INVALID-AMOUNT (u108)`: Invalid amount specified
- `ERR-WITHDRAWAL-NOT-ALLOWED (u109)`: Withdrawal conditions not met
- `ERR-REFUND-NOT-AVAILABLE (u110)`: Refund not eligible
- `ERR-ALREADY-CONTRIBUTED (u111)`: Duplicate contribution detected
- `ERR-NO-CONTRIBUTION-FOUND (u112)`: No contribution record exists
- `ERR-GOAL-ALREADY-REACHED (u113)`: Funding goal already achieved
- `ERR-INVALID-VERIFICATION-STATUS (u114)`: Invalid verification state
- `ERR-INVALID-STRING-INPUT (u115)`: String validation failed

### Financial Constraints
- Minimum funding goal: 1,000,000 microSTX (1 STX)
- Maximum funding goal: 1,000,000,000,000 microSTX (1,000,000 STX)
- Default platform fee: 250 basis points (2.5%)
- Maximum platform fee: 1000 basis points (10%)

### Duration Limits
- Minimum campaign duration: 144 blocks (approximately 1 day)
- Maximum campaign duration: 144,000 blocks (approximately 1000 days)

### Status Codes
**Campaign Status:**
- Active: u1
- Funded: u2
- Expired: u3
- Cancelled: u4

**Verification Status:**
- Pending: u1
- Approved: u2
- Rejected: u3

## Public Functions

### create-campaign
Creates a new medical fundraising campaign.

**Parameters:**
- `title (string-ascii 100)`: Campaign title (1-100 characters)
- `medical-case-description (string-ascii 500)`: Detailed case description (1-500 characters)
- `target-amount (uint)`: Funding goal in microSTX
- `duration-in-blocks (uint)`: Campaign duration in blocks

**Returns:** Campaign ID on success

**Validations:**
- Title and description must meet length requirements
- Target amount must be within min/max range
- Duration must be within allowed limits

### donate-to-campaign
Contributes funds to an active campaign.

**Parameters:**
- `campaign-id (uint)`: Target campaign identifier
- `donation-amount (uint)`: Amount to donate in microSTX

**Returns:** New total raised amount

**Requirements:**
- Campaign must be active and not expired
- Funding goal must not be already reached
- Amount must be greater than zero

### withdraw-funds
Allows beneficiary to withdraw raised funds.

**Parameters:**
- `campaign-id (uint)`: Campaign identifier
- `amount-to-withdraw (uint)`: Withdrawal amount in microSTX

**Returns:** Net amount transferred after fees

**Requirements:**
- Caller must be campaign beneficiary
- Campaign must be funded or verification approved
- Sufficient raised funds must be available

**Fee Structure:**
- Platform fee calculated as: (amount * fee-basis-points) / 10000
- Net amount transferred to beneficiary
- Platform fee transferred to administrator

### claim-refund
Processes refund for contributors of failed campaigns.

**Parameters:**
- `campaign-id (uint)`: Campaign identifier

**Returns:** Refund amount

**Eligibility:**
- Campaign expired without reaching goal
- Campaign cancelled by creator/admin
- Campaign verification rejected
- Contributor has active donation record

### update-verification-status
Updates medical verification status (admin only).

**Parameters:**
- `campaign-id (uint)`: Campaign identifier
- `new-verification-state (uint)`: New verification status (1=pending, 2=approved, 3=rejected)

**Returns:** New verification state

**Authorization:** Platform administrator only

### cancel-campaign
Cancels an active campaign.

**Parameters:**
- `campaign-id (uint)`: Campaign identifier

**Returns:** Campaign ID

**Authorization:** Campaign creator or platform administrator

### set-platform-fee
Updates platform fee percentage (admin only).

**Parameters:**
- `new-fee-basis-points (uint)`: New fee in basis points (max 1000 = 10%)

**Returns:** New fee value

**Authorization:** Platform administrator only

## Read-Only Functions

### get-campaign-info
Retrieves complete campaign details.

**Parameters:**
- `campaign-id (uint)`: Campaign identifier

**Returns:** Campaign data or none

### get-donation-info
Retrieves contributor's donation details.

**Parameters:**
- `campaign-id (uint)`: Campaign identifier
- `backer-address (principal)`: Contributor address

**Returns:** Donation record or none

### get-creator-campaigns
Lists all campaigns created by an address.

**Parameters:**
- `creator-address (principal)`: Creator address

**Returns:** List of campaign IDs

### get-backer-stats
Retrieves contributor's platform statistics.

**Parameters:**
- `backer-address (principal)`: Contributor address

**Returns:** Lifetime donations and campaign count

### get-platform-stats
Retrieves platform-wide statistics.

**Returns:** Object containing:
- Total campaigns created
- Total funds raised
- Current platform fee
- Next campaign ID

### is-campaign-active
Checks if campaign is accepting donations.

**Parameters:**
- `campaign-id (uint)`: Campaign identifier

**Returns:** Boolean indicating active status

### get-blocks-remaining
Calculates remaining blocks until deadline.

**Parameters:**
- `campaign-id (uint)`: Campaign identifier

**Returns:** Remaining blocks or none

### get-funding-percentage
Calculates funding progress in basis points.

**Parameters:**
- `campaign-id (uint)`: Campaign identifier

**Returns:** Percentage (10000 = 100%) or none

## Data Structures

### Campaign Record
```clarity
{
  beneficiary-address: principal,
  title: (string-ascii 100),
  medical-case-description: (string-ascii 500),
  target-amount: uint,
  raised-amount: uint,
  start-block: uint,
  end-block: uint,
  status: uint,
  verification-state: uint,
  backer-count: uint,
  withdrawal-count: uint
}
```

### Contribution Record
```clarity
{
  donated-amount: uint,
  donation-block: uint
}
```

### Creator Portfolio
```clarity
{
  campaign-ids: (list 50 uint)
}
```

### Backer Metrics
```clarity
{
  lifetime-donations: uint,
  campaigns-supported: uint
}
```

## Security Considerations

1. **Access Control**: Administrator functions restricted to platform-administrator principal
2. **Input Validation**: All string inputs validated for length constraints
3. **Amount Validation**: All financial operations validate positive amounts
4. **Status Checks**: Campaign status verified before state-changing operations
5. **Refund Safety**: Contribution records deleted after successful refund to prevent double-claiming
6. **Withdrawal Authorization**: Only beneficiaries can withdraw from their campaigns

## Usage Examples

### Creating a Campaign
```clarity
(contract-call? .medical-crowdfunding create-campaign
  "Heart Surgery for John Doe"
  "Urgent heart surgery required. Medical records available upon request. Estimated cost includes surgery, hospital stay, and rehabilitation."
  u50000000  ;; 50 STX target
  u14400     ;; 100 days duration
)
```

### Making a Donation
```clarity
(contract-call? .medical-crowdfunding donate-to-campaign
  u1         ;; Campaign ID
  u5000000   ;; 5 STX donation
)
```

### Withdrawing Funds
```clarity
(contract-call? .medical-crowdfunding withdraw-funds
  u1          ;; Campaign ID
  u10000000   ;; Withdraw 10 STX
)
```

### Claiming a Refund
```clarity
(contract-call? .medical-crowdfunding claim-refund u1)
```

## Platform Administration

The platform administrator (set as tx-sender at deployment) has exclusive rights to:
- Update verification status of campaigns
- Cancel any active campaign
- Modify platform fee structure (up to 10% maximum)