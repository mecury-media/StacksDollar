# StacksDollar

**Synthetic Assets Protocol for Foreign Exchange Hedging**

StacksDollar is a sophisticated smart contract built on the Stacks blockchain that creates synthetic exposure to traditional assets and provides hedging instruments for foreign exchange volatility. The protocol enables users to mint synthetic tokens backed by STX collateral, providing decentralized access to traditional asset exposure.

## 🚀 Features

- **Synthetic Asset Minting**: Create synthetic exposure to USD, EUR, GBP, JPY, and other traditional assets
- **Collateralized Positions**: Over-collateralized system ensuring protocol stability (150% minimum ratio)
- **Oracle Price Feeds**: Reliable price data integration for accurate asset valuation
- **Liquidation Protection**: Automatic liquidation mechanism to maintain system health
- **SIP-010 Compliance**: Full fungible token standard implementation
- **Multi-Asset Support**: Configurable support for various traditional assets
- **Fee Management**: Configurable minting and liquidation fees
- **Emergency Controls**: Pause/unpause functionality for emergency situations

## 🏗️ Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 2.0
- **Token Standard**: SIP-010 (Fungible Token)
- **Token Symbol**: SUSD
- **Token Decimals**: 6
- **Minimum Collateral Ratio**: 150% (15000 basis points)
- **Liquidation Threshold**: 120% (12000 basis points)
- **Default Minting Fee**: 1% (100 basis points)
- **Default Liquidation Fee**: 5% (500 basis points)

