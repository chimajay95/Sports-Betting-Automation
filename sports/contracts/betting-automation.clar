;; Sports Betting Automation Smart Contract
;; A decentralized sports betting platform with automated settlement

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-bet-closed (err u104))
(define-constant err-bet-not-settled (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-invalid-outcome (err u107))
(define-constant err-already-settled (err u108))
(define-constant err-unauthorized (err u109))
(define-constant err-claim-failed (err u110))
(define-constant err-bet-active (err u111))
(define-constant err-invalid-input (err u112))
(define-constant err-invalid-time (err u113))
(define-constant err-invalid-principal (err u114))

;; Data Variables
(define-data-var event-nonce uint u0)
(define-data-var platform-fee-percent uint u2) ;; 2% fee
(define-data-var min-bet-amount uint u1000000) ;; 1 STX minimum

;; Data Maps
(define-map events
  uint
  {
    title: (string-ascii 100),
    team-a: (string-ascii 50),
    team-b: (string-ascii 50),
    start-time: uint,
    end-time: uint,
    total-pool: uint,
    pool-a: uint,
    pool-b: uint,
    is-active: bool,
    is-settled: bool,
    winner: (optional (string-ascii 1)),
    creator: principal
  }
)

(define-map user-bets
  {event-id: uint, user: principal}
  {
    amount: uint,
    outcome: (string-ascii 1),
    claimed: bool
  }
)

(define-map user-event-list
  principal
  (list 100 uint)
)

(define-map oracle-authorized
  principal
  bool
)

;; Authorization Functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-authorized-oracle)
  (default-to false (map-get? oracle-authorized tx-sender))
)

(define-private (is-valid-principal (address principal))
  (not (is-eq address contract-owner))
)

(define-private (is-valid-string (text (string-ascii 100)))
  (> (len text) u0)
)

(define-private (is-valid-team-name (name (string-ascii 50)))
  (and (> (len name) u0) (<= (len name) u50))
)

(define-private (is-valid-fee (fee uint))
  (and (>= fee u0) (<= fee u10))
)

(define-private (is-valid-min-bet (amount uint))
  (and (>= amount u100000) (<= amount u100000000))
)

;; Read-only Functions
(define-read-only (get-event (event-id uint))
  (map-get? events event-id)
)

(define-read-only (get-user-bet (event-id uint) (user principal))
  (map-get? user-bets {event-id: event-id, user: user})
)

(define-read-only (get-platform-fee)
  (var-get platform-fee-percent)
)

(define-read-only (get-min-bet)
  (var-get min-bet-amount)
)

(define-read-only (calculate-potential-payout (event-id uint) (bet-amount uint) (outcome (string-ascii 1)))
  (match (map-get? events event-id)
    event
    (let
      (
        (total-pool (get total-pool event))
        (outcome-pool (if (is-eq outcome "A") (get pool-a event) (get pool-b event)))
      )
      (if (> outcome-pool u0)
        (ok (/ (* bet-amount total-pool) outcome-pool))
        (ok u0)
      )
    )
    err-not-found
  )
)

(define-read-only (get-user-events (user principal))
  (default-to (list) (map-get? user-event-list user))
)

(define-read-only (is-oracle (address principal))
  (default-to false (map-get? oracle-authorized address))
)

;; Admin Functions
(define-public (authorize-oracle (oracle principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (is-valid-principal oracle) err-invalid-principal)
    (asserts! (not (is-eq oracle tx-sender)) err-invalid-principal)
    (ok (map-set oracle-authorized oracle true))
  )
)

(define-public (revoke-oracle (oracle principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (is-valid-principal oracle) err-invalid-principal)
    (ok (map-delete oracle-authorized oracle))
  )
)

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (is-valid-fee new-fee) err-invalid-amount)
    (ok (var-set platform-fee-percent new-fee))
  )
)

(define-public (set-min-bet (new-min uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (is-valid-min-bet new-min) err-invalid-amount)
    (ok (var-set min-bet-amount new-min))
  )
)

;; Core Functions
(define-public (create-event 
  (title (string-ascii 100))
  (team-a (string-ascii 50))
  (team-b (string-ascii 50))
  (start-time uint)
  (end-time uint)
)
  (let
    (
      (event-id (+ (var-get event-nonce) u1))
    )
    (asserts! (is-valid-string title) err-invalid-input)
    (asserts! (is-valid-team-name team-a) err-invalid-input)
    (asserts! (is-valid-team-name team-b) err-invalid-input)
    (asserts! (not (is-eq team-a team-b)) err-invalid-input)
    (asserts! (> end-time start-time) err-invalid-time)
    (asserts! (> start-time block-height) err-invalid-time)
    
    (map-set events event-id {
      title: title,
      team-a: team-a,
      team-b: team-b,
      start-time: start-time,
      end-time: end-time,
      total-pool: u0,
      pool-a: u0,
      pool-b: u0,
      is-active: true,
      is-settled: false,
      winner: none,
      creator: tx-sender
    })
    (var-set event-nonce event-id)
    (ok event-id)
  )
)

