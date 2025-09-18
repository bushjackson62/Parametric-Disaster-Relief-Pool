# 🌍 Parametric Disaster Relief Pool

A blockchain-based disaster relief system that automatically releases funds based on parametric disaster indices from trusted oracles (satellite data, rainfall sensors, seismometers).

## 🚀 Features

- **🤝 Automatic Fund Distribution**: Funds are released automatically when disaster indices exceed thresholds
- **🛡️ Oracle-Based Triggers**: Multiple trusted oracles submit disaster data for consensus
- **⚡ Parametric Claims**: No manual damage assessment required - claims are triggered by data
- **🏦 Community Pool**: Anyone can contribute to the disaster relief fund
- **🎯 Beneficiary Registration**: Users can register for disaster relief in their region

## 📋 Contract Functions

### 🔧 Admin Functions

- `add-oracle(oracle)` - Add a trusted data oracle
- `remove-oracle(oracle)` - Remove an oracle
- `set-disaster-threshold(threshold)` - Set trigger threshold (0-100)
- `set-claim-window(blocks)` - Set claim window duration

### 💰 Pool Management

- `fund-pool()` - Contribute STX to the disaster relief pool
- `get-pool-balance()` - View current pool balance

### 🏠 Beneficiary Functions

- `register-beneficiary(region)` - Register as a beneficiary in your region
- `claim-relief(disaster-id)` - Claim relief funds after disaster declaration

### 📊 Oracle Functions

- `submit-disaster-index(disaster-id, index-value)` - Submit disaster data (oracles only)

### 📖 Read-Only Functions

- `get-disaster-info(disaster-id)` - Get disaster details
- `get-beneficiary-info(beneficiary)` - Get beneficiary registration info
- `has-claimed(disaster-id, beneficiary)` - Check if beneficiary has claimed
- `is-oracle(address)` - Check if address is authorized oracle

## 🛠️ Usage Instructions

### 1. Deploy Contract
```bash
clarinet deploy --network testnet
```

### 2. Setup Oracles
```clarity
(contract-call? .parametric-disaster-relief-pool add-oracle 'SP1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE)
```

### 3. Fund the Pool
```clarity
(contract-call? .parametric-disaster-relief-pool fund-pool)
```

### 4. Register as Beneficiary
```clarity
(contract-call? .parametric-disaster-relief-pool register-beneficiary "California")
```

### 5. Oracle Data Submission
```clarity
(contract-call? .parametric-disaster-relief-pool submit-disaster-index u1 u85)
```

### 6. Claim Relief Funds
```clarity
(contract-call? .parametric-disaster-relief-pool claim-relief u1)
```

## 🔄 Disaster Declaration Process

1. **📡 Oracle Submission**: Minimum 3 oracles submit disaster indices (0-100)
2. **🎯 Threshold Check**: Average index must exceed disaster threshold (default: 75)
3. **✅ Automatic Declaration**: Disaster is declared and payout amounts calculated
4. **⏰ Claim Window**: Beneficiaries have limited time to claim (default: 144 blocks)

## 💡 Example Disaster Indices

- **🌊 Flood**: Rainfall measurements, satellite flood detection
- **🌋 Earthquake**: Seismometer readings, magnitude data
- **🌀 Hurricane**: Wind speed, pressure measurements
- **🔥 Wildfire**: Satellite burn area, air quality indices

## ⚙️ Configuration

- **Disaster Threshold**: 75/100 (adjustable)
- **Claim Window**: 144 blocks (~24 hours, adjustable)
- **Minimum Oracles**: 3 required for disaster declaration
- **Payout Calculation**: Total pool ÷ registered beneficiaries

## 🧪 Testing

```bash
clarinet test
```

## 📄 Smart Contract Details

- **Language**: Clarity
- **Network**: Stacks Blockchain
- **Contract Size**: ~150 lines
- **Gas Efficient**: Optimized for low transaction costs

## 🔒 Security Features

- **Oracle Authentication**: Only authorized oracles can submit data
- **One-Time Claims**: Beneficiaries can only claim once per disaster
- **Time-Limited Claims**: Claims must be made within the specified window
- **Fund Protection**: Pool balance is protected from unauthorized withdrawals

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## 📝 License

MIT License - See LICENSE file for details

---

Built with ❤️ for disaster relief and community resilience
