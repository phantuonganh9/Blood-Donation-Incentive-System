# 🩸 Blood Donation Incentive System

A Clarity smart contract that incentivizes blood donation through NFT certificates and reputation tokens, creating a transparent and rewarding ecosystem for donors and verifiers.

## 🌟 Features

- **🏆 NFT Certificates**: Unique donation certificates minted for each verified donation
- **💎 Reputation Tokens**: Fungible tokens earned based on donation volume and bonuses
- **📊 Donor Profiles**: Comprehensive tracking of donation history and streaks
- **🔒 Verified System**: Authorized verifiers ensure donation authenticity
- **🎯 Bonus Multipliers**: Extra rewards for rare blood types, high volume, and donation streaks
- **⏰ Cooldown Protection**: Prevents donation spam with configurable cooldown periods
- **💰 Reward Redemption**: Use reputation tokens for real-world benefits

## 🚀 Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
clarinet new blood-donation-system
cd blood-donation-system
```

Copy the contract code into `contracts/Blood-Donation-Incentive-System.clar`

### Testing

```bash
clarinet console
```

## 📖 Usage Guide

### 1. Initialize Contract
```clarity
(contract-call? .Blood-Donation-Incentive-System initialize-contract)
```

### 2. Register as Donor
```clarity
(contract-call? .Blood-Donation-Incentive-System register-donor "O+")
```

### 3. Add Authorized Verifier (Owner only)
```clarity
(contract-call? .Blood-Donation-Incentive-System add-verifier 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### 4. Verify Donation
```clarity
(contract-call? .Blood-Donation-Incentive-System verify-donation 
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
    "O+" 
    "City Hospital" 
    u500)
```

### 5. Check Donor Profile
```clarity
(contract-call? .Blood-Donation-Incentive-System get-donor-profile 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## 🎮 Key Functions

### Public Functions
- `register-donor(blood-type)` - Register as a new donor
- `verify-donation(donor, blood-type, location, volume)` - Verify a donation (verifiers only)
- `transfer-reputation(amount, recipient)` - Transfer reputation tokens
- `redeem-rewards(amount)` - Burn tokens for rewards
- `add-verifier(verifier)` - Add authorized verifier (owner only)

### Read-Only Functions
- `get-donor-profile(donor)` - Get donor information
- `get-donation-record(certificate-id)` - Get donation details
- `get-reputation-balance(account)` - Check token balance
- `can-donate(donor)` - Check if donor can donate now

## 🏅 Bonus System

### Streak Bonus
- **5+ donations**: 2x multiplier

### Rare Blood Types
- **AB-** and **O-**: 2x multiplier

### High Volume
- **450ml+**: 2x multiplier

*Bonuses stack multiplicatively!*

## 🔧 Configuration

- **Donation Cooldown**: 144 blocks (~24 hours)
- **Minimum Redemption**: 100 reputation tokens
- **Base Reputation**: Volume × Bonus Multiplier

## 📊 Contract Stats

Track system-wide metrics:
- Total donations processed
- Active donors and verifiers
- Token supply and distribution

## 🛡️ Security Features

- Owner-only administrative functions
- Authorized verifier system
- Donation cooldown protection
- Input validation and error handling

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Test thoroughly with Clarinet
4. Submit a pull request

## 📄 License

This project is open source and available under the MIT License.

---

*Built with ❤️ for the blood donation community*
```

**Git Commit Message:**
```
feat: implement blood donation incentive system with NFTs and reputation tokens
```

**GitHub Pull Request Title:**
```
🩸 Add Blood Donation Incentive System Smart Contract
```

**GitHub Pull Request Description:**
```
## Summary
Added a comprehensive blood donation incentive system smart contract that rewards verified donors with NFT certificates and reputation tokens.

## Features Added
- ✅ NFT certificate minting for verified donations
- ✅ Reputation token rewards with bonus multipliers
- ✅ Donor profile management with streak tracking
- ✅ Authorized verifier system for donation validation
- ✅ Configurable cooldown periods and reward redemption
- ✅ Comprehensive read-only functions for data access

## Technical Details
- 200+ lines of Clarity code
- Fungible and non-fungible token implementation
- Multi-layered bonus system (streak, blood type, volume)
- Owner and verifier authorization controls
- Complete error handling and input validation

## Testing
- All functions tested with Clarinet console
- Edge cases covered for authorization and cooldowns
- Bonus calculation logic verified

Ready for deployment and community testing! 🚀
