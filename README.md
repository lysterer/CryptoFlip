# CryptoFlip

A binary coin flip gambling protocol with instant settlement and sub-second finality built on the Stacks blockchain.

## Overview

CryptoFlip is a provably fair gambling smart contract that allows users to bet on coin flips (heads or tails) with instant settlement. The protocol uses blockchain-based randomness generation and provides transparent, verifiable outcomes for every bet.

## Features

- **Instant Settlement**: All bets are settled in a single transaction with sub-second finality
- **Provably Fair**: Randomness is generated using block hashes, making the outcome verifiable and tamper-proof
- **Configurable House Edge**: Contract owner can adjust the house edge (capped at 10%)
- **Player Statistics**: Comprehensive tracking of player betting history and performance
- **Betting Limits**: Configurable minimum and maximum bet amounts to ensure fair play
- **Contract Pause Mechanism**: Emergency pause functionality for contract maintenance
- **Fund Management**: Contract owner can fund and withdraw from the house balance
- **Transparent Payouts**: All payout calculations are on-chain and publicly verifiable

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Contract Version**: 1.0.0
- **Minimum Bet**: 0.1 STX (100,000 microSTX)
- **Maximum Bet**: 100 STX (100,000,000 microSTX)
- **Default House Edge**: 2% (200 basis points)
- **Payout Multiplier**: 2x (minus house edge)

### Randomness Generation

The contract uses a pseudo-random number generator based on:
- Previous block hash
- Game ID (nonce)
- Transaction sender address

The combination is hashed using SHA-256, and the first byte is used to determine the flip result (0 = heads, 1 = tails).

**Note**: For production deployments, consider integrating a Verifiable Random Function (VRF) or Chainlink VRF for enhanced randomness security.

## Installation

### Prerequisites

- Node.js (v16 or higher)
- Clarinet CLI
- Stacks wallet

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd CryptoFlip
```

2. Navigate to the contract directory:
```bash
cd CryptoFlip_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

5. Run tests with coverage:
```bash
npm run test:report
```

## Usage Examples

### Playing a Game

To place a bet on a coin flip:

```clarity
;; Bet 1 STX on heads (0)
(contract-call? .CryptoFlip flip u1000000 u0)

;; Bet 5 STX on tails (1)
(contract-call? .CryptoFlip flip u5000000 u1)
```

The function returns:
```clarity
{
  game-id: uint,    ;; Unique game identifier
  won: bool,        ;; Whether the player won
  result: uint,     ;; The flip result (0 = heads, 1 = tails)
  payout: uint      ;; Payout amount in microSTX (0 if lost)
}
```

### Checking Game Results

```clarity
;; Get details of a specific game
(contract-call? .CryptoFlip get-game u0)
```

Returns:
```clarity
{
  player: principal,
  bet-amount: uint,
  player-choice: uint,
  result: (optional uint),
  settled: bool,
  block-height: uint,
  payout: uint
}
```

### Viewing Player Statistics

