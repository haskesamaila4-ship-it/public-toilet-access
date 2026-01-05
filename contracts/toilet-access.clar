;; Public Toilet Access & Payment System
;; A decentralized solution for managing restroom access via micropayments

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-payment (err u103))
(define-constant err-facility-inactive (err u104))
(define-constant err-access-expired (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-invalid-price (err u107))
(define-constant err-invalid-duration (err u108))
(define-constant err-no-revenue (err u109))
(define-constant err-maintenance-mode (err u110))
(define-constant err-capacity-reached (err u111))
(define-constant err-transfer-failed (err u112))

;; Data Variables
(define-data-var facility-counter uint u0)
(define-data-var access-token-counter uint u0)
(define-data-var total-facilities uint u0)
(define-data-var total-transactions uint u0)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee
(define-data-var accumulated-platform-fees uint u0)

;; Data Maps
(define-map facilities
  { facility-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    price: uint,
    access-duration: uint,
    is-active: bool,
    total-revenue: uint,
    total-visits: uint,
    capacity: uint,
    current-occupancy: uint,
    maintenance-mode: bool,
    created-at: uint,
    last-maintenance: uint
  }
)

(define-map access-tokens
  { token-id: uint }
  {
    facility-id: uint,
    user: principal,
    purchased-at: uint,
    expires-at: uint,
    is-used: bool,
    payment-amount: uint
  }
)

(define-map user-access-history
  { user: principal, facility-id: uint }
  {
    total-visits: uint,
    last-visit: uint,
    total-spent: uint
  }
)

(define-map facility-revenue
  { facility-id: uint }
  {
    total-collected: uint,
    withdrawn: uint,
    pending: uint
  }
)

(define-map user-active-tokens
  { user: principal, facility-id: uint }
  { token-id: uint }
)

(define-map facility-daily-stats
  { facility-id: uint, day: uint }
  {
    visits: uint,
    revenue: uint
  }
)

;; Private Functions
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u100)
)

(define-private (calculate-owner-amount (amount uint))
  (- amount (calculate-platform-fee amount))
)

(define-private (get-current-day (current-block uint))
  (/ current-block u144) ;; Approximate daily blocks
)

(define-private (update-daily-stats (facility-id uint) (revenue uint) (current-block uint))
  (let
    (
      (current-day (get-current-day current-block))
      (existing-stats (default-to 
        { visits: u0, revenue: u0 }
        (map-get? facility-daily-stats { facility-id: facility-id, day: current-day })
      ))
    )
    (map-set facility-daily-stats
      { facility-id: facility-id, day: current-day }
      {
        visits: (+ (get visits existing-stats) u1),
        revenue: (+ (get revenue existing-stats) revenue)
      }
    )
  )
)

;; Public Functions - Facility Management
(define-public (register-facility (name (string-ascii 100)) (price uint) (access-duration uint) (capacity uint))
  (let
    (
      (new-facility-id (+ (var-get facility-counter) u1))
      (current-block burn-block-height)
    )
    (asserts! (> price u0) err-invalid-price)
    (asserts! (> access-duration u0) err-invalid-duration)
    (asserts! (> capacity u0) err-invalid-duration)
    
    (map-set facilities
      { facility-id: new-facility-id }
      {
        owner: tx-sender,
        name: name,
        price: price,
        access-duration: access-duration,
        is-active: true,
        total-revenue: u0,
        total-visits: u0,
        capacity: capacity,
        current-occupancy: u0,
        maintenance-mode: false,
        created-at: current-block,
        last-maintenance: current-block
      }
    )
    
    (map-set facility-revenue
      { facility-id: new-facility-id }
      { total-collected: u0, withdrawn: u0, pending: u0 }
    )
    
    (var-set facility-counter new-facility-id)
    (var-set total-facilities (+ (var-get total-facilities) u1))
    (ok new-facility-id)
  )
)

