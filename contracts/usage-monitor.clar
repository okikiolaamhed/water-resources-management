;; Water Usage Monitor Smart Contract
;; Monitors water usage across residential and commercial customers
;; Tracks consumption patterns, billing cycles, and conservation programs

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u500))
(define-constant ERR-NOT-FOUND (err u501))
(define-constant ERR-INVALID-INPUT (err u502))
(define-constant ERR-ALREADY-EXISTS (err u503))
(define-constant ERR-USAGE-EXCEEDED (err u504))
(define-constant ERR-BILLING-ERROR (err u505))

;; Data Variables
(define-data-var total-customers uint u0)
(define-data-var total-usage-recorded uint u0)
(define-data-var current-billing-period uint u1)
(define-data-var contract-active bool true)
(define-data-var base-rate uint u250) ;; $2.50 per unit
(define-data-var conservation-threshold uint u80) ;; 80% of baseline for rewards

;; Data Maps

;; Customer registry: customer-id -> customer details
(define-map customer-registry
  { customer-id: (string-ascii 64) }
  {
    address: (string-ascii 256),
    customer-type: (string-ascii 32),
    registration-date: uint,
    base-allocation: uint,
    rate-tier: (string-ascii 16),
    account-status: (string-ascii 20),
    conservation-enrolled: bool,
    contact-info: (string-ascii 128)
  }
)

;; Usage records: {customer-id, period} -> usage data
(define-map usage-records
  { customer-id: (string-ascii 64), period: uint }
  {
    previous-reading: uint,
    current-reading: uint,
    usage-amount: uint,
    reading-date: uint,
    meter-id: (string-ascii 64),
    billing-status: (string-ascii 20),
    estimated: bool
  }
)

;; Conservation programs: customer-id -> conservation data
(define-map conservation-programs
  { customer-id: (string-ascii 64) }
  {
    baseline-usage: uint,
    conservation-target: uint,
    current-savings: uint,
    total-rewards: uint,
    program-start: uint,
    achievement-level: (string-ascii 16)
  }
)

;; Billing records: {customer-id, period} -> billing details
(define-map billing-records
  { customer-id: (string-ascii 64), period: uint }
  {
    usage-amount: uint,
    base-charges: uint,
    overage-charges: uint,
    conservation-credits: uint,
    total-bill: uint,
    due-date: uint,
    payment-status: (string-ascii 20)
  }
)

;; Meter readings: {meter-id, timestamp} -> reading data
(define-map meter-readings
  { meter-id: (string-ascii 64), timestamp: uint }
  {
    customer-id: (string-ascii 64),
    reading-value: uint,
    reading-type: (string-ascii 16),
    technician-id: (string-ascii 64),
    accuracy-rating: uint,
    anomaly-detected: bool
  }
)

;; Rate structures: tier -> pricing information
(define-map rate-structures
  { tier: (string-ascii 16) }
  {
    tier-limit: uint,
    rate-per-unit: uint,
    seasonal-multiplier: uint,
    conservation-discount: uint,
    description: (string-ascii 128)
  }
)

;; Usage analytics: {customer-id, metric} -> analytics data
(define-map usage-analytics
  { customer-id: (string-ascii 64), metric: (string-ascii 32) }
  {
    average-usage: uint,
    peak-usage: uint,
    seasonal-pattern: (string-ascii 64),
    efficiency-score: uint,
    trend-direction: (string-ascii 16),
    last-updated: uint
  }
)

;; Public Functions

;; Register new customer
(define-public (register-customer (customer-id (string-ascii 64)) (address (string-ascii 256)) (customer-type (string-ascii 32)) (base-allocation uint) (contact-info (string-ascii 128)))
  (begin
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? customer-registry {customer-id: customer-id})) ERR-ALREADY-EXISTS)
    (asserts! (> base-allocation u0) ERR-INVALID-INPUT)
    
    (map-set customer-registry
      {customer-id: customer-id}
      {
        address: address,
        customer-type: customer-type,
        registration-date: block-height,
        base-allocation: base-allocation,
        rate-tier: "standard",
        account-status: "active",
        conservation-enrolled: false,
        contact-info: contact-info
      }
    )
    
    (var-set total-customers (+ (var-get total-customers) u1))
    (ok true)
  )
)

;; Record water usage
(define-public (record-usage (customer-id (string-ascii 64)) (meter-reading uint) (meter-id (string-ascii 64)) (estimated bool))
  (let (
    (customer-info (unwrap! (map-get? customer-registry {customer-id: customer-id}) ERR-NOT-FOUND))
    (current-period (var-get current-billing-period))
    (previous-record (map-get? usage-records {customer-id: customer-id, period: (- current-period u1)}))
    (previous-reading (match previous-record record (get current-reading record) u0))
    (usage-amount (if (>= meter-reading previous-reading) (- meter-reading previous-reading) u0))
  )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get account-status customer-info) "active") ERR-UNAUTHORIZED)
    (asserts! (> meter-reading previous-reading) ERR-INVALID-INPUT)
    
    ;; Record usage
    (map-set usage-records
      {customer-id: customer-id, period: current-period}
      {
        previous-reading: previous-reading,
        current-reading: meter-reading,
        usage-amount: usage-amount,
        reading-date: block-height,
        meter-id: meter-id,
        billing-status: "pending",
        estimated: estimated
      }
    )
    
    ;; Record meter reading
    (map-set meter-readings
      {meter-id: meter-id, timestamp: block-height}
      {
        customer-id: customer-id,
        reading-value: meter-reading,
        reading-type: (if estimated "estimated" "actual"),
        technician-id: "system",
        accuracy-rating: (if estimated u85 u100),
        anomaly-detected: (> usage-amount (* (get base-allocation customer-info) u3))
      }
    )
    
    (var-set total-usage-recorded (+ (var-get total-usage-recorded) usage-amount))
    (ok usage-amount)
  )
)

