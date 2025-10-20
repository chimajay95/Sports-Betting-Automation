# Sports Betting Automation Smart Contract

A fully decentralized sports betting platform built on Stacks blockchain using Clarity smart contract language. This contract enables trustless, automated sports betting with oracle-based event settlement.

## Features

### Core Functionality
- **Event Creation**: Create betting events with team names, start/end times
- **Decentralized Betting**: Place bets on team outcomes (A or B) with STX tokens
- **Automated Settlement**: Oracle-based result verification and automatic payout calculation
- **Proportional Payouts**: Winners receive payouts proportional to their bet size and pool distribution
- **Platform Fees**: Configurable fee system (default 2%) for platform sustainability

### Security Features
- Owner-only administrative functions
- Oracle authorization system for trusted result providers
- Emergency refund mechanism for unsettled events
- Input validation on all public functions
- Protection against duplicate bets and manipulation

## Contract Architecture

### Data Structures

**Events Map**
- Stores event details (title, teams, timings)
- Tracks betting pools for each outcome
- Maintains settlement status and winner information

**User Bets Map**
- Records individual user bets per event
- Tracks bet amounts, outcomes, and claim status

**Oracle Authorization**
- Maintains list of authorized result providers

### Key Constants
- `platform-fee-percent`: Default 2% (0-10% range)
- `min-bet-amount`: Default 1 STX (0.1-100 STX range)
- Multiple error codes for precise error handling

## Functions

### Admin Functions

#### `authorize-oracle (oracle principal)`
Authorizes a principal to settle event results.
- **Access**: Contract owner only
- **Validates**: Principal address, prevents self-authorization

#### `revoke-oracle (oracle principal)`
Revokes oracle authorization.
- **Access**: Contract owner only

#### `set-platform-fee (new-fee uint)`
Updates platform fee percentage.
- **Access**: Contract owner only
- **Range**: 0-10%

#### `set-min-bet (new-min uint)`
Updates minimum bet requirement.
- **Access**: Contract owner only
- **Range**: 0.1-100 STX

#### `withdraw-fees`
Withdraws accumulated platform fees.
- **Access**: Contract owner only

### Event Management

#### `create-event (title, team-a, team-b, start-time, end-time)`
Creates a new betting event.
- **Validates**: 
  - Non-empty strings
  - Different team names
  - Valid time ranges (start > current block, end > start)
- **Returns**: Event ID

#### `close-event (event-id uint)`
Closes an event, preventing new bets.
- **Access**: Event creator or contract owner
- **Note**: Does not settle the event

#### `settle-event (event-id uint) (winner-outcome string)`
Settles an event with the winning outcome.
- **Access**: Contract owner or authorized oracle
- **Validates**: Event ended, not already settled
- **Winner**: "A" or "B"

### Betting Functions

#### `place-bet (event-id uint) (amount uint) (outcome string)`
Places a bet on an event.
- **Validates**:
  - Event is active and within betting window
  - Amount meets minimum requirement
  - User hasn't already bet on this event
  - Outcome is "A" or "B"
- **Action**: Transfers STX to contract, updates pools

#### `claim-winnings (event-id uint)`
Claims winnings for a settled event.
- **Validates**: 
  - Event is settled
  - User bet on winning outcome
  - Winnings not already claimed
- **Returns**: Payout amount

#### `emergency-refund (event-id uint)`
Refunds bet for closed but unsettled events.
- **Validates**: Event closed, not settled, not claimed
- **Use case**: Event cancellation or technical issues

### Read-Only Functions

#### `get-event (event-id uint)`
Returns complete event details.

#### `get-user-bet (event-id uint) (user principal)`
Returns user's bet information for specific event.

#### `calculate-potential-payout (event-id uint) (bet-amount uint) (outcome string)`
Calculates potential winnings before placing bet.

#### `get-user-events (user principal)`
Returns list of event IDs user has bet on.

#### `is-oracle (address principal)`
Checks if address is authorized oracle.

#### `get-platform-fee` / `get-min-bet`
Returns current platform settings.

## Usage Example

```clarity
;; 1. Deploy contract
;; 2. Authorize oracle
(contract-call? .sports-betting authorize-oracle 'ST1ORACLE...)

;; 3. Create event
(contract-call? .sports-betting create-event 
  "Lakers vs Warriors" 
  "Lakers" 
  "Warriors" 
  u1000 
  u2000)

;; 4. Place bet
(contract-call? .sports-betting place-bet u1 u5000000 "A")

;; 5. Calculate potential payout
(contract-call? .sports-betting calculate-potential-payout u1 u5000000 "A")

;; 6. Settle event (oracle or owner)
(contract-call? .sports-betting settle-event u1 "A")

;; 7. Claim winnings
(contract-call? .sports-betting claim-winnings u1)
```

## Payout Calculation

```
Winning Pool = All bets on winning outcome
Total Pool = All bets (winning + losing)
Platform Fee = Total Pool × Fee Percentage
Distributable Pool = Total Pool - Platform Fee

User Payout = (User Bet × Distributable Pool) / Winning Pool
```

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | err-owner-only | Function restricted to owner |
| u101 | err-not-found | Event or bet not found |
| u102 | err-already-exists | Duplicate bet attempt |
| u103 | err-insufficient-balance | Insufficient balance |
| u104 | err-bet-closed | Betting closed for event |
| u105 | err-bet-not-settled | Event not yet settled |
| u106 | err-invalid-amount | Invalid bet amount |
| u107 | err-invalid-outcome | Invalid outcome selection |
| u108 | err-already-settled | Event already settled |
| u109 | err-unauthorized | Unauthorized access |
| u110 | err-claim-failed | Claim validation failed |
| u111 | err-bet-active | Event still active |
| u112 | err-invalid-input | Invalid input data |
| u113 | err-invalid-time | Invalid time parameters |
| u114 | err-invalid-principal | Invalid principal address |

## Security Considerations

1. **Oracle Trust**: Results depend on authorized oracles - choose trustworthy providers
2. **Time-based Logic**: Uses block heights for timing - factor in block production variability
3. **No Storage APIs**: All data stored on-chain, no off-chain dependencies
4. **Immutable Bets**: Bets cannot be modified or cancelled once placed
5. **Emergency Refunds**: Available only for closed, unsettled events

## Testing Checklist

- [ ] Deploy contract and verify ownership
- [ ] Authorize oracle accounts
- [ ] Create test events with various parameters
- [ ] Place bets with minimum and maximum amounts
- [ ] Test duplicate bet prevention
- [ ] Settle events and verify winner selection
- [ ] Claim winnings and verify payout calculations
- [ ] Test emergency refund mechanism
- [ ] Verify platform fee withdrawal
- [ ] Test all error conditions

