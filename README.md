# ConsultPay

ConsultPay is a secure escrow system smart contract built on the Stacks blockchain for consulting service payment protection. It provides a trustless environment where clients can safely pay for consulting services while ensuring consultants are fairly compensated for their work.

## Features

- **Secure Escrow System**: Holds client payments in escrow until work is completed and approved
- **Multi-Stage Workflow**: Supports the complete consulting lifecycle from project creation to completion
- **Dispute Resolution**: Built-in arbitration system for handling conflicts
- **Deadline Management**: Time-bound agreements with automatic cancellation options
- **Deliverable Tracking**: Cryptographic hash-based proof of work delivery
- **Transparent Status Tracking**: Real-time visibility into escrow status for all parties
- **Automatic Fund Release**: Seamless payment release upon work approval
- **Refund Protection**: Client refund mechanisms for cancelled or disputed projects

## Technical Specifications

- **Blockchain**: Stacks (STX)
- **Language**: Clarity
- **Version**: 1.0.0
- **Clarity Version**: 2
- **Epoch**: 2.5

### Contract Architecture

The ConsultPay contract consists of:
- **Data Maps**: Store escrow details and deliverable hashes
- **Status Management**: Six distinct escrow states for workflow control
- **Access Control**: Role-based permissions for clients, consultants, and contract owner
- **Fund Management**: Secure STX transfers with escrow protection

## Installation

### Prerequisites

- Node.js (v16 or higher)
- Clarinet CLI
- Stacks Wallet

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ConsultPay
```

2. Install dependencies:
```bash
cd ConsultPay_contract
npm install
```

3. Install Clarinet (if not already installed):
```bash
curl -L https://github.com/hirosystems/clarinet/releases/latest/download/clarinet-linux-x64.tar.gz | tar xz
sudo mv clarinet /usr/local/bin
```

4. Verify installation:
```bash
clarinet --version
```

## Usage Examples

### Creating an Escrow

```clarity
;; Client creates escrow for consulting work
(contract-call? .ConsultPay create-escrow
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; consultant address
  u1000000                                        ;; amount in microSTX (1 STX)
  "Website development project"                   ;; description
  u52560)                                         ;; deadline (block height)
```

### Funding an Escrow

```clarity
;; Client funds the escrow
(contract-call? .ConsultPay fund-escrow u1)
```

### Submitting Work

```clarity
;; Consultant submits deliverable
(contract-call? .ConsultPay submit-deliverable
  u1                                              ;; escrow ID
  0x1234567890abcdef1234567890abcdef12345678)     ;; deliverable hash
```

### Approving Work

```clarity
;; Client approves work and releases payment
(contract-call? .ConsultPay approve-and-release u1)
```

## Contract Functions

### Public Functions

#### `create-escrow`
Creates a new consulting escrow agreement.
- **Parameters**: `consultant` (principal), `amount` (uint), `description` (string-ascii 256), `deadline` (uint)
- **Returns**: Escrow ID (uint)
- **Caller**: Client

#### `fund-escrow`
Deposits payment into the escrow contract.
- **Parameters**: `escrow-id` (uint)
- **Returns**: Success boolean
- **Caller**: Client only

#### `submit-deliverable`
Consultant submits proof of work completion.
- **Parameters**: `escrow-id` (uint), `deliverable-hash` (buff 32)
- **Returns**: Success boolean
- **Caller**: Consultant only

#### `approve-and-release`
Client approves work and releases payment to consultant.
- **Parameters**: `escrow-id` (uint)
- **Returns**: Success boolean
- **Caller**: Client only

#### `dispute-escrow`
Either party can initiate a dispute for arbitration.
- **Parameters**: `escrow-id` (uint)
- **Returns**: Success boolean
- **Caller**: Client or Consultant

#### `resolve-dispute`
Contract owner arbitrates disputes and releases funds.
- **Parameters**: `escrow-id` (uint), `release-to-consultant` (bool)
- **Returns**: Success boolean
- **Caller**: Contract owner only

#### `cancel-escrow`
Cancels escrow (only if unfunded or past deadline).
- **Parameters**: `escrow-id` (uint)
- **Returns**: Success boolean
- **Caller**: Client only

### Read-Only Functions

#### `get-escrow`
Retrieves complete escrow details.
- **Parameters**: `escrow-id` (uint)
- **Returns**: Escrow data or none

#### `get-deliverable`
Gets the deliverable hash for an escrow.
- **Parameters**: `escrow-id` (uint)
- **Returns**: Deliverable hash or none

#### `get-next-escrow-id`
Returns the next available escrow ID.
- **Returns**: Next escrow ID (uint)

#### `escrow-exists`
Checks if an escrow exists.
- **Parameters**: `escrow-id` (uint)
- **Returns**: Boolean

#### `get-status-name`
Converts status code to human-readable string.
- **Parameters**: `status` (uint)
- **Returns**: Status name (string)

## Escrow Status Flow

1. **CREATED** (0): Escrow created but not funded
2. **FUNDED** (1): Client has deposited payment
3. **WORK_DELIVERED** (2): Consultant has submitted deliverable
4. **COMPLETED** (3): Work approved and payment released
5. **DISPUTED** (4): Dispute initiated, awaiting arbitration
6. **CANCELLED** (5): Escrow cancelled, funds refunded

## Deployment Guide

### Local Development

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy contract:
```clarity
::deploy_contracts
```

3. Run tests:
```bash
npm test
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Testing

Run the test suite:
```bash
cd ConsultPay_contract
npm test
```

Run tests with coverage:
```bash
npm run test:report
```

Watch mode for development:
```bash
npm run test:watch
```

## Security Notes

### Best Practices

- **Deadline Validation**: Always set reasonable deadlines for consulting projects
- **Deliverable Hashing**: Use secure hash functions (SHA-256) for deliverable verification
- **Fund Verification**: Verify escrow funding before starting work
- **Dispute Resolution**: Only initiate disputes when necessary, as they require manual arbitration

### Security Considerations

- The contract owner has arbitration powers in disputes
- Funds are locked in escrow until work completion or dispute resolution
- Deadlines are enforced automatically by block height
- All transactions are recorded immutably on the Stacks blockchain

### Error Codes

- `u400`: Insufficient funds
- `u401`: Not authorized
- `u403`: Incorrect role (not client/consultant)
- `u404`: Escrow not found
- `u409`: Escrow already exists
- `u422`: Invalid status for operation
- `u424`: Work not delivered

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

This project is licensed under the ISC License.

## Support

For issues and questions:
- Create an issue in the repository
- Check existing documentation
- Review test files for usage examples