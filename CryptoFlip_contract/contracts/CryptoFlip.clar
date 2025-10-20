;; title: CryptoFlip
;; version: 1.0.0
;; summary: A binary coin flip gambling protocol with instant settlement and sub-second finality
;; description: CryptoFlip allows users to bet on coin flips (heads or tails) with provably fair randomness using block hashes

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-balance (err u101))
(define-constant err-invalid-bet-amount (err u102))
(define-constant err-invalid-choice (err u103))
(define-constant err-game-not-found (err u104))
(define-constant err-game-already-settled (err u105))
(define-constant err-transfer-failed (err u106))
(define-constant err-contract-paused (err u107))

(define-constant min-bet u100000) ;; 0.1 STX in microSTX
(define-constant max-bet u100000000) ;; 100 STX in microSTX
(define-constant heads u0)
(define-constant tails u1)

;; data vars
(define-data-var game-nonce uint u0)
(define-data-var contract-paused bool false)
(define-data-var house-edge uint u200) ;; 2% house edge (200 basis points)

;; data maps
(define-map games
  uint
  {
    player: principal,
    bet-amount: uint,
    player-choice: uint,
    result: (optional uint),
    settled: bool,
    block-height: uint,
    payout: uint
  }
)

(define-map player-stats
  principal
  {
    total-bets: uint,
    total-wagered: uint,
    total-won: uint,
    total-lost: uint,
    net-profit: int
  }
)

;; read only functions

(define-read-only (get-game (game-id uint))
  (map-get? games game-id)
)

(define-read-only (get-player-stats (player principal))
  (default-to
    {
      total-bets: u0,
      total-wagered: u0,
      total-won: u0,
      total-lost: u0,
      net-profit: 0
    }
    (map-get? player-stats player)
  )
)

(define-read-only (get-current-nonce)
  (var-get game-nonce)
)

(define-read-only (get-min-bet)
  min-bet
)

(define-read-only (get-max-bet)
  max-bet
)

(define-read-only (get-house-edge)
  (var-get house-edge)
)

(define-read-only (is-paused)
  (var-get contract-paused)
)

(define-read-only (calculate-payout (bet-amount uint))
  (let
    (
      (edge (var-get house-edge))
      (multiplier (- u10000 edge)) ;; 10000 basis points = 100%, subtract house edge
    )
    ;; Payout is bet-amount * 2 * (1 - house-edge)
    (/ (* bet-amount u2 multiplier) u10000)
  )
)

;; private functions

(define-private (generate-random (game-id uint))
  ;; Use block hash and game-id to generate pseudo-random result
  ;; In production, consider using VRF or Chainlink for better randomness
  (let
    (
      (block-hash (unwrap-panic (get-block-info? id-header-hash (- block-height u1))))
      (hash-result (sha256 (concat (concat block-hash (unwrap-panic (to-consensus-buff? game-id))) (unwrap-panic (to-consensus-buff? tx-sender)))))
      (random-byte (buff-to-uint-be (unwrap-panic (as-max-len? (unwrap-panic (slice? hash-result u0 u1)) u1))))
    )
    (mod random-byte u2) ;; Returns 0 or 1
  )
)

(define-private (update-player-stats-win (player principal) (bet-amount uint) (payout uint))
  (let
    (
      (current-stats (get-player-stats player))
      (profit (- (to-int payout) (to-int bet-amount)))
    )
    (map-set player-stats player
      {
        total-bets: (+ (get total-bets current-stats) u1),
        total-wagered: (+ (get total-wagered current-stats) bet-amount),
        total-won: (+ (get total-won current-stats) u1),
        total-lost: (get total-lost current-stats),
        net-profit: (+ (get net-profit current-stats) profit)
      }
    )
  )
)

(define-private (update-player-stats-loss (player principal) (bet-amount uint))
  (let
    (
      (current-stats (get-player-stats player))
      (loss (to-int bet-amount))
    )
    (map-set player-stats player
      {
        total-bets: (+ (get total-bets current-stats) u1),
        total-wagered: (+ (get total-wagered current-stats) bet-amount),
        total-won: (get total-won current-stats),
        total-lost: (+ (get total-lost current-stats) u1),
        net-profit: (- (get net-profit current-stats) loss)
      }
    )
  )
)

;; public functions

(define-public (flip (bet-amount uint) (choice uint))
  (let
    (
      (game-id (var-get game-nonce))
      (result (generate-random game-id))
      (payout (calculate-payout bet-amount))
    )
    ;; Validate inputs
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (and (>= bet-amount min-bet) (<= bet-amount max-bet)) err-invalid-bet-amount)
    (asserts! (or (is-eq choice heads) (is-eq choice tails)) err-invalid-choice)

    ;; Transfer bet amount from player to contract
    (try! (stx-transfer? bet-amount tx-sender (as-contract tx-sender)))

    ;; Store game data
    (map-set games game-id
      {
        player: tx-sender,
        bet-amount: bet-amount,
        player-choice: choice,
        result: (some result),
        settled: true,
        block-height: block-height,
        payout: (if (is-eq choice result) payout u0)
      }
    )

    ;; Increment nonce
    (var-set game-nonce (+ game-id u1))

    ;; Process win or loss
    (if (is-eq choice result)
      (begin
        ;; Player won - transfer payout
        (try! (as-contract (stx-transfer? payout tx-sender (get player (unwrap-panic (map-get? games game-id))))))
        (update-player-stats-win tx-sender bet-amount payout)
        (ok {game-id: game-id, won: true, result: result, payout: payout})
      )
      (begin
        ;; Player lost
        (update-player-stats-loss tx-sender bet-amount)
        (ok {game-id: game-id, won: false, result: result, payout: u0})
      )
    )
  )
)

;; Admin functions

(define-public (set-house-edge (new-edge uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-edge u1000) err-invalid-bet-amount) ;; Max 10% house edge
    (var-set house-edge new-edge)
    (ok true)
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

(define-public (withdraw-house-funds (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (ok true)
  )
)

(define-public (fund-contract (amount uint))
  (begin
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (ok true)
  )
)
