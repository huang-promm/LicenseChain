# LicenseChain

A comprehensive software licensing invoice protocol built on the Stacks blockchain. LicenseChain enables automated seat management, license upgrades, and invoice tracking for software vendors using smart contracts.

## Overview

LicenseChain provides a decentralized solution for managing software licenses with built-in support for tiered pricing, seat allocation, automatic renewals, and upgrade paths. All license purchases, upgrades, and renewals are tracked on-chain with immutable invoice records.

## Features

- **Tiered Licensing**: Three pre-configured license tiers (Starter, Professional, Enterprise) with customizable pricing
- **Seat Management**: Allocate and revoke seats for individual users within purchased licenses
- **Upgrade Automation**: Seamless upgrade path from lower to higher tiers with automatic cost calculation
- **License Renewal**: Automated renewal process with invoice generation
- **Invoice Tracking**: Immutable on-chain records of all purchases, upgrades, and renewals
- **Customer Management**: Track all licenses associated with each customer address
- **Expiration Handling**: Automatic license expiration based on block height
- **Admin Controls**: Contract owner functions for tier pricing updates and license deactivation
- **Validation**: Built-in checks for seat availability, license validity, and authorization

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0
- **Contract Type**: Smart Contract
- **Token Standard**: STX (native Stacks token for payments)

### License Tiers

| Tier | Base Price | Price per Seat | Max Seats | Duration |
|------|------------|----------------|-----------|----------|
| Starter (1) | 1 STX | 0.2 STX | 5 | ~1 year (52,560 blocks) |
| Professional (2) | 5 STX | 0.5 STX | 25 | ~1 year (52,560 blocks) |
| Enterprise (3) | 20 STX | 0.8 STX | 1,000 | ~1 year (52,560 blocks) |

### Error Codes

