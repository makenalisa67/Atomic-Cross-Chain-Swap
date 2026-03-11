(define-constant contract-owner tx-sender)

(define-constant err-owner-only (err u100))
(define-constant err-swap-not-found (err u101))
(define-constant err-swap-already-claimed (err u102))
(define-constant err-swap-already-refunded (err u103))
(define-constant err-swap-not-expired (err u104))
(define-constant err-swap-expired (err u105))
(define-constant err-invalid-secret (err u106))
(define-constant err-insufficient-balance (err u107))
(define-constant err-invalid-amount (err u108))
(define-constant err-transfer-failed (err u109))
(define-constant err-same-participant (err u110))
(define-constant err-dispute-not-found (err u111))
(define-constant err-dispute-already-resolved (err u112))
(define-constant err-invalid-dispute-reason (err u113))
(define-constant err-unauthorized-dispute-initiator (err u114))
(define-constant err-contract-paused (err u115))
(define-constant err-not-participant (err u116))
(define-constant err-hash-lock-already-used (err u117))

(define-data-var swap-counter uint u0)
(define-data-var dispute-counter uint u0)
(define-data-var paused bool false)

(define-map swaps 
  { swap-id: uint }
  {
    initiator: principal,
    participant: principal,
    amount: uint,
    hash-lock: (buff 32),
    time-lock: uint,
    claimed: bool,
    refunded: bool,
    secret: (optional (buff 32))
  })

(define-map swap-secrets
  { hash: (buff 32) }
  { secret: (buff 32) })

(define-map swap-ids-by-hash-lock
  { hash-lock: (buff 32) }
  { swap-id: uint })

(define-map disputes
  { dispute-id: uint }
  {
    swap-id: uint,
    initiator: principal,
    reason: (string-ascii 256),
    created-at: uint,
    resolved: bool,
    resolution: (optional (string-ascii 256))
  })



(define-private (get-next-swap-id)
  (begin
    (var-set swap-counter (+ (var-get swap-counter) u1))
    (var-get swap-counter)))

(define-private (get-next-dispute-id)
  (begin
    (var-set dispute-counter (+ (var-get dispute-counter) u1))
    (var-get dispute-counter)))

(define-private (validate-hash-secret (hash (buff 32)) (secret (buff 32)))
  (is-eq hash (sha256 secret)))

(define-private (transfer-stx (amount uint) (from principal) (to principal))
  (if (>= (stx-get-balance from) amount)
    (stx-transfer? amount from to)
    err-insufficient-balance))

(define-read-only (get-swap (swap-id uint))
  (map-get? swaps { swap-id: swap-id }))

(define-read-only (get-swap-id-by-hash-lock (hash-lock (buff 32)))
  (map-get? swap-ids-by-hash-lock { hash-lock: hash-lock }))

(define-read-only (get-swap-by-hash-lock (hash-lock (buff 32)))
  (match (map-get? swap-ids-by-hash-lock { hash-lock: hash-lock })
    id-data (map-get? swaps { swap-id: (get swap-id id-data) })
    none))

(define-read-only (get-swap-status (swap-id uint))
  (match (map-get? swaps { swap-id: swap-id })
    swap-data (some {
      swap-id: swap-id,
      initiator: (get initiator swap-data),
      participant: (get participant swap-data),
      amount: (get amount swap-data),
      hash-lock: (get hash-lock swap-data),
      time-lock: (get time-lock swap-data),
      claimed: (get claimed swap-data),
      refunded: (get refunded swap-data),
      current-block: burn-block-height,
      expired: (>= burn-block-height (get time-lock swap-data))
    })
    none))

(define-read-only (get-swap-count)
  (var-get swap-counter))

(define-read-only (is-swap-claimable (swap-id uint))
  (match (map-get? swaps { swap-id: swap-id })
    swap-data (and
      (not (get claimed swap-data))
      (not (get refunded swap-data))
      (< burn-block-height (get time-lock swap-data)))
    false))

