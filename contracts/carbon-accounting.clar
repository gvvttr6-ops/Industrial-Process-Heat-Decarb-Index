;; Carbon Accounting Contract
;; Scope 1 displacement and Scope 2 time-matching for electricity
;; Calculates carbon emissions reductions for industrial process heat

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-data (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-baseline-exists (err u204))
(define-constant err-negative-reduction (err u205))
(define-constant err-future-timestamp (err u206))
(define-constant err-invalid-intensity (err u207))

;; Emission factors (kg CO2e per unit)
(define-constant scope1-natural-gas-factor u5300)  ;; kg CO2e per m3
(define-constant scope1-fuel-oil-factor u7400)     ;; kg CO2e per liter
(define-constant scope1-coal-factor u9400)         ;; kg CO2e per kg

;; Data Variables
(define-data-var facility-counter uint u0)
(define-data-var baseline-counter uint u0)
(define-data-var reduction-counter uint u0)
(define-data-var grid-intensity-counter uint u0)
(define-data-var authorized-reporter principal contract-owner)

;; Data Maps

;; Facility registry
(define-map facilities
  { facility-id: uint }
  {
    owner: principal,
    name: (string-ascii 256),
    location: (string-ascii 256),
    registered-date: uint,
    is-active: bool
  }
)

;; Baseline emissions for facilities
(define-map baselines
  { baseline-id: uint }
  {
    facility-id: uint,
    period-start: uint,
    period-end: uint,
    scope1-emissions: uint,      ;; kg CO2e
    scope2-emissions: uint,      ;; kg CO2e
    total-emissions: uint,       ;; kg CO2e
    natural-gas-consumed: uint,  ;; m3
    fuel-oil-consumed: uint,     ;; liters
    electricity-consumed: uint,  ;; kWh
    established-by: principal,
    established-date: uint
  }
)

;; Grid carbon intensity (kg CO2e per kWh)
(define-map grid-intensity
  { intensity-id: uint }
  {
    timestamp: uint,
    intensity: uint,           ;; kg CO2e per kWh (scaled by 1000)
    region: (string-ascii 64),
    reported-by: principal,
    verified: bool
  }
)

;; Calculated emission reductions
(define-map emission-reductions
  { reduction-id: uint }
  {
    facility-id: uint,
    baseline-id: uint,
    period-start: uint,
    period-end: uint,
    scope1-reduction: uint,      ;; kg CO2e reduced
    scope2-reduction: uint,      ;; kg CO2e reduced (can be negative if increased)
    net-reduction: uint,         ;; total kg CO2e reduced
    electricity-consumed: uint,  ;; kWh
    fuel-displaced: uint,        ;; units of fuel no longer used
    calculated-by: principal,
    calculated-date: uint,
    verified: bool
  }
)

;; Read-only functions

(define-read-only (get-facility (facility-id uint))
  (map-get? facilities { facility-id: facility-id })
)

(define-read-only (get-baseline (baseline-id uint))
  (map-get? baselines { baseline-id: baseline-id })
)

(define-read-only (get-reduction (reduction-id uint))
  (map-get? emission-reductions { reduction-id: reduction-id })
)

(define-read-only (get-grid-intensity-data (intensity-id uint))
  (map-get? grid-intensity { intensity-id: intensity-id })
)

(define-read-only (get-facility-count)
  (ok (var-get facility-counter))
)

(define-read-only (get-baseline-count)
  (ok (var-get baseline-counter))
)

(define-read-only (get-reduction-count)
  (ok (var-get reduction-counter))
)

;; Public functions

;; Register a facility
(define-public (register-facility (name (string-ascii 256)) (location (string-ascii 256)))
  (let
    (
      (new-facility-id (+ (var-get facility-counter) u1))
    )
    (map-set facilities
      { facility-id: new-facility-id }
      {
        owner: tx-sender,
        name: name,
        location: location,
        registered-date: stacks-block-height,
        is-active: true
      }
    )
    (var-set facility-counter new-facility-id)
    (ok new-facility-id)
  )
)

;; Establish baseline emissions
(define-public (establish-baseline
  (facility-id uint)
  (period-start uint)
  (period-end uint)
  (natural-gas uint)
  (fuel-oil uint)
  (electricity uint))
  (let
    (
      (new-baseline-id (+ (var-get baseline-counter) u1))
      (facility-data (unwrap! (map-get? facilities { facility-id: facility-id }) err-not-found))
      (scope1-ng (* natural-gas scope1-natural-gas-factor))
      (scope1-fo (* fuel-oil scope1-fuel-oil-factor))
      (scope1-total (+ scope1-ng scope1-fo))
      ;; Simplified scope 2 calculation (would use actual grid intensity in production)
      (scope2-total (* electricity u500))  ;; Assuming 0.5 kg CO2e/kWh
    )
    ;; Only facility owner can establish baseline
    (asserts! (is-eq tx-sender (get owner facility-data)) err-unauthorized)
    
    ;; Validate period
    (asserts! (< period-start period-end) err-invalid-data)
    (asserts! (<= period-end stacks-block-height) err-future-timestamp)
    
    (map-set baselines
      { baseline-id: new-baseline-id }
      {
        facility-id: facility-id,
        period-start: period-start,
        period-end: period-end,
        scope1-emissions: scope1-total,
        scope2-emissions: scope2-total,
        total-emissions: (+ scope1-total scope2-total),
        natural-gas-consumed: natural-gas,
        fuel-oil-consumed: fuel-oil,
        electricity-consumed: electricity,
        established-by: tx-sender,
        established-date: stacks-block-height
      }
    )
    (var-set baseline-counter new-baseline-id)
    (ok new-baseline-id)
  )
)