```clarity
;; Get statistics for a player
(contract-call? .CryptoFlip get-player-stats 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

Returns:
```clarity
{
  total-bets: uint,      ;; Total number of bets placed
  total-wagered: uint,   ;; Total amount wagered
  total-won: uint,       ;; Number of games won
  total-lost: uint,      ;; Number of games lost
  net-profit: int        ;; Net profit/loss (can be negative)
}
```

### Calculating Expected Payout

```clarity
;; Calculate payout for a 10 STX bet
(contract-call? .CryptoFlip calculate-payout u10000000)
;; Returns: u19600000 (19.6 STX with 2% house edge)
```

## Contract Functions Documentation

### Read-Only Functions

#### `get-game`
```clarity
(define-read-only (get-game (game-id uint)))
```
Retrieves game information for a specific game ID.

#### `get-player-stats`
```clarity
(define-read-only (get-player-stats (player principal)))
```
Returns betting statistics for a specific player.

#### `get-current-nonce`
```clarity
(define-read-only (get-current-nonce))
```
Returns the current game nonce (next game ID).

#### `get-min-bet`
```clarity
(define-read-only (get-min-bet))
```
Returns the minimum bet amount (0.1 STX).

#### `get-max-bet`
```clarity
(define-read-only (get-max-bet))
```
Returns the maximum bet amount (100 STX).

#### `get-house-edge`
```clarity
(define-read-only (get-house-edge))
```
Returns the current house edge in basis points.

#### `is-paused`
```clarity
(define-read-only (is-paused))
```
Returns whether the contract is currently paused.

#### `calculate-payout`
```clarity
(define-read-only (calculate-payout (bet-amount uint)))
```
Calculates the payout for a given bet amount based on the current house edge.

### Public Functions

#### `flip`
```clarity
(define-public (flip (bet-amount uint) (choice uint)))
```
Place a bet on the coin flip. Choice must be 0 (heads) or 1 (tails).

**Errors**:
- `err-contract-paused (u107)`: Contract is paused
- `err-invalid-bet-amount (u102)`: Bet amount outside allowed range
- `err-invalid-choice (u103)`: Choice is not 0 or 1
- `err-transfer-failed (u106)`: STX transfer failed

#### `fund-contract`
```clarity
(define-public (fund-contract (amount uint)))
```
Fund the contract house balance. Can be called by anyone.

### Admin Functions

#### `set-house-edge`
```clarity
(define-public (set-house-edge (new-edge uint)))
```
Update the house edge. Only callable by contract owner. Maximum 10% (1000 basis points).

**Errors**:
- `err-owner-only (u100)`: Caller is not the contract owner

#### `toggle-pause`
```clarity
(define-public (toggle-pause))
```
Pause or unpause the contract. Only callable by contract owner.

**Errors**:
- `err-owner-only (u100)`: Caller is not the contract owner

#### `withdraw-house-funds`
```clarity
(define-public (withdraw-house-funds (amount uint)))
```
Withdraw funds from the contract house balance. Only callable by contract owner.

**Errors**:
- `err-owner-only (u100)`: Caller is not the contract owner
- `err-transfer-failed (u106)`: Insufficient contract balance

## Deployment Guide

### Local Deployment (Clarinet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
::deploy_contract CryptoFlip ./contracts/CryptoFlip.clar
```

3. Fund the contract:
```clarity
(contract-call? .CryptoFlip fund-contract u100000000000)
```

### Testnet Deployment

1. Configure your deployment in `Clarinet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

3. Fund the contract through the Stacks Explorer or CLI

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Configure mainnet deployment settings

3. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

4. Fund the contract with sufficient STX to cover payouts

**Important**: Ensure the contract has sufficient funds (recommended: 10-100x the maximum bet amount) to cover potential winning payouts.

## Security Notes

### Important Considerations

1. **Randomness Source**: The current implementation uses block hashes for randomness generation. While this provides basic fairness, it is theoretically exploitable by miners. For production use, consider:
   - Implementing VRF (Verifiable Random Function)
   - Integrating Chainlink VRF
   - Using commit-reveal schemes

2. **House Bankroll**: Always maintain sufficient funds in the contract to cover maximum payouts. Monitor the contract balance regularly.

3. **House Edge Limits**: The house edge is capped at 10% to prevent excessive fees. Recommended range: 1-5%.

4. **Pause Mechanism**: The contract owner can pause the contract in case of emergencies or detected exploits.

5. **Front-Running**: Since randomness is generated in the same transaction, front-running is not a concern for this specific implementation.

6. **Re-entrancy**: The contract follows checks-effects-interactions pattern to prevent re-entrancy attacks.

### Error Codes

- `u100`: Owner-only function called by non-owner
- `u101`: Insufficient balance
- `u102`: Invalid bet amount (below minimum or above maximum)
- `u103`: Invalid choice (must be 0 or 1)
- `u104`: Game not found
- `u105`: Game already settled
- `u106`: Transfer failed
- `u107`: Contract paused

### Audit Recommendations

Before mainnet deployment:
- Conduct a professional smart contract audit
- Perform extensive testing with edge cases
- Review randomness generation security
- Implement monitoring and alerting systems
- Consider implementing betting limits per player
- Add time-based withdrawal restrictions for owner functions

## Testing

Run the test suite:
```bash
npm test
```

Run tests with coverage and cost analysis:
```bash
npm run test:report
```

Watch mode for development:
```bash
npm run test:watch
```

## License

ISC

## Contributing

Contributions are welcome! Please ensure all tests pass before submitting a pull request.

## Support

For questions, issues, or feature requests, please open an issue on the repository.

---

**Disclaimer**: This is gambling software. Users should understand the risks involved. The house edge ensures the house has a statistical advantage over time. Only bet what you can afford to lose.
