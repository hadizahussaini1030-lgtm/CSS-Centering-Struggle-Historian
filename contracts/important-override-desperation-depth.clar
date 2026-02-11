;; Important Override Desperation Depth Contract
;; Counts !important declarations as measure of CSS specificity war casualties
;; Tracks the escalation of CSS battles and measures developer desperation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-count (err u204))
(define-constant err-invalid-input (err u205))

;; Data Variables
(define-data-var override-counter uint u0)
(define-data-var total-overrides uint u0)
(define-data-var total-important-count uint u0)

;; Data Maps

;; Main override storage
(define-map override-records
  { override-id: uint }
  {
    reporter: principal,
    css-selector: (string-ascii 200),
    important-count: uint,
    context: (string-utf8 500),
    desperation-depth: uint,
    timestamp: uint,
    sympathy-count: uint,
    active: bool
  }
)

;; User override tracking
(define-map user-overrides
  { user: principal }
  {
    total-reports: uint,
    total-important-used: uint,
    highest-desperation: uint,
    last-report: uint
  }
)

;; Sympathy tracking (community empathy for desperation)
(define-map sympathies
  { override-id: uint, sympathizer: principal }
  { expressed: bool, timestamp: uint }
)

;; Selector complexity tracking
(define-map selector-stats
  { css-selector: (string-ascii 200) }
  { report-count: uint, total-important: uint, last-reported: uint }
)

;; User report index for easier lookup
(define-map user-report-index
  { user: principal, index: uint }
  { override-id: uint }
)

;; Desperation level tracking (for statistics)
(define-map desperation-levels
  { level: uint }
  { count: uint }
)

;; Read-only functions

;; Get override record by ID
(define-read-only (get-override (override-id uint))
  (ok (map-get? override-records { override-id: override-id }))
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-overrides { user: user }))
)

;; Get total overrides reported
(define-read-only (get-total-overrides)
  (ok (var-get total-overrides))
)

;; Get total !important declarations across all reports
(define-read-only (get-total-important-count)
  (ok (var-get total-important-count))
)

;; Get current override counter
(define-read-only (get-override-counter)
  (ok (var-get override-counter))
)

;; Check if user expressed sympathy
(define-read-only (has-sympathized (override-id uint) (sympathizer principal))
  (ok (is-some (map-get? sympathies { override-id: override-id, sympathizer: sympathizer })))
)

;; Get selector statistics
(define-read-only (get-selector-stats (css-selector (string-ascii 200)))
  (ok (map-get? selector-stats { css-selector: css-selector }))
)

;; Get sympathy info
(define-read-only (get-sympathy-info (override-id uint) (sympathizer principal))
  (ok (map-get? sympathies { override-id: override-id, sympathizer: sympathizer }))
)

;; Calculate desperation depth (based on !important count)
;; Formula: count * 10 + sympathy_count * 2
(define-read-only (calculate-desperation-depth (important-count uint) (sympathy-count uint))
  (ok (+ (* important-count u10) (* sympathy-count u2)))
)

;; Get desperation level statistics
(define-read-only (get-desperation-level-stats (level uint))
  (ok (map-get? desperation-levels { level: level }))
)

;; Check if override is active
(define-read-only (is-override-active (override-id uint))
  (match (map-get? override-records { override-id: override-id })
    override (ok (get active override))
    (err err-not-found)
  )
)

;; Get user report by index
(define-read-only (get-user-report-by-index (user principal) (index uint))
  (ok (map-get? user-report-index { user: user, index: index }))
)

;; Assess severity based on important count
(define-read-only (assess-severity (important-count uint))
  (ok 
    (if (<= important-count u2)
      "mild"
      (if (<= important-count u5)
        "moderate"
        (if (<= important-count u10)
          "severe"
          "critical"
        )
      )
    )
  )
)

;; Public functions