(define-public (place-bet (event-id uint) (amount uint) (outcome (string-ascii 1)))
  (let
    (
      (event (unwrap! (map-get? events event-id) err-not-found))
      (existing-bet (map-get? user-bets {event-id: event-id, user: tx-sender}))
      (user-events (default-to (list) (map-get? user-event-list tx-sender)))
    )
    (asserts! (get is-active event) err-bet-closed)
    (asserts! (not (get is-settled event)) err-already-settled)
    (asserts! (>= amount (var-get min-bet-amount)) err-invalid-amount)
    (asserts! (or (is-eq outcome "A") (is-eq outcome "B")) err-invalid-outcome)
    (asserts! (is-none existing-bet) err-already-exists)
    (asserts! (>= block-height (get start-time event)) err-invalid-time)
    (asserts! (< block-height (get end-time event)) err-bet-closed)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set user-bets {event-id: event-id, user: tx-sender} {
      amount: amount,
      outcome: outcome,
      claimed: false
    })
    
    (map-set events event-id (merge event {
      total-pool: (+ (get total-pool event) amount),
      pool-a: (if (is-eq outcome "A") (+ (get pool-a event) amount) (get pool-a event)),
      pool-b: (if (is-eq outcome "B") (+ (get pool-b event) amount) (get pool-b event))
    }))
    
    (map-set user-event-list tx-sender 
      (unwrap-panic (as-max-len? (append user-events event-id) u100)))
    
    (ok true)
  )
)

(define-public (settle-event (event-id uint) (winner-outcome (string-ascii 1)))
  (let
    (
      (event (unwrap! (map-get? events event-id) err-not-found))
    )
    (asserts! (or (is-contract-owner) (is-authorized-oracle)) err-unauthorized)
    (asserts! (get is-active event) err-bet-closed)
    (asserts! (not (get is-settled event)) err-already-settled)
    (asserts! (or (is-eq winner-outcome "A") (is-eq winner-outcome "B")) err-invalid-outcome)
    (asserts! (>= block-height (get end-time event)) err-invalid-time)
    
    (map-set events event-id (merge event {
      is-settled: true,
      is-active: false,
      winner: (some winner-outcome)
    }))
    
    (ok true)
  )
)

(define-public (claim-winnings (event-id uint))
  (let
    (
      (event (unwrap! (map-get? events event-id) err-not-found))
      (user-bet (unwrap! (map-get? user-bets {event-id: event-id, user: tx-sender}) err-not-found))
      (winner (unwrap! (get winner event) err-bet-not-settled))
      (bet-amount (get amount user-bet))
      (bet-outcome (get outcome user-bet))
      (total-pool (get total-pool event))
      (winning-pool (if (is-eq winner "A") (get pool-a event) (get pool-b event)))
      (fee-amount (/ (* total-pool (var-get platform-fee-percent)) u100))
      (distributable-pool (- total-pool fee-amount))
      (payout (/ (* bet-amount distributable-pool) winning-pool))
    )
    (asserts! (get is-settled event) err-bet-not-settled)
    (asserts! (not (get claimed user-bet)) err-claim-failed)
    (asserts! (is-eq bet-outcome winner) err-claim-failed)
    (asserts! (> winning-pool u0) err-claim-failed)
    
    (map-set user-bets {event-id: event-id, user: tx-sender}
      (merge user-bet {claimed: true}))
    
    (try! (as-contract (stx-transfer? payout tx-sender tx-sender)))
    (ok payout)
  )
)

(define-public (close-event (event-id uint))
  (let
    (
      (event (unwrap! (map-get? events event-id) err-not-found))
    )
    (asserts! (or (is-contract-owner) (is-eq tx-sender (get creator event))) err-unauthorized)
    (asserts! (not (get is-settled event)) err-already-settled)
    
    (map-set events event-id (merge event {is-active: false}))
    (ok true)
  )
)

(define-public (withdraw-fees)
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (let ((balance (stx-get-balance (as-contract tx-sender))))
      (asserts! (> balance u0) err-insufficient-balance)
      (try! (as-contract (stx-transfer? balance tx-sender contract-owner)))
      (ok balance)
    )
  )
)

(define-public (emergency-refund (event-id uint))
  (let
    (
      (event (unwrap! (map-get? events event-id) err-not-found))
      (user-bet (unwrap! (map-get? user-bets {event-id: event-id, user: tx-sender}) err-not-found))
      (bet-amount (get amount user-bet))
    )
    (asserts! (not (get is-active event)) err-bet-active)
    (asserts! (not (get is-settled event)) err-already-settled)
    (asserts! (not (get claimed user-bet)) err-claim-failed)
    (asserts! (> bet-amount u0) err-invalid-amount)
    
    (map-set user-bets {event-id: event-id, user: tx-sender}
      (merge user-bet {claimed: true}))
    
    (try! (as-contract (stx-transfer? bet-amount tx-sender tx-sender)))
    (ok bet-amount)
  )
)