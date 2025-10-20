;; Water Quality Tracker Smart Contract
;; Tracks water quality measurements and safety parameters
;; Manages testing schedules, compliance reporting, and contamination alerts

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u600))
(define-constant ERR-NOT-FOUND (err u601))
(define-constant ERR-INVALID-INPUT (err u602))
(define-constant ERR-ALREADY-EXISTS (err u603))
(define-constant ERR-QUALITY-VIOLATION (err u604))
(define-constant ERR-ALERT-ACTIVE (err u605))

;; Data Variables
(define-data-var total-tests-recorded uint u0)
(define-data-var total-facilities uint u0)
(define-data-var active-alerts uint u0)
(define-data-var contract-active bool true)
(define-data-var compliance-threshold uint u95) ;; 95% compliance required

;; Data Maps

;; Water quality tests: test-id -> test details
(define-map quality-tests
  { test-id: (string-ascii 64) }
  {
    sample-location: (string-ascii 128),
    test-date: uint,
    technician-id: (string-ascii 64),
    ph-level: uint,
    chlorine-level: uint,
    turbidity: uint,
    bacterial-count: uint,
    heavy-metals: uint,
    compliance-status: (string-ascii 20),
    certification-body: (string-ascii 64)
  }
)

;; Treatment facilities: facility-id -> facility details
(define-map treatment-facilities
  { facility-id: (string-ascii 64) }
  {
    facility-name: (string-ascii 128),
    location: (string-ascii 256),
    capacity: uint,
    treatment-type: (string-ascii 64),
    operational-status: (string-ascii 20),
    last-maintenance: uint,
    efficiency-rating: uint,
    compliance-score: uint
  }
)

;; Quality alerts: alert-id -> alert details
(define-map quality-alerts
  { alert-id: (string-ascii 64) }
  {
    location: (string-ascii 128),
    alert-type: (string-ascii 32),
    severity-level: (string-ascii 16),
    parameter-violated: (string-ascii 32),
    threshold-value: uint,
    actual-value: uint,
    alert-timestamp: uint,
    response-status: (string-ascii 20),
    resolution-date: uint
  }
)

;; Compliance reports: {facility-id, period} -> compliance data
(define-map compliance-reports
  { facility-id: (string-ascii 64), period: uint }
  {
    total-tests: uint,
    passed-tests: uint,
    failed-tests: uint,
    compliance-rate: uint,
    violations: uint,
    corrective-actions: uint,
    report-status: (string-ascii 20),
    regulatory-body: (string-ascii 64)
  }
)

;; Quality standards: parameter -> standard values
(define-map quality-standards
  { parameter: (string-ascii 32) }
  {
    minimum-value: uint,
    maximum-value: uint,
    optimal-range-low: uint,
    optimal-range-high: uint,
    measurement-unit: (string-ascii 16),
    testing-frequency: uint,
    regulatory-source: (string-ascii 64)
  }
)

;; Treatment processes: {facility-id, process} -> process details
(define-map treatment-processes
  { facility-id: (string-ascii 64), process: (string-ascii 32) }
  {
    process-name: (string-ascii 64),
    input-quality: uint,
    output-quality: uint,
    effectiveness: uint,
    operational-cost: uint,
    maintenance-schedule: uint,
    last-optimization: uint
  }
)

;; Technician registry: technician-id -> technician details
(define-map technician-registry
  { technician-id: (string-ascii 64) }
  {
    technician-name: (string-ascii 128),
    certifications: (string-ascii 256),
    specializations: (string-ascii 128),
    tests-conducted: uint,
    accuracy-rating: uint,
    last-training: uint
  }
)

;; Public Functions