- `u100`: Owner-only operation attempted by non-owner
- `u101`: License or resource not found
- `u102`: Unauthorized access attempt
- `u103`: Invalid seat count
- `u104`: Insufficient payment
- `u105`: License expired or inactive
- `u106`: Resource already exists
- `u107`: Invalid tier specified
- `u108`: Seats exceeded available allocation

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- [Node.js](https://nodejs.org/) (v18 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) - For interacting with deployed contracts

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd LicenseChain
```

2. Install dependencies:
```bash
cd LicenseChain_contract
npm install
```

3. Run tests:
```bash
npm test
```

4. Run tests with coverage report:
```bash
npm run test:report
```

5. Watch mode for development:
```bash
npm run test:watch
```

## Usage Examples

### Purchase a New License

Purchase a Professional tier license with 10 seats:

```clarity
(contract-call? .LicenseChain purchase-license u2 u10)
;; Returns: (ok license-id)
;; Cost: 5 STX (base) + 5 STX (10 seats × 0.5 STX) = 10 STX
```

### Upgrade an Existing License

Upgrade from Professional to Enterprise tier with 5 additional seats:

```clarity
(contract-call? .LicenseChain upgrade-license u1 u3 u5)
;; Returns: (ok license-id)
;; Upgrades license #1 to Enterprise tier and adds 5 more seats
```

### Assign a Seat to a User

Assign a seat from your license to a team member:

```clarity
(contract-call? .LicenseChain assign-seat u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok seat-index)
```

### Revoke a Seat Assignment

Remove a seat assignment:

```clarity
(contract-call? .LicenseChain revoke-seat u1 u0)
;; Returns: (ok true)
;; Revokes seat at index 0 from license #1
```

### Renew a License

Renew an existing license for another term:

```clarity
(contract-call? .LicenseChain renew-license u1)
;; Returns: (ok license-id)
;; Extends license expiration by another duration period
```

### Query License Information

Check license details:

```clarity
(contract-call? .LicenseChain get-license u1)
;; Returns license details including customer, tier, seats, expiration

(contract-call? .LicenseChain is-license-valid u1)
;; Returns: (ok true/false)

(contract-call? .LicenseChain get-available-seats u1)
;; Returns: (ok available-seat-count)
```

### Query Customer Licenses

Get all licenses for a customer:

```clarity
(contract-call? .LicenseChain get-customer-licenses 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok (list of license-ids))
```

### Calculate Upgrade Cost

Check the cost before upgrading:

```clarity
(contract-call? .LicenseChain calculate-upgrade-cost u1 u3 u5)
;; Returns: (ok cost-in-micro-stx)
```

## Contract Functions Documentation

### Public Functions

#### `purchase-license (tier-id uint) (seats uint)`
Purchase a new software license.

**Parameters:**
- `tier-id`: License tier (1=Starter, 2=Professional, 3=Enterprise)
- `seats`: Number of seats to purchase

**Returns:** `(ok license-id)` on success

**Payment:** Calculated as `base-price + (seats × price-per-seat)`

---

#### `upgrade-license (license-id uint) (new-tier-id uint) (additional-seats uint)`
Upgrade an existing license to a higher tier with optional additional seats.

**Parameters:**
- `license-id`: ID of license to upgrade
- `new-tier-id`: Target tier (must be higher than current)
- `additional-seats`: Additional seats to add

**Returns:** `(ok license-id)` on success

**Requirements:**
- Must be license owner
- License must be active
- New tier must be higher than current tier
- Total seats must not exceed tier maximum

---

#### `assign-seat (license-id uint) (user principal)`
Assign a seat to a specific user.

**Parameters:**
- `license-id`: ID of the license
- `user`: Principal address of the user

**Returns:** `(ok seat-index)` on success

**Requirements:**
- Must be license owner
- License must be active and not expired
- Available seats must be greater than zero

---

#### `revoke-seat (license-id uint) (seat-index uint)`
Revoke a previously assigned seat.

**Parameters:**
- `license-id`: ID of the license
- `seat-index`: Index of the seat to revoke

**Returns:** `(ok true)` on success

**Requirements:**
- Must be license owner
- Seat must exist

---

#### `renew-license (license-id uint)`
Renew an existing license for another term.

**Parameters:**
- `license-id`: ID of license to renew

**Returns:** `(ok license-id)` on success

**Payment:** Same as original purchase cost

---

#### `deactivate-license (license-id uint)`
Admin function to deactivate a license.

**Parameters:**
- `license-id`: ID of license to deactivate

**Returns:** `(ok true)` on success

**Requirements:** Contract owner only

---

#### `update-tier-pricing (tier-id uint) (base-price uint) (price-per-seat uint)`
Admin function to update tier pricing.

**Parameters:**
- `tier-id`: Tier to update
- `base-price`: New base price in micro-STX
- `price-per-seat`: New per-seat price in micro-STX

**Returns:** `(ok true)` on success

**Requirements:** Contract owner only

### Read-Only Functions

#### `get-license (license-id uint)`
Retrieve complete license information.

**Returns:** License data including customer, tier, seats, expiration, and status

---

#### `get-invoice (invoice-id uint)`
Retrieve invoice details.

**Returns:** Invoice data including amount, customer, and payment timestamp

---

#### `get-tier-info (tier-id uint)`
Get pricing and features for a specific tier.

**Returns:** Tier configuration including prices, max seats, and duration

---

#### `get-customer-licenses (customer principal)`
Get all license IDs owned by a customer.

**Returns:** List of license IDs (max 100)

---

#### `get-seat-assignment (license-id uint) (seat-index uint)`
Get details of a specific seat assignment.

**Returns:** Seat assignment data including assigned user and status

---

#### `is-license-valid (license-id uint)`
Check if a license is currently valid.

**Returns:** `(ok true)` if license is active and not expired

---

#### `calculate-upgrade-cost (license-id uint) (new-tier-id uint) (additional-seats uint)`
Calculate the cost of upgrading a license.

**Returns:** Cost in micro-STX

---

#### `get-available-seats (license-id uint)`
Get the number of unassigned seats for a license.

**Returns:** Number of available seats

---

#### `get-license-counter ()`
Get the total number of licenses issued.

**Returns:** Current license counter value

---

#### `get-invoice-counter ()`
Get the total number of invoices generated.

**Returns:** Current invoice counter value

## Deployment Guide

### Local Deployment (Testnet)

1. Start Clarinet console:
```bash
cd LicenseChain_contract
clarinet console
```

2. Deploy the contract:
```clarity
(contract-call? .LicenseChain get-tier-info u1)
```

### Mainnet Deployment

1. Configure your deployment settings in `Clarinet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployment generate --mainnet
clarinet deployment apply --mainnet
```

3. Verify deployment on [Stacks Explorer](https://explorer.stacks.co/)

### Post-Deployment

1. Verify tier configurations:
```clarity
(contract-call? .LicenseChain get-tier-info u1)
(contract-call? .LicenseChain get-tier-info u2)
(contract-call? .LicenseChain get-tier-info u3)
```

2. Test a purchase transaction on testnet before going live

3. Update tier pricing if needed using `update-tier-pricing` function

## Security Notes

### Best Practices

1. **Owner Security**: The contract owner address receives all payments. Ensure the owner private key is securely stored using hardware wallets or multi-signature setups.

2. **Payment Validation**: All payment transfers are validated before license issuance. Failed payments result in transaction reversion.

3. **Authorization Checks**: Seat assignment and revocation can only be performed by license owners.

4. **Expiration Enforcement**: License expiration is checked at the block level, ensuring time-based restrictions.

5. **Upgrade Validation**: Upgrades are restricted to higher tiers only, preventing downgrade exploits.

### Known Limitations

1. **Customer License Limit**: Each customer can hold a maximum of 100 licenses due to list constraints.

2. **No Refunds**: The contract does not implement refund functionality. Implement this externally if needed.

3. **Price Updates**: Tier price updates only affect new purchases, not existing licenses.

4. **Block Time Assumption**: License duration assumes ~10 minute block times. Actual duration may vary.

5. **Seat Reassignment**: Once a seat is revoked, it cannot be reassigned to the same index until manually assigned again.

### Audit Recommendations

- Conduct a professional smart contract audit before mainnet deployment
- Test all functions thoroughly on testnet with various scenarios
- Implement monitoring for unusual transaction patterns
- Set up alerts for contract owner operations
- Consider implementing emergency pause functionality for critical issues

## License Data Structures

### License Record
```clarity
{
  customer: principal,           ;; License owner address
  tier: uint,                   ;; License tier ID
  seats-purchased: uint,        ;; Total seats purchased
  seats-used: uint,             ;; Currently assigned seats
  issued-at: uint,              ;; Block height when issued
  expires-at: uint,             ;; Block height when expires
  active: bool,                 ;; License active status
  invoice-id: uint              ;; Associated invoice ID
}
```

### Invoice Record
```clarity
{
  customer: principal,           ;; Customer address
  license-id: uint,             ;; Associated license ID
  amount: uint,                 ;; Payment amount in micro-STX
  paid-at: uint,                ;; Block height of payment
  is-upgrade: bool,             ;; Whether this is an upgrade
  previous-license-id: (optional uint) ;; Previous license if upgrade/renewal
}
```

### Seat Assignment Record
```clarity
{
  assigned-to: principal,        ;; User assigned to this seat
  assigned-at: uint,            ;; Block height when assigned
  active: bool                  ;; Seat assignment status
}
```

## Development

### Project Structure

```
LicenseChain/
├── LicenseChain_contract/
│   ├── contracts/
│   │   └── LicenseChain.clar     # Main contract file
│   ├── tests/                     # Unit tests
│   ├── package.json               # Node.js dependencies
│   └── tsconfig.json              # TypeScript configuration
└── README.md                      # This file
```

### Testing

The project uses Vitest with Clarinet SDK for testing:

```bash
# Run all tests
npm test

# Run tests with coverage
npm run test:report

# Watch mode for continuous testing
npm run test:watch
```

### Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## Support

For issues, questions, or contributions, please open an issue in the repository.

## Version History

- **1.0.0** - Initial release with core licensing functionality
  - Tiered licensing system
  - Seat management
  - Upgrade automation
  - Invoice tracking
  - Renewal capabilities

## Acknowledgments

Built with [Clarity](https://clarity-lang.org/) on the [Stacks](https://www.stacks.co/) blockchain.