;; Report grid carbon intensity
(define-public (report-grid-intensity
  (timestamp uint)
  (intensity uint)
  (region (string-ascii 64)))
  (let
    (
      (new-intensity-id (+ (var-get grid-intensity-counter) u1))
    )
    ;; Only authorized reporter can submit
    (asserts! (is-eq tx-sender (var-get authorized-reporter)) err-unauthorized)
    
    ;; Validate intensity value (should be reasonable)
    (asserts! (and (> intensity u0) (< intensity u2000)) err-invalid-intensity)
    (asserts! (<= timestamp stacks-block-height) err-future-timestamp)
    
    (map-set grid-intensity
      { intensity-id: new-intensity-id }
      {
        timestamp: timestamp,
        intensity: intensity,
        region: region,
        reported-by: tx-sender,
        verified: true
      }
    )
    (var-set grid-intensity-counter new-intensity-id)
    (ok new-intensity-id)
  )
)

;; Calculate emission reduction
(define-public (calculate-reduction
  (facility-id uint)
  (baseline-id uint)
  (period-start uint)
  (period-end uint)
  (current-fuel uint)
  (current-electricity uint)
  (grid-intensity-value uint))
  (let
    (
      (new-reduction-id (+ (var-get reduction-counter) u1))
      (facility-data (unwrap! (map-get? facilities { facility-id: facility-id }) err-not-found))
      (baseline-data (unwrap! (map-get? baselines { baseline-id: baseline-id }) err-not-found))
      ;; Calculate current scope 1 (fuel use)
      (current-scope1 (* current-fuel scope1-natural-gas-factor))
      ;; Calculate scope 1 reduction
      (scope1-reduction (if (> (get scope1-emissions baseline-data) current-scope1)
                            (- (get scope1-emissions baseline-data) current-scope1)
                            u0))
      ;; Calculate current scope 2 with actual grid intensity
      (current-scope2 (* current-electricity grid-intensity-value))
      ;; Calculate scope 2 change (can be negative if electricity increased)
      (scope2-change (if (> (get scope2-emissions baseline-data) current-scope2)
                         (- (get scope2-emissions baseline-data) current-scope2)
                         u0))
      ;; Net reduction
      (net-reduction (if (> scope1-reduction scope2-change)
                         (- scope1-reduction scope2-change)
                         u0))
      (fuel-displaced (if (> (get natural-gas-consumed baseline-data) current-fuel)
                          (- (get natural-gas-consumed baseline-data) current-fuel)
                          u0))
    )
    ;; Only facility owner can calculate
    (asserts! (is-eq tx-sender (get owner facility-data)) err-unauthorized)
    
    ;; Validate baseline belongs to facility
    (asserts! (is-eq facility-id (get facility-id baseline-data)) err-invalid-data)
    
    ;; Validate period
    (asserts! (< period-start period-end) err-invalid-data)
    (asserts! (<= period-end stacks-block-height) err-future-timestamp)
    
    ;; Must have net reduction
    (asserts! (> net-reduction u0) err-negative-reduction)
    
    (map-set emission-reductions
      { reduction-id: new-reduction-id }
      {
        facility-id: facility-id,
        baseline-id: baseline-id,
        period-start: period-start,
        period-end: period-end,
        scope1-reduction: scope1-reduction,
        scope2-reduction: scope2-change,
        net-reduction: net-reduction,
        electricity-consumed: current-electricity,
        fuel-displaced: fuel-displaced,
        calculated-by: tx-sender,
        calculated-date: stacks-block-height,
        verified: false
      }
    )
    (var-set reduction-counter new-reduction-id)
    (ok new-reduction-id)
  )
)

;; Verify emission reduction (authorized reporter only)
(define-public (verify-reduction (reduction-id uint))
  (let
    (
      (reduction-data (unwrap! (map-get? emission-reductions { reduction-id: reduction-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (var-get authorized-reporter)) err-unauthorized)
    
    (map-set emission-reductions
      { reduction-id: reduction-id }
      (merge reduction-data { verified: true })
    )
    (ok true)
  )
)

;; Set authorized reporter (contract owner only)
(define-public (set-authorized-reporter (new-reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set authorized-reporter new-reporter)
    (ok true)
  )
)

;; Deactivate facility
(define-public (deactivate-facility (facility-id uint))
  (let
    (
      (facility-data (unwrap! (map-get? facilities { facility-id: facility-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner facility-data)) err-unauthorized)
    
    (map-set facilities
      { facility-id: facility-id }
      (merge facility-data { is-active: false })
    )
    (ok true)
  )
)

;; title: carbon-accounting
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