;; Record water quality test result
(define-public (record-test-result (test-id (string-ascii 64)) (sample-location (string-ascii 128)) (technician-id (string-ascii 64)) (ph-level uint) (chlorine-level uint) (turbidity uint) (bacterial-count uint) (heavy-metals uint))
  (let (
    (ph-compliant (check-parameter-compliance "ph" ph-level))
    (chlorine-compliant (check-parameter-compliance "chlorine" chlorine-level))
    (turbidity-compliant (check-parameter-compliance "turbidity" turbidity))
    (bacterial-compliant (check-parameter-compliance "bacteria" bacterial-count))
    (metals-compliant (check-parameter-compliance "heavy-metals" heavy-metals))
    (overall-compliant (and ph-compliant (and chlorine-compliant (and turbidity-compliant (and bacterial-compliant metals-compliant)))))
  )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? quality-tests {test-id: test-id})) ERR-ALREADY-EXISTS)
    (asserts! (is-some (map-get? technician-registry {technician-id: technician-id})) ERR-NOT-FOUND)
    
    ;; Record test result
    (map-set quality-tests
      {test-id: test-id}
      {
        sample-location: sample-location,
        test-date: block-height,
        technician-id: technician-id,
        ph-level: ph-level,
        chlorine-level: chlorine-level,
        turbidity: turbidity,
        bacterial-count: bacterial-count,
        heavy-metals: heavy-metals,
        compliance-status: (if overall-compliant "compliant" "non-compliant"),
        certification-body: "EPA"
      }
    )
    
    ;; Note: In a complete implementation, alerts would be generated for non-compliant parameters
    
    (var-set total-tests-recorded (+ (var-get total-tests-recorded) u1))
    (ok overall-compliant)
  )
)

;; Register treatment facility
(define-public (register-facility (facility-id (string-ascii 64)) (facility-name (string-ascii 128)) (location (string-ascii 256)) (capacity uint) (treatment-type (string-ascii 64)))
  (begin
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? treatment-facilities {facility-id: facility-id})) ERR-ALREADY-EXISTS)
    (asserts! (> capacity u0) ERR-INVALID-INPUT)
    
    (map-set treatment-facilities
      {facility-id: facility-id}
      {
        facility-name: facility-name,
        location: location,
        capacity: capacity,
        treatment-type: treatment-type,
        operational-status: "active",
        last-maintenance: block-height,
        efficiency-rating: u85,
        compliance-score: u100
      }
    )
    
    (var-set total-facilities (+ (var-get total-facilities) u1))
    (ok true)
  )
)

;; Update treatment facility status
(define-public (update-treatment-status (facility-id (string-ascii 64)) (process (string-ascii 32)) (input-quality uint) (output-quality uint) (effectiveness uint))
  (let (
    (facility-info (unwrap! (map-get? treatment-facilities {facility-id: facility-id}) ERR-NOT-FOUND))
  )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= input-quality u100) ERR-INVALID-INPUT)
    (asserts! (<= output-quality u100) ERR-INVALID-INPUT)
    (asserts! (<= effectiveness u100) ERR-INVALID-INPUT)
    
    ;; Record treatment process data
    (map-set treatment-processes
      {facility-id: facility-id, process: process}
      {
        process-name: process,
        input-quality: input-quality,
        output-quality: output-quality,
        effectiveness: effectiveness,
        operational-cost: (* (get capacity facility-info) u10), ;; Simplified cost calculation
        maintenance-schedule: u30, ;; 30 blocks
        last-optimization: block-height
      }
    )
    
    ;; Update facility efficiency rating
    (map-set treatment-facilities
      {facility-id: facility-id}
      (merge facility-info {
        efficiency-rating: effectiveness,
        compliance-score: (if (>= output-quality (var-get compliance-threshold)) u100 u75)
      })
    )
    
    (ok true)
  )
)

;; Trigger quality alert
(define-public (trigger-quality-alert (location (string-ascii 128)) (parameter (string-ascii 32)) (actual-value uint) (severity (string-ascii 16)))
  (let (
    (alert-id (uint-to-string (+ (var-get active-alerts) u1)))
    (standard (map-get? quality-standards {parameter: parameter}))
  )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    
    (map-set quality-alerts
      {alert-id: alert-id}
      {
        location: location,
        alert-type: "quality-violation",
        severity-level: severity,
        parameter-violated: parameter,
        threshold-value: (match standard std (get maximum-value std) u0),
        actual-value: actual-value,
        alert-timestamp: block-height,
        response-status: "active",
        resolution-date: u0
      }
    )
    
    (var-set active-alerts (+ (var-get active-alerts) u1))
    (ok alert-id)
  )
)