;; Calculate customer bill
(define-public (calculate-bill (customer-id (string-ascii 64)) (period uint))
  (let (
    (customer-info (unwrap! (map-get? customer-registry {customer-id: customer-id}) ERR-NOT-FOUND))
    (usage-record (unwrap! (map-get? usage-records {customer-id: customer-id, period: period}) ERR-NOT-FOUND))
    (usage-amount (get usage-amount usage-record))
    (base-allocation (get base-allocation customer-info))
    (overage (if (> usage-amount base-allocation) (- usage-amount base-allocation) u0))
    (base-charges (* base-allocation (var-get base-rate)))
    (overage-charges (* overage (* (var-get base-rate) u2))) ;; 2x rate for overage
    (conservation-credit (if (get conservation-enrolled customer-info) (calculate-conservation-credit customer-id usage-amount) u0))
    (total-bill (- (+ base-charges overage-charges) conservation-credit))
  )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    
    (map-set billing-records
      {customer-id: customer-id, period: period}
      {
        usage-amount: usage-amount,
        base-charges: base-charges,
        overage-charges: overage-charges,
        conservation-credits: conservation-credit,
        total-bill: total-bill,
        due-date: (+ block-height u4320), ;; 30 days
        payment-status: "pending"
      }
    )
    
    ;; Update usage record billing status
    (map-set usage-records
      {customer-id: customer-id, period: period}
      (merge usage-record {billing-status: "billed"})
    )
    
    (ok total-bill)
  )
)

;; Enroll in conservation program
(define-public (enroll-conservation (customer-id (string-ascii 64)) (baseline-usage uint) (conservation-target uint))
  (let (
    (customer-info (unwrap! (map-get? customer-registry {customer-id: customer-id}) ERR-NOT-FOUND))
  )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (> conservation-target u0) ERR-INVALID-INPUT)
    (asserts! (< conservation-target baseline-usage) ERR-INVALID-INPUT)
    
    ;; Enroll customer in conservation program
    (map-set conservation-programs
      {customer-id: customer-id}
      {
        baseline-usage: baseline-usage,
        conservation-target: conservation-target,
        current-savings: u0,
        total-rewards: u0,
        program-start: block-height,
        achievement-level: "bronze"
      }
    )
    
    ;; Update customer record
    (map-set customer-registry
      {customer-id: customer-id}
      (merge customer-info {conservation-enrolled: true})
    )
    
    (ok true)
  )
)

;; Update rate structure
(define-public (update-rate-structure (tier (string-ascii 16)) (tier-limit uint) (rate-per-unit uint) (seasonal-multiplier uint) (conservation-discount uint) (description (string-ascii 128)))
  (begin
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    (map-set rate-structures
      {tier: tier}
      {
        tier-limit: tier-limit,
        rate-per-unit: rate-per-unit,
        seasonal-multiplier: seasonal-multiplier,
        conservation-discount: conservation-discount,
        description: description
      }
    )
    
    (ok true)
  )
)

;; Advance billing period
(define-public (advance-billing-period)
  (begin
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    (var-set current-billing-period (+ (var-get current-billing-period) u1))
    (ok (var-get current-billing-period))
  )
)

;; Read-only Functions

;; Get customer information
(define-read-only (get-customer-info (customer-id (string-ascii 64)))
  (map-get? customer-registry {customer-id: customer-id})
)

;; Get usage record
(define-read-only (get-usage-record (customer-id (string-ascii 64)) (period uint))
  (map-get? usage-records {customer-id: customer-id, period: period})
)

;; Get billing record
(define-read-only (get-billing-record (customer-id (string-ascii 64)) (period uint))
  (map-get? billing-records {customer-id: customer-id, period: period})
)

;; Get conservation program info
(define-read-only (get-conservation-info (customer-id (string-ascii 64)))
  (map-get? conservation-programs {customer-id: customer-id})
)

;; Get meter reading
(define-read-only (get-meter-reading (meter-id (string-ascii 64)) (timestamp uint))
  (map-get? meter-readings {meter-id: meter-id, timestamp: timestamp})
)

;; Get rate structure
(define-read-only (get-rate-structure (tier (string-ascii 16)))
  (map-get? rate-structures {tier: tier})
)

;; Get usage analytics
(define-read-only (get-usage-analytics (customer-id (string-ascii 64)) (metric (string-ascii 32)))
  (map-get? usage-analytics {customer-id: customer-id, metric: metric})
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-customers: (var-get total-customers),
    total-usage: (var-get total-usage-recorded),
    current-period: (var-get current-billing-period),
    base-rate: (var-get base-rate),
    contract-active: (var-get contract-active)
  }
)

;; Private Functions

;; Calculate conservation credit
(define-private (calculate-conservation-credit (customer-id (string-ascii 64)) (usage-amount uint))
  (match (map-get? conservation-programs {customer-id: customer-id})
    program-info
      (let (
        (savings (if (< usage-amount (get conservation-target program-info)) 
                   (- (get conservation-target program-info) usage-amount) u0))
        (credit-rate (* (var-get base-rate) u1)) ;; 100% credit for savings
      )
        (* savings credit-rate)
      )
    u0
  )
)

;; Update base rate (admin only)
(define-public (update-base-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (> new-rate u0) ERR-INVALID-INPUT)
    (var-set base-rate new-rate)
    (ok new-rate)
  )
)

;; Toggle contract state (admin only)
(define-public (toggle-contract-state)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (var-set contract-active (not (var-get contract-active)))
    (ok (var-get contract-active))
  )
)
