;; Magic Number Archaeology Contract
;; Documents mysterious CSS values that appeared during desperate debugging sessions
;; Values like "margin-left: 37.5px" that if changed, break everything

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-severity (err u104))
(define-constant err-invalid-input (err u105))

;; Data Variables
(define-data-var discovery-counter uint u0)
(define-data-var total-discoveries uint u0)

;; Data Maps

;; Main discovery storage
(define-map magic-numbers
  { discovery-id: uint }
  {
    discoverer: principal,
    css-property: (string-ascii 100),
    magic-value: (string-ascii 100),
    context: (string-utf8 500),
    severity: uint,
    timestamp: uint,
    validation-count: uint,
    active: bool
  }
)

;; User discovery tracking
(define-map user-discoveries
  { user: principal }
  {
    total-discoveries: uint,
    highest-severity: uint,
    last-discovery: uint
  }
)

;; Validation tracking (who validated which discovery)
(define-map validations
  { discovery-id: uint, validator: principal }
  { validated: bool, timestamp: uint }
)

;; Property frequency tracking
(define-map property-frequency
  { css-property: (string-ascii 100) }
  { count: uint, last-used: uint }
)

;; Discovery index by user for easier lookup
(define-map user-discovery-index
  { user: principal, index: uint }
  { discovery-id: uint }
)

;; Read-only functions

;; Get discovery details by ID
(define-read-only (get-discovery (discovery-id uint))
  (ok (map-get? magic-numbers { discovery-id: discovery-id }))
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-discoveries { user: user }))
)

;; Get total discoveries count
(define-read-only (get-total-discoveries)
  (ok (var-get total-discoveries))
)

;; Get current discovery counter
(define-read-only (get-discovery-counter)
  (ok (var-get discovery-counter))
)

;; Check if user validated a discovery
(define-read-only (has-validated (discovery-id uint) (validator principal))
  (ok (is-some (map-get? validations { discovery-id: discovery-id, validator: validator })))
)

;; Get property frequency
(define-read-only (get-property-frequency (css-property (string-ascii 100)))
  (ok (map-get? property-frequency { css-property: css-property }))
)

;; Get validation info
(define-read-only (get-validation-info (discovery-id uint) (validator principal))
  (ok (map-get? validations { discovery-id: discovery-id, validator: validator }))
)

;; Calculate desperation score based on severity and validations
(define-read-only (calculate-desperation-score (discovery-id uint))
  (match (map-get? magic-numbers { discovery-id: discovery-id })
    discovery
    (let
      (
        (base-severity (get severity discovery))
        (validation-boost (get validation-count discovery))
        (desperation (+ (* base-severity u10) (* validation-boost u5)))
      )
      (ok desperation)
    )
    (err err-not-found)
  )
)

;; Check if discovery is active
(define-read-only (is-discovery-active (discovery-id uint))
  (match (map-get? magic-numbers { discovery-id: discovery-id })
    discovery (ok (get active discovery))
    (err err-not-found)
  )
)

;; Get user discovery by index
(define-read-only (get-user-discovery-by-index (user principal) (index uint))
  (ok (map-get? user-discovery-index { user: user, index: index }))
)

;; Public functions

;; Record a new magic number discovery
(define-public (record-magic-number 
    (css-property (string-ascii 100))
    (magic-value (string-ascii 100))
    (context (string-utf8 500))
    (severity uint))
  (let
    (
      (new-id (+ (var-get discovery-counter) u1))
      (caller tx-sender)
      (user-stats (default-to 
        { total-discoveries: u0, highest-severity: u0, last-discovery: u0 }
        (map-get? user-discoveries { user: caller })
      ))
    )
    ;; Validate severity (must be between 1 and 10)
    (asserts! (and (>= severity u1) (<= severity u10)) err-invalid-severity)
    
    ;; Validate inputs are not empty
    (asserts! (> (len css-property) u0) err-invalid-input)
    (asserts! (> (len magic-value) u0) err-invalid-input)
    
    ;; Store the magic number
    (map-set magic-numbers
      { discovery-id: new-id }
      {
        discoverer: caller,
        css-property: css-property,
        magic-value: magic-value,
        context: context,
        severity: severity,
        timestamp: stacks-block-height,
        validation-count: u0,
        active: true
      }
    )
    
    ;; Update user statistics
    (map-set user-discoveries
      { user: caller }
      {
        total-discoveries: (+ (get total-discoveries user-stats) u1),
        highest-severity: (if (> severity (get highest-severity user-stats)) 
                            severity 
                            (get highest-severity user-stats)),
        last-discovery: stacks-block-height
      }
    )
    
    ;; Update user discovery index
    (map-set user-discovery-index
      { user: caller, index: (get total-discoveries user-stats) }
      { discovery-id: new-id }
    )
    
    ;; Update property frequency
    (match (map-get? property-frequency { css-property: css-property })
      existing
      (map-set property-frequency
        { css-property: css-property }
        { count: (+ (get count existing) u1), last-used: stacks-block-height }
      )
      (map-set property-frequency
        { css-property: css-property }
        { count: u1, last-used: stacks-block-height }
      )
    )
    
    ;; Update counters
    (var-set discovery-counter new-id)
    (var-set total-discoveries (+ (var-get total-discoveries) u1))
    
    (ok new-id)
  )
)

;; Validate someone else's magic number discovery
(define-public (validate-discovery (discovery-id uint))
  (let
    (
      (caller tx-sender)
      (discovery (unwrap! (map-get? magic-numbers { discovery-id: discovery-id }) err-not-found))
    )
    ;; Cannot validate your own discovery
    (asserts! (not (is-eq caller (get discoverer discovery))) err-unauthorized)
    
    ;; Check if already validated
    (asserts! (is-none (map-get? validations { discovery-id: discovery-id, validator: caller })) 
              err-already-exists)
    
    ;; Check if discovery is active
    (asserts! (get active discovery) err-not-found)
    
    ;; Record validation
    (map-set validations
      { discovery-id: discovery-id, validator: caller }
      { validated: true, timestamp: stacks-block-height }
    )
    
    ;; Update discovery validation count
    (map-set magic-numbers
      { discovery-id: discovery-id }
      (merge discovery { validation-count: (+ (get validation-count discovery) u1) })
    )
    
    (ok true)
  )
)

;; Deactivate a discovery (only by owner or discoverer)
(define-public (deactivate-discovery (discovery-id uint))
  (let
    (
      (caller tx-sender)
      (discovery (unwrap! (map-get? magic-numbers { discovery-id: discovery-id }) err-not-found))
    )
    ;; Only owner or discoverer can deactivate
    (asserts! (or (is-eq caller contract-owner) 
                  (is-eq caller (get discoverer discovery))) 
              err-unauthorized)
    
    ;; Update discovery status
    (map-set magic-numbers
      { discovery-id: discovery-id }
      (merge discovery { active: false })
    )
    
    (ok true)
  )
)

;; Update discovery context (only by discoverer)
(define-public (update-context (discovery-id uint) (new-context (string-utf8 500)))
  (let
    (
      (caller tx-sender)
      (discovery (unwrap! (map-get? magic-numbers { discovery-id: discovery-id }) err-not-found))
    )
    ;; Only discoverer can update context
    (asserts! (is-eq caller (get discoverer discovery)) err-unauthorized)
    
    ;; Validate input
    (asserts! (> (len new-context) u0) err-invalid-input)
    
    ;; Update discovery
    (map-set magic-numbers
      { discovery-id: discovery-id }
      (merge discovery { context: new-context })
    )
    
    (ok true)
  )
)