;; Generate compliance report
(define-public (generate-compliance-report (facility-id (string-ascii 64)) (period uint) (total-tests uint) (passed-tests uint))
  (let (
    (failed-tests (- total-tests passed-tests))
    (compliance-rate (if (> total-tests u0) (/ (* passed-tests u100) total-tests) u0))
    (violations (if (< compliance-rate (var-get compliance-threshold)) u1 u0))
  )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-some (map-get? treatment-facilities {facility-id: facility-id})) ERR-NOT-FOUND)
    
    (map-set compliance-reports
      {facility-id: facility-id, period: period}
      {
        total-tests: total-tests,
        passed-tests: passed-tests,
        failed-tests: failed-tests,
        compliance-rate: compliance-rate,
        violations: violations,
        corrective-actions: violations,
        report-status: "submitted",
        regulatory-body: "EPA"
      }
    )
    
    (ok compliance-rate)
  )
)

;; Register technician
(define-public (register-technician (technician-id (string-ascii 64)) (technician-name (string-ascii 128)) (certifications (string-ascii 256)) (specializations (string-ascii 128)))
  (begin
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? technician-registry {technician-id: technician-id})) ERR-ALREADY-EXISTS)
    
    (map-set technician-registry
      {technician-id: technician-id}
      {
        technician-name: technician-name,
        certifications: certifications,
        specializations: specializations,
        tests-conducted: u0,
        accuracy-rating: u100,
        last-training: block-height
      }
    )
    
    (ok true)
  )
)

;; Set quality standards
(define-public (set-quality-standard (parameter (string-ascii 32)) (min-value uint) (max-value uint) (optimal-low uint) (optimal-high uint) (unit (string-ascii 16)) (frequency uint))
  (begin
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= min-value max-value) ERR-INVALID-INPUT)
    
    (map-set quality-standards
      {parameter: parameter}
      {
        minimum-value: min-value,
        maximum-value: max-value,
        optimal-range-low: optimal-low,
        optimal-range-high: optimal-high,
        measurement-unit: unit,
        testing-frequency: frequency,
        regulatory-source: "EPA"
      }
    )
    
    (ok true)
  )
)

;; Read-only Functions

;; Get quality test result
(define-read-only (get-quality-test (test-id (string-ascii 64)))
  (map-get? quality-tests {test-id: test-id})
)

;; Get treatment facility info
(define-read-only (get-facility-info (facility-id (string-ascii 64)))
  (map-get? treatment-facilities {facility-id: facility-id})
)

;; Get quality alert
(define-read-only (get-quality-alert (alert-id (string-ascii 64)))
  (map-get? quality-alerts {alert-id: alert-id})
)

;; Get compliance report
(define-read-only (get-compliance-report (facility-id (string-ascii 64)) (period uint))
  (map-get? compliance-reports {facility-id: facility-id, period: period})
)

;; Get quality standard
(define-read-only (get-quality-standard (parameter (string-ascii 32)))
  (map-get? quality-standards {parameter: parameter})
)

;; Get treatment process info
(define-read-only (get-treatment-process (facility-id (string-ascii 64)) (process (string-ascii 32)))
  (map-get? treatment-processes {facility-id: facility-id, process: process})
)

;; Get technician info
(define-read-only (get-technician-info (technician-id (string-ascii 64)))
  (map-get? technician-registry {technician-id: technician-id})
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-tests: (var-get total-tests-recorded),
    total-facilities: (var-get total-facilities),
    active-alerts: (var-get active-alerts),
    compliance-threshold: (var-get compliance-threshold),
    contract-active: (var-get contract-active)
  }
)

;; Private Functions

;; Check parameter compliance
(define-private (check-parameter-compliance (parameter (string-ascii 32)) (value uint))
  (match (map-get? quality-standards {parameter: parameter})
    standard (and (>= value (get minimum-value standard)) (<= value (get maximum-value standard)))
    true ;; If no standard defined, assume compliant
  )
)

;; Simple integer to ASCII conversion (simplified)
(define-private (uint-to-string (value uint))
  (if (< value u10)
    (if (is-eq value u0) "0"
    (if (is-eq value u1) "1"
    (if (is-eq value u2) "2"
    (if (is-eq value u3) "3"
    (if (is-eq value u4) "4"
    (if (is-eq value u5) "5"
    (if (is-eq value u6) "6"
    (if (is-eq value u7) "7"
    (if (is-eq value u8) "8"
    "9")))))))))
    "10+"
  )
)

;; Update compliance threshold (admin only)
(define-public (update-compliance-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (and (<= new-threshold u100) (>= new-threshold u50)) ERR-INVALID-INPUT)
    (var-set compliance-threshold new-threshold)
    (ok new-threshold)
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
