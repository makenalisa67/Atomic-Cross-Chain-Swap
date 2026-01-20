# 🔄 Atomic Cross-Chain Swap

> 🛡️ **Trustless token exchange across blockchains using Hashed Time-Lock Contracts (HTLCs)**

## 🚀 Overview

This smart contract implements an Atomic Cross-Chain Swap mechanism that allows users to exchange tokens across different blockchains without requiring a trusted intermediary. The contract uses Hashed Time-Lock Contracts (HTLCs) to ensure that either both parties receive their tokens or both get refunded - no partial execution possible! ⚡

## ✨ Key Features

- 🔐 **Hash-locked swaps** - Secret-based claim mechanism
- ⏰ **Time-locked refunds** - Automatic refund after expiration
- 💰 **Multi-token support** - Works with STX and SIP-010 tokens
- 🛡️ **Trustless execution** - No intermediary required
- 📊 **Transparent tracking** - All swap states are queryable
- 🔄 **Atomic operations** - All-or-nothing execution

## 🏗️ Contract Architecture

### Core Functions

#### 🔄 `initiate-swap`
Creates a new atomic swap with hash and time locks.

**Parameters:**
- `participant` - The other party in the swap
- `amount` - Token amount to swap
- `hash-lock` - SHA-256 hash of the secret
- `time-lock-duration` - Blocks until expiration
- `token-contract` - Optional SIP-010 token contract

#### 🎯 `claim-swap`
Claims the swap by revealing the secret preimage.

**Parameters:**
- `swap-id` - The swap identifier
- `secret` - The preimage that hashes to the hash-lock

#### 💸 `refund-swap`
Refunds the initiator after time-lock expiration.

**Parameters:**
- `swap-id` - The swap identifier

### Read-Only Functions

- 📖 `get-swap` - Get complete swap details
- 📊 `get-swap-status` - Get swap status with current block info
- 🔢 `get-swap-count` - Total number of swaps created
- ✅ `is-swap-claimable` - Check if swap can be claimed
- 🔄 `is-swap-refundable` - Check if swap can be refunded
- 🔍 `get-secret-by-hash` - Retrieve revealed secrets

## 🎮 Usage Examples

### 1. 🚀 Initiating a Swap

```clarity
;; Initiate a 1000 STX swap with 144 block timeout (≈24 hours)
(contract-call? .atomic-cross-chain-swap initiate-swap 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; participant
  u1000000  ;; 1 STX in microSTX
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef  ;; hash-lock
  u144  ;; 144 blocks timeout
  none)  ;; STX swap (no token contract)
```

### 2. 🎯 Claiming a Swap

```clarity
;; Claim swap by revealing the secret
(contract-call? .atomic-cross-chain-swap claim-swap 
  u1  ;; swap-id
  0x73656372657431323334353637383930)  ;; secret preimage
```

### 3. 💸 Refunding an Expired Swap

```clarity
;; Refund after time-lock expires
(contract-call? .atomic-cross-chain-swap refund-swap u1)
```

### 4. 📊 Checking Swap Status

```clarity
;; Get comprehensive swap information
(contract-call? .atomic-cross-chain-swap get-swap-status u1)
```

## 🔐 Security Features

- **🛡️ Hash Verification**: Uses SHA-256 for secure secret verification
- **⏰ Time-Lock Protection**: Prevents indefinite fund locking
- **🚫 Double-Spending Prevention**: Claims and refunds are mutually exclusive
- **👥 Access Control**: Only authorized parties can claim/refund
- **🆘 Emergency Functions**: Contract owner emergency refund capability

## 📋 Error Codes

| Code | Description |
|------|-------------|
| `u100` | 👤 Owner only operation |
| `u101` | 🔍 Swap not found |
| `u102` | ✅ Swap already claimed |
| `u103` | 💸 Swap already refunded |
| `u104` | ⏰ Swap not expired yet |
| `u105` | 🕐 Swap has expired |
| `u106` | 🔑 Invalid secret provided |
| `u107` | 💰 Insufficient balance |
| `u108` | 🚫 Invalid amount |
| `u109` | ❌ Transfer failed |
| `u110` | 👥 Same participant error |

## 🛠️ Development Setup

### Prerequisites
- 📦 Clarinet CLI installed
- 🦀 Rust toolchain
- 📝 VS Code with Clarity extension (recommended)

### Installation

```bash
# Clone the repository
git clone <your-repo-url>
cd atomic-cross-chain-swap

# Install dependencies
npm install

# Run tests
clarinet test

# Deploy locally
clarinet console
```

## 🧪 Testing

Run the comprehensive test suite:

```bash
# Run all tests
npm test

# Run specific test file
npx vitest tests/atomic-swap.test.ts
```

## 🚀 Deployment

### Testnet Deployment

```bash
clarinet publish --testnet
```

### Mainnet Deployment

```bash
clarinet publish --mainnet
```

## 🤝 Cross-Chain Workflow

1. 🎲 **Generate Secret**: Create random 32-byte secret
2. 🔐 **Hash Secret**: Calculate SHA-256 hash
3. 🚀 **Initiate Swap A**: Deploy on blockchain A with hash-lock
4. 🔄 **Initiate Swap B**: Deploy on blockchain B with same hash-lock
5. 🎯 **Claim Swap B**: Participant reveals secret to claim
6. 📤 **Reveal Secret**: Secret becomes public on blockchain B
7. 🎯 **Claim Swap A**: Initiator uses revealed secret to claim
8. ✅ **Complete**: Both parties have their tokens!

## 📚 Resources

- 📖 [Clarity Documentation](https://docs.stacks.co/clarity)
- 🏗️ [Clarinet Documentation](https://github.com/hirosystems/clarinet)
- 🔗 [Atomic Swaps Explained](https://bitcoinwiki.org/wiki/atomic-swap)
- 🛡️ [HTLC Contracts](https://en.bitcoin.it/wiki/Hash_Time_Locked_Contracts)

## 📄 License

MIT License - see LICENSE file for details.

---

**⚠️ Disclaimer**: This is experimental software. Use at your own risk. Always test thoroughly on testnet before mainnet deployment.

Made with ❤️ for the decentralized future 🌟