(define-read-only (is-swap-refundable (swap-id uint))
  (match (map-get? swaps { swap-id: swap-id })
    swap-data (and
      (not (get claimed swap-data))
      (not (get refunded swap-data))
      (>= burn-block-height (get time-lock swap-data))
      (is-eq tx-sender (get initiator swap-data)))
    false))

(define-public (initiate-swap 
  (participant principal)
  (amount uint) 
  (hash-lock (buff 32))
  (time-lock-duration uint))
  (let ((swap-id (get-next-swap-id))
        (time-lock (+ burn-block-height time-lock-duration)))
    (asserts! (not (var-get paused)) err-contract-paused)
    (asserts! (not (is-eq tx-sender participant)) err-same-participant)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (> time-lock-duration u0) err-invalid-amount)
    (asserts! (is-eq (map-get? swap-ids-by-hash-lock { hash-lock: hash-lock }) none) err-hash-lock-already-used)
    
    (try! (transfer-stx amount tx-sender (as-contract tx-sender)))
    (map-set swap-ids-by-hash-lock
      { hash-lock: hash-lock }
      { swap-id: swap-id })
    (map-set swaps 
      { swap-id: swap-id }
      {
        initiator: tx-sender,
        participant: participant,
        amount: amount,
        hash-lock: hash-lock,
        time-lock: time-lock,
        claimed: false,
        refunded: false,
        secret: none
      })
    
    (print {
      event: "swap-initiated",
      swap-id: swap-id,
      initiator: tx-sender,
      participant: participant,
      amount: amount,
      hash-lock: hash-lock,
      time-lock: time-lock
    })
      (ok swap-id)))

(define-public (claim-swap (swap-id uint) (secret (buff 32)))
  (match (map-get? swaps { swap-id: swap-id })
    swap-data (begin
      (asserts! (is-eq tx-sender (get participant swap-data)) err-owner-only)
      (asserts! (not (get claimed swap-data)) err-swap-already-claimed)
      (asserts! (not (get refunded swap-data)) err-swap-already-refunded)
      (asserts! (< burn-block-height (get time-lock swap-data)) err-swap-expired)
      (asserts! (validate-hash-secret (get hash-lock swap-data) secret) err-invalid-secret)
      
      (map-set swap-secrets 
        { hash: (get hash-lock swap-data) }
        { secret: secret })
      
      (map-set swaps 
        { swap-id: swap-id }
        (merge swap-data { 
          claimed: true,
          secret: (some secret)
        }))
      
      (try! (as-contract (transfer-stx (get amount swap-data) tx-sender (get participant swap-data))))
      
      (print {
        event: "swap-claimed",
        swap-id: swap-id,
        participant: tx-sender,
        secret: secret
      })
      (ok true))
    err-swap-not-found))

(define-public (claim-swap-by-hash-lock (hash-lock (buff 32)) (secret (buff 32)))
  (match (map-get? swap-ids-by-hash-lock { hash-lock: hash-lock })
    id-data (claim-swap (get swap-id id-data) secret)
    err-swap-not-found))

(define-public (refund-swap (swap-id uint))
  (match (map-get? swaps { swap-id: swap-id })
    swap-data (begin
      (asserts! (is-eq tx-sender (get initiator swap-data)) err-owner-only)
      (asserts! (not (get claimed swap-data)) err-swap-already-claimed)
      (asserts! (not (get refunded swap-data)) err-swap-already-refunded)
      (asserts! (>= burn-block-height (get time-lock swap-data)) err-swap-not-expired)
      
      (map-set swaps 
        { swap-id: swap-id }
        (merge swap-data { refunded: true }))
      
      (try! (as-contract (transfer-stx (get amount swap-data) tx-sender (get initiator swap-data))))
      
      (print {
        event: "swap-refunded",
        swap-id: swap-id,
        initiator: tx-sender
      })
      (ok true))
    err-swap-not-found))

(define-public (refund-swap-by-hash-lock (hash-lock (buff 32)))
  (match (map-get? swap-ids-by-hash-lock { hash-lock: hash-lock })
    id-data (refund-swap (get swap-id id-data))
    err-swap-not-found))