(define-public (update-facility-price (facility-id uint) (new-price uint))
  (let
    (
      (facility (unwrap! (map-get? facilities { facility-id: facility-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner facility)) err-unauthorized)
    (asserts! (> new-price u0) err-invalid-price)
    
    (map-set facilities
      { facility-id: facility-id }
      (merge facility { price: new-price })
    )
    (ok true)
  )
)

(define-public (toggle-facility-status (facility-id uint))
  (let
    (
      (facility (unwrap! (map-get? facilities { facility-id: facility-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner facility)) err-unauthorized)
    
    (map-set facilities
      { facility-id: facility-id }
      (merge facility { is-active: (not (get is-active facility)) })
    )
    (ok true)
  )
)

(define-public (toggle-maintenance-mode (facility-id uint))
  (let
    (
      (facility (unwrap! (map-get? facilities { facility-id: facility-id }) err-not-found))
      (current-block burn-block-height)
    )
    (asserts! (is-eq tx-sender (get owner facility)) err-unauthorized)
    
    (map-set facilities
      { facility-id: facility-id }
      (merge facility 
        { 
          maintenance-mode: (not (get maintenance-mode facility)),
          last-maintenance: current-block
        }
      )
    )
    (ok true)
  )
)

;; Public Functions - Payment & Access
(define-public (purchase-access (facility-id uint))
  (let
    (
      (facility (unwrap! (map-get? facilities { facility-id: facility-id }) err-not-found))
      (price (get price facility))
      (new-token-id (+ (var-get access-token-counter) u1))
      (current-block burn-block-height)
      (expires-at (+ current-block (get access-duration facility)))
      (platform-fee (calculate-platform-fee price))
      (owner-amount (calculate-owner-amount price))
      (revenue-info (unwrap! (map-get? facility-revenue { facility-id: facility-id }) err-not-found))
      (user-history (default-to 
        { total-visits: u0, last-visit: u0, total-spent: u0 }
        (map-get? user-access-history { user: tx-sender, facility-id: facility-id })
      ))
    )
    ;; Validate facility status
    (asserts! (get is-active facility) err-facility-inactive)
    (asserts! (not (get maintenance-mode facility)) err-maintenance-mode)
    (asserts! (< (get current-occupancy facility) (get capacity facility)) err-capacity-reached)
    
    ;; Process payment to contract
    (unwrap! (stx-transfer? price tx-sender (as-contract tx-sender)) err-transfer-failed)
    
    ;; Create access token
    (map-set access-tokens
      { token-id: new-token-id }
      {
        facility-id: facility-id,
        user: tx-sender,
        purchased-at: current-block,
        expires-at: expires-at,
        is-used: false,
        payment-amount: price
      }
    )
    
    ;; Store active token for user
    (map-set user-active-tokens
      { user: tx-sender, facility-id: facility-id }
      { token-id: new-token-id }
    )
    
    ;; Update facility revenue
    (map-set facility-revenue
      { facility-id: facility-id }
      {
        total-collected: (+ (get total-collected revenue-info) price),
        withdrawn: (get withdrawn revenue-info),
        pending: (+ (get pending revenue-info) owner-amount)
      }
    )
    
    ;; Update facility stats
    (map-set facilities
      { facility-id: facility-id }
      (merge facility 
        {
          total-revenue: (+ (get total-revenue facility) price),
          total-visits: (+ (get total-visits facility) u1),
          current-occupancy: (+ (get current-occupancy facility) u1)
        }
      )
    )
    
    ;; Update user history
    (map-set user-access-history
      { user: tx-sender, facility-id: facility-id }
      {
        total-visits: (+ (get total-visits user-history) u1),
        last-visit: current-block,
        total-spent: (+ (get total-spent user-history) price)
      }
    )
    
    ;; Update platform fees
    (var-set accumulated-platform-fees (+ (var-get accumulated-platform-fees) platform-fee))
    
    ;; Update daily stats
    (update-daily-stats facility-id price current-block)
    
    ;; Update counters
    (var-set access-token-counter new-token-id)
    (var-set total-transactions (+ (var-get total-transactions) u1))
    
    (ok new-token-id)
  )
)

(define-public (verify-access (facility-id uint) (user principal))
  (let
    (
      (active-token-info (unwrap! 
        (map-get? user-active-tokens { user: user, facility-id: facility-id })
        err-not-found
      ))
      (token-id (get token-id active-token-info))
      (token (unwrap! (map-get? access-tokens { token-id: token-id }) err-not-found))
      (current-block burn-block-height)
    )
    ;; Check token validity
    (asserts! (not (get is-used token)) err-access-expired)
    (asserts! (<= current-block (get expires-at token)) err-access-expired)
    (asserts! (is-eq (get facility-id token) facility-id) err-not-found)
    
    (ok true)
  )
)

(define-public (mark-access-used (facility-id uint) (user principal))
  (let
    (
      (facility (unwrap! (map-get? facilities { facility-id: facility-id }) err-not-found))
      (active-token-info (unwrap! 
        (map-get? user-active-tokens { user: user, facility-id: facility-id })
        err-not-found
      ))
      (token-id (get token-id active-token-info))
      (token (unwrap! (map-get? access-tokens { token-id: token-id }) err-not-found))
    )
    ;; Only facility owner can mark as used
    (asserts! (is-eq tx-sender (get owner facility)) err-unauthorized)
    
    ;; Mark token as used
    (map-set access-tokens
      { token-id: token-id }
      (merge token { is-used: true })
    )
    
    ;; Decrease occupancy
    (map-set facilities
      { facility-id: facility-id }
      (merge facility 
        { current-occupancy: (if (> (get current-occupancy facility) u0)
                                (- (get current-occupancy facility) u1)
                                u0) }
      )
    )
    
    (ok true)
  )
)

;; Public Functions - Revenue Management
(define-public (withdraw-revenue (facility-id uint))
  (let
    (
      (facility (unwrap! (map-get? facilities { facility-id: facility-id }) err-not-found))
      (revenue-info (unwrap! (map-get? facility-revenue { facility-id: facility-id }) err-not-found))
      (pending-amount (get pending revenue-info))
    )
    (asserts! (is-eq tx-sender (get owner facility)) err-unauthorized)
    (asserts! (> pending-amount u0) err-no-revenue)
    
    ;; Transfer funds to facility owner
    (unwrap! 
      (as-contract (stx-transfer? pending-amount tx-sender (get owner facility)))
      err-transfer-failed
    )
    
    ;; Update revenue tracking
    (map-set facility-revenue
      { facility-id: facility-id }
      {
        total-collected: (get total-collected revenue-info),
        withdrawn: (+ (get withdrawn revenue-info) pending-amount),
        pending: u0
      }
    )
    
    (ok pending-amount)
  )
)

(define-public (withdraw-platform-fees)
  (let
    (
      (fees (var-get accumulated-platform-fees))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> fees u0) err-no-revenue)
    
    (unwrap! 
      (as-contract (stx-transfer? fees tx-sender contract-owner))
      err-transfer-failed
    )
    
    (var-set accumulated-platform-fees u0)
    (ok fees)
  )
)

;; Read-only Functions
(define-read-only (get-facility (facility-id uint))
  (ok (unwrap! (map-get? facilities { facility-id: facility-id }) err-not-found))
)

(define-read-only (get-access-token (token-id uint))
  (ok (unwrap! (map-get? access-tokens { token-id: token-id }) err-not-found))
)

(define-read-only (get-facility-revenue (facility-id uint))
  (ok (unwrap! (map-get? facility-revenue { facility-id: facility-id }) err-not-found))
)

(define-read-only (get-user-history (user principal) (facility-id uint))
  (ok (default-to 
    { total-visits: u0, last-visit: u0, total-spent: u0 }
    (map-get? user-access-history { user: user, facility-id: facility-id })
  ))
)

(define-read-only (get-user-active-token (user principal) (facility-id uint))
  (ok (map-get? user-active-tokens { user: user, facility-id: facility-id }))
)

(define-read-only (get-daily-stats (facility-id uint) (day uint))
  (ok (default-to 
    { visits: u0, revenue: u0 }
    (map-get? facility-daily-stats { facility-id: facility-id, day: day })
  ))
)

(define-read-only (get-platform-stats)
  (ok {
    total-facilities: (var-get total-facilities),
    total-transactions: (var-get total-transactions),
    accumulated-fees: (var-get accumulated-platform-fees),
    platform-fee-percentage: (var-get platform-fee-percentage)
  })
)

(define-read-only (check-access-valid (facility-id uint) (user principal))
  (let
    (
      (current-block burn-block-height)
    )
    (match (map-get? user-active-tokens { user: user, facility-id: facility-id })
      active-token-info
        (match (map-get? access-tokens { token-id: (get token-id active-token-info) })
          token
            (ok {
              is-valid: (and 
                (not (get is-used token))
                (<= current-block (get expires-at token))
              ),
              expires-at: (get expires-at token),
              is-used: (get is-used token)
            })
          (ok { is-valid: false, expires-at: u0, is-used: true })
        )
      (ok { is-valid: false, expires-at: u0, is-used: true })
    )
  )
)