;; Record a new override incident
(define-public (record-override
    (css-selector (string-ascii 200))
    (important-count uint)
    (context (string-utf8 500)))
  (let
    (
      (new-id (+ (var-get override-counter) u1))
      (caller tx-sender)
      (user-stats (default-to
        { total-reports: u0, total-important-used: u0, highest-desperation: u0, last-report: u0 }
        (map-get? user-overrides { user: caller })
      ))
      (desperation (+ (* important-count u10) u0)) ;; Base calculation
      (desperation-level (if (<= important-count u5) u1 (if (<= important-count u10) u2 u3)))
    )
    ;; Validate important count (must be at least 1)
    (asserts! (>= important-count u1) err-invalid-count)
    
    ;; Validate inputs are not empty
    (asserts! (> (len css-selector) u0) err-invalid-input)
    
    ;; Store the override record
    (map-set override-records
      { override-id: new-id }
      {
        reporter: caller,
        css-selector: css-selector,
        important-count: important-count,
        context: context,
        desperation-depth: desperation,
        timestamp: stacks-block-height,
        sympathy-count: u0,
        active: true
      }
    )
    
    ;; Update user statistics
    (map-set user-overrides
      { user: caller }
      {
        total-reports: (+ (get total-reports user-stats) u1),
        total-important-used: (+ (get total-important-used user-stats) important-count),
        highest-desperation: (if (> desperation (get highest-desperation user-stats))
                               desperation
                               (get highest-desperation user-stats)),
        last-report: stacks-block-height
      }
    )
    
    ;; Update user report index
    (map-set user-report-index
      { user: caller, index: (get total-reports user-stats) }
      { override-id: new-id }
    )
    
    ;; Update selector statistics
    (match (map-get? selector-stats { css-selector: css-selector })
      existing
      (map-set selector-stats
        { css-selector: css-selector }
        {
          report-count: (+ (get report-count existing) u1),
          total-important: (+ (get total-important existing) important-count),
          last-reported: stacks-block-height
        }
      )
      (map-set selector-stats
        { css-selector: css-selector }
        {
          report-count: u1,
          total-important: important-count,
          last-reported: stacks-block-height
        }
      )
    )
    
    ;; Update desperation level statistics
    (match (map-get? desperation-levels { level: desperation-level })
      existing
      (map-set desperation-levels
        { level: desperation-level }
        { count: (+ (get count existing) u1) }
      )
      (map-set desperation-levels
        { level: desperation-level }
        { count: u1 }
      )
    )
    
    ;; Update global counters
    (var-set override-counter new-id)
    (var-set total-overrides (+ (var-get total-overrides) u1))
    (var-set total-important-count (+ (var-get total-important-count) important-count))
    
    (ok new-id)
  )
)

;; Express sympathy for someone's override struggle
(define-public (express-sympathy (override-id uint))
  (let
    (
      (caller tx-sender)
      (override (unwrap! (map-get? override-records { override-id: override-id }) err-not-found))
      (current-sympathy (get sympathy-count override))
      (important-count (get important-count override))
      (new-desperation (+ (* important-count u10) (* (+ current-sympathy u1) u2)))
    )
    ;; Cannot sympathize with your own report
    (asserts! (not (is-eq caller (get reporter override))) err-unauthorized)
    
    ;; Check if already sympathized
    (asserts! (is-none (map-get? sympathies { override-id: override-id, sympathizer: caller }))
              err-already-exists)
    
    ;; Check if override is active
    (asserts! (get active override) err-not-found)
    
    ;; Record sympathy
    (map-set sympathies
      { override-id: override-id, sympathizer: caller }
      { expressed: true, timestamp: stacks-block-height }
    )
    
    ;; Update override record with new sympathy count and desperation depth
    (map-set override-records
      { override-id: override-id }
      (merge override {
        sympathy-count: (+ current-sympathy u1),
        desperation-depth: new-desperation
      })
    )
    
    (ok true)
  )
)

;; Deactivate an override report (only by owner or reporter)
(define-public (deactivate-override (override-id uint))
  (let
    (
      (caller tx-sender)
      (override (unwrap! (map-get? override-records { override-id: override-id }) err-not-found))
    )
    ;; Only owner or reporter can deactivate
    (asserts! (or (is-eq caller contract-owner)
                  (is-eq caller (get reporter override)))
              err-unauthorized)
    
    ;; Update override status
    (map-set override-records
      { override-id: override-id }
      (merge override { active: false })
    )
    
    (ok true)
  )
)

;; Update override context (only by reporter)
(define-public (update-override-context (override-id uint) (new-context (string-utf8 500)))
  (let
    (
      (caller tx-sender)
      (override (unwrap! (map-get? override-records { override-id: override-id }) err-not-found))
    )
    ;; Only reporter can update context
    (asserts! (is-eq caller (get reporter override)) err-unauthorized)
    
    ;; Validate input
    (asserts! (> (len new-context) u0) err-invalid-input)
    
    ;; Update override record
    (map-set override-records
      { override-id: override-id }
      (merge override { context: new-context })
    )
    
    (ok true)
  )
)