(define-public (cancel-swap (swap-id uint))
  (match (map-get? swaps { swap-id: swap-id })
    swap-data (begin
      (asserts! (is-eq tx-sender (get participant swap-data)) err-not-participant)
      (asserts! (not (get claimed swap-data)) err-swap-already-claimed)
      (asserts! (not (get refunded swap-data)) err-swap-already-refunded)
      
      (map-set swaps 
        { swap-id: swap-id }
        (merge swap-data { refunded: true }))
      
      (try! (as-contract (transfer-stx (get amount swap-data) tx-sender (get initiator swap-data))))
      
      (print {
        event: "swap-cancelled",
        swap-id: swap-id,
        participant: tx-sender,
        initiator: (get initiator swap-data)
      })
      (ok true))
    err-swap-not-found))

(define-read-only (get-secret-by-hash (hash (buff 32)))
  (map-get? swap-secrets { hash: hash }))

(define-public (emergency-refund (swap-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? swaps { swap-id: swap-id })
      swap-data (begin
        (asserts! (not (get claimed swap-data)) err-swap-already-claimed)
        (asserts! (not (get refunded swap-data)) err-swap-already-refunded)
        
        (map-set swaps 
          { swap-id: swap-id }
          (merge swap-data { refunded: true }))
        
        (try! (as-contract (transfer-stx (get amount swap-data) tx-sender (get initiator swap-data))))
        
        (print {
          event: "emergency-refund",
          swap-id: swap-id,
          owner: tx-sender
        })
        (ok true))
      err-swap-not-found)))

(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender)))

(define-read-only (get-active-swaps-for-user (user principal))
  (let ((current-count (var-get swap-counter)))
    (list current-count)))

(define-read-only (get-swap-hash-preimage (swap-id uint))
  (match (map-get? swaps { swap-id: swap-id })
    swap-data (get secret swap-data)
    none))

(define-read-only (validate-swap-secret (swap-id uint) (secret (buff 32)))
  (match (map-get? swaps { swap-id: swap-id })
    swap-data (validate-hash-secret (get hash-lock swap-data) secret)
    false))

(define-read-only (get-swap-time-remaining (swap-id uint))
  (match (map-get? swaps { swap-id: swap-id })
    swap-data (if (>= burn-block-height (get time-lock swap-data))
                u0
                (- (get time-lock swap-data) burn-block-height))
    u0))

(define-public (initiate-dispute (swap-id uint) (reason (string-ascii 256)))
  (match (map-get? swaps { swap-id: swap-id })
    swap-data (begin
      (asserts! (or (is-eq tx-sender (get initiator swap-data)) (is-eq tx-sender (get participant swap-data))) err-unauthorized-dispute-initiator)
      (asserts! (> (len reason) u0) err-invalid-dispute-reason)
      (let ((dispute-id (get-next-dispute-id)))
        (map-set disputes
          { dispute-id: dispute-id }
          {
            swap-id: swap-id,
            initiator: tx-sender,
            reason: reason,
            created-at: burn-block-height,
            resolved: false,
            resolution: none
          })
        (print {
          event: "dispute-initiated",
          dispute-id: dispute-id,
          swap-id: swap-id,
          initiator: tx-sender,
          reason: reason
        })
        (ok dispute-id)))
    err-swap-not-found))

(define-public (resolve-dispute (dispute-id uint) (resolution (string-ascii 256)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? disputes { dispute-id: dispute-id })
      dispute-data (begin
        (asserts! (not (get resolved dispute-data)) err-dispute-already-resolved)
        (asserts! (> (len resolution) u0) err-invalid-dispute-reason)
        (map-set disputes
          { dispute-id: dispute-id }
          (merge dispute-data {
            resolved: true,
            resolution: (some resolution)
          }))
        (print {
          event: "dispute-resolved",
          dispute-id: dispute-id,
          resolution: resolution
        })
        (ok true))
      err-dispute-not-found)))

(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id }))

(define-read-only (get-dispute-count)
  (var-get dispute-counter))

(define-read-only (get-all-swap-events)
  (var-get swap-counter))

(define-read-only (is-paused)
  (var-get paused))

(define-public (set-paused (value bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set paused value)
    (ok true)))