## 📦 Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0+
- [Node.js](https://nodejs.org/) v16+
- [Git](https://git-scm.com/)

### Setup

1. **Clone the repository**
   ```bash
   git clone &lt;repository-url&gt;
   cd StacksDollar
   ```

2. **Navigate to contract directory**
   ```bash
   cd StacksDollar_contract
   ```

3. **Install dependencies**
   ```bash
   npm install
   ```

4. **Check contract syntax**
   ```bash
   clarinet check
   ```

5. **Run tests**
   ```bash
   npm test
   ```

## 💡 Usage Examples

### Basic Operations

#### 1. Mint Synthetic Assets

```clarity
;; Mint 1000 synthetic USD tokens with 2000 STX collateral
(contract-call? .StacksDollar mint-synthetic "USD" u2000000000 u1000000000)
```

#### 2. Burn Synthetic Assets

```clarity
;; Burn 500 synthetic USD tokens to retrieve collateral
(contract-call? .StacksDollar burn-synthetic "USD" u500000000)
```

#### 3. Check Position

```clarity
;; Get user position for USD asset
(contract-call? .StacksDollar get-user-position 'SP1ABC123... "USD")
```

#### 4. Check Collateral Ratio

```clarity
;; Check if position is healthy
(contract-call? .StacksDollar get-collateral-ratio 'SP1ABC123... "USD")
```

### Oracle Management (Owner Only)

#### Add Oracle

```clarity
(contract-call? .StacksDollar add-oracle 'SP1ORACLE123...)
```

#### Update Asset Price

```clarity
(contract-call? .StacksDollar update-price "USD" u100000000) ;; $1.00 with 8 decimals
```

### Asset Configuration (Owner Only)

```clarity
(contract-call? .StacksDollar configure-asset 
  "GOLD" 
  true 
  u5000000000 
  u750) ;; Enable GOLD with 50 STX min collateral and 7.5% liquidation bonus
```

## 📖 Contract Functions Documentation

### Core Protocol Functions

#### `mint-synthetic`
**Parameters**: `(asset: string-ascii 10, collateral-amount: uint, synthetic-amount: uint)`
**Description**: Mints synthetic tokens against STX collateral
**Requirements**: 
- Minimum 150% collateralization ratio
- Valid asset configuration
- Sufficient STX balance

#### `burn-synthetic`
**Parameters**: `(asset: string-ascii 10, synthetic-amount: uint)`
**Description**: Burns synthetic tokens to retrieve proportional collateral
**Requirements**: 
- Sufficient synthetic token balance
- Existing position

#### `liquidate-position`
**Parameters**: `(user: principal, asset: string-ascii 10)`
**Description**: Liquidates undercollateralized positions (&lt;120% ratio)
**Requirements**: 
- Position below liquidation threshold
- Sufficient synthetic tokens to cover debt

### Oracle Functions

#### `update-price`
**Parameters**: `(asset: string-ascii 10, price: uint)`
**Description**: Updates asset price (authorized oracles only)

#### `add-oracle` / `remove-oracle`
**Parameters**: `(oracle: principal)`
**Description**: Manages authorized oracle list (owner only)

### Read-Only Functions

#### `get-user-position`
**Returns**: Position details including collateral and synthetic amounts

#### `get-collateral-ratio`
**Returns**: Current collateralization ratio for a position

#### `is-liquidatable`
**Returns**: Boolean indicating if position can be liquidated

#### `get-asset-price`
**Returns**: Current price data for an asset

#### `get-contract-info`
**Returns**: General contract parameters and state

### SIP-010 Token Functions

- `transfer`: Transfer tokens between accounts
- `get-balance`: Get token balance
- `get-total-supply`: Get total token supply
- `get-name`: Get token name
- `get-symbol`: Get token symbol
- `get-decimals`: Get token decimals

## 🚀 Deployment Guide

### 1. Testnet Deployment

```bash
# Deploy to testnet
clarinet deployments generate --testnet

# Apply deployment
clarinet deployments apply --testnet
```

### 2. Mainnet Deployment

```bash
# Generate mainnet deployment plan
clarinet deployments generate --mainnet

# Review deployment plan carefully
cat deployments/default.mainnet-plan.yaml

# Apply to mainnet (requires funded deployer account)
clarinet deployments apply --mainnet
```

### 3. Post-Deployment Setup

After deployment, the contract owner should:

1. **Configure supported assets**
   ```clarity
   (contract-call? .StacksDollar configure-asset "USD" true u1000000 u500)
   ```

2. **Add authorized oracles**
   ```clarity
   (contract-call? .StacksDollar add-oracle 'SP1ORACLE...)
   ```

3. **Set initial prices**
   ```clarity
   (contract-call? .StacksDollar update-price "USD" u100000000)
   ```

4. **Configure fees if needed**
   ```clarity
   (contract-call? .StacksDollar set-minting-fee u150) ;; 1.5%
   ```

## 🔒 Security Considerations

### Risk Factors

1. **Oracle Risk**: Price feed reliability is critical for system stability
2. **Liquidation Risk**: Positions below 120% ratio face liquidation
3. **Smart Contract Risk**: Code has not been audited
4. **Market Risk**: Volatile collateral (STX) affects position safety

### Security Features

- **Over-collateralization**: 150% minimum ratio provides safety buffer
- **Liquidation mechanism**: Automatic position closure prevents bad debt
- **Emergency pause**: Contract can be paused in emergencies
- **Access controls**: Critical functions restricted to owner/oracles
- **Input validation**: Comprehensive parameter checking

### Best Practices

1. **Monitor Positions**: Regularly check collateral ratios
2. **Maintain Buffer**: Keep ratios well above liquidation threshold
3. **Price Monitoring**: Stay informed about asset price movements
4. **Gradual Adoption**: Start with small positions to understand mechanics

### Known Limitations

- Single collateral type (STX only)
- Limited to predefined asset types
- Oracle dependency for price feeds
- No automatic position management

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🆘 Support

For questions, issues, or contributions:

- **Issues**: Open an issue on GitHub
- **Discussions**: Use GitHub Discussions for questions
- **Security**: Report security issues privately to the maintainers

## 🔗 Links

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity/)
- [Clarinet Documentation](https://docs.hiro.so/clarinet/)
- [SIP-010 Standard](https://github.com/stacksgov/sips/blob/main/sips/sip-010/sip-010-fungible-token-standard.md)

---

**⚠️ Disclaimer**: This is experimental software. Use at your own risk. Always conduct thorough testing before mainnet deployment.