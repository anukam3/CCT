# CrossChain Token (CCT)

A cross-chain compatible fungible token implementation built on Stacks blockchain using Clarity smart contracts. CCT enables seamless token transfers between different blockchain networks through a secure bridge mechanism.

## Features

### Core Token Features
- **SIP-010 Compliant**: Fully implements the Stacks Improvement Proposal 010 fungible token standard
- **Total Supply**: 100,000,000 CCT tokens with 8 decimal places
- **Standard Operations**: Transfer, balance checking, and allowance management

### Cross-Chain Bridge Features
- **Multi-Chain Support**: Pre-configured support for Ethereum, Polygon, and BSC
- **Secure Bridge Operations**: Burn-and-mint mechanism for cross-chain transfers
- **Bridge Authorization**: Only authorized bridge operators can facilitate cross-chain transfers
- **Daily Limits**: Configurable daily bridge limits to prevent excessive outflows
- **Fee Structure**: Customizable bridge fees per destination chain
- **Minimum Amounts**: Configurable minimum bridge amounts to prevent spam

### Security Features
- **Owner-Only Functions**: Critical functions restricted to contract owner
- **Bridge Pause Mechanism**: Emergency pause functionality for bridge operations
- **Transaction Replay Protection**: Prevents duplicate cross-chain transactions
- **Volume Monitoring**: Daily bridge volume tracking per chain

## Contract Architecture

### Core Components

1. **Token Implementation** (`cct-token`)
   - Fungible token following SIP-010 standard
   - Standard transfer and balance operations

2. **Bridge System**
   - `bridge-out`: Lock tokens on Stacks and initiate cross-chain transfer
   - `bridge-in`: Mint tokens on Stacks from cross-chain transfer

3. **Authorization System**
   - Authorized bridge operators for secure cross-chain operations
   - Owner-only administrative functions

4. **Safety Mechanisms**
   - Daily bridge limits
   - Minimum bridge amounts
   - Bridge pause functionality

## Deployment

### Prerequisites
- Stacks CLI
- Clarinet (for testing and deployment)
- Node.js and npm (for tooling)

### Local Development Setup

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd crosschain-token
   ```

2. **Install Clarinet**
   ```bash
   npm install -g @hirosystems/clarinet-cli
   ```

3. **Initialize Clarinet project**
   ```bash
   clarinet new crosschain-token
   cd crosschain-token
   ```

4. **Add the contract**
   Place the contract code in `contracts/crosschain-token.clar`

5. **Configure Clarinet.toml**
   ```toml
   [project]
   name = "crosschain-token"
   
   [contracts.crosschain-token]
   path = "contracts/crosschain-token.clar"
   depends_on = []
   ```

### Testing

1. **Run unit tests**
   ```bash
   clarinet test
   ```

2. **Check contract syntax**
   ```bash
   clarinet check
   ```

3. **Generate deployment plans**
   ```bash
   clarinet deployment generate --testnet
   ```

### Deployment to Testnet

1. **Deploy to Stacks testnet**
   ```bash
   clarinet deployment apply -p deployments/default.testnet-plan.yaml
   ```

2. **Verify deployment**
   Check the contract on [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

## Usage Examples

### Basic Token Operations

```clarity
;; Transfer tokens
(contract-call? .crosschain-token transfer u1000000000 tx-sender 'SP1234567890ABCDEF none)

;; Check balance
(contract-call? .crosschain-token get-balance 'SP1234567890ABCDEF)

;; Get total supply
(contract-call? .crosschain-token get-total-supply)
```

### Cross-Chain Bridge Operations

```clarity
;; Bridge tokens to Ethereum (chain ID 1)
(contract-call? .crosschain-token bridge-out 
  u500000000  ;; 5 CCT tokens
  u1          ;; Ethereum chain ID
  0x742d35cc6639c0532fbb9aced7369fb24c25e19e) ;; Ethereum address

;; Check if bridge is authorized (admin only)
(contract-call? .crosschain-token is-bridge-authorized 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## API Reference

### Public Functions

#### Token Operations
- `transfer(amount, sender, recipient, memo)` - Transfer tokens between addresses
- `get-balance(who)` - Get token balance for an address
- `get-total-supply()` - Get total token supply

#### Bridge Operations  
- `bridge-out(amount, recipient-chain, recipient-address)` - Bridge tokens to another chain
- `bridge-in(amount, sender-chain, sender-address, recipient, txid)` - Mint tokens from bridge (authorized only)

#### Admin Operations
- `add-authorized-bridge(bridge-address)` - Authorize a bridge operator
- `remove-authorized-bridge(bridge-address)` - Remove bridge authorization
- `pause-bridge()` - Pause all bridge operations
- `unpause-bridge()` - Resume bridge operations
- `set-daily-bridge-limit(new-limit)` - Update daily bridge limit
- `add-supported-chain(chain-id, name, bridge-fee, min-amount)` - Add new supported chain

### Read-Only Functions
- `is-bridge-authorized(bridge-address)` - Check if address is authorized bridge
- `is-bridge-paused()` - Check if bridge is paused
- `get-daily-bridge-limit()` - Get current daily bridge limit
- `get-bridge-transaction(txid, chain-id)` - Get bridge transaction details
- `get-supported-chain(chain-id)` - Get supported chain information

## Bridge Integration

### For Bridge Operators

1. **Get Authorization**: Contact the contract owner to be added as an authorized bridge
2. **Monitor Events**: Listen for `bridge-out` events on Stacks
3. **Process Transfers**: Execute corresponding operations on destination chains
4. **Complete Bridge-In**: Call `bridge-in` function to mint tokens on Stacks

### Security Considerations

- All bridge operations are logged for transparency
- Daily limits prevent excessive token outflows
- Emergency pause mechanism for security incidents
- Transaction replay protection prevents double-spending

## Configuration

### Supported Chains (Default)
- **Ethereum** (Chain ID: 1) - Bridge fee: 0.1 CCT, Min: 1 CCT
- **Polygon** (Chain ID: 2) - Bridge fee: 0.05 CCT, Min: 0.5 CCT  
- **BSC** (Chain ID: 3) - Bridge fee: 0.03 CCT, Min: 0.5 CCT

### Default Settings
- Daily bridge limit: 100,000 CCT
- Initial supply: 100,000,000 CCT
- Decimals: 8

## Contributing

1. Fork the repository
2. Create a feature branch
3. Add comprehensive tests
4. Submit a pull request

## Security

This contract includes several security features:
- Owner-only administrative functions
- Authorized bridge system
- Daily bridge limits
- Transaction replay protection
- Emergency pause mechanism
