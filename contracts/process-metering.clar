;; Process Metering Contract
;; Tracks and validates industrial process heat measurements
;; Steam, hot water, and fuel flow meters with validation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-reading (err u102))
(define-constant err-meter-exists (err u103))
(define-constant err-meter-not-calibrated (err u104))
(define-constant err-invalid-meter-type (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-future-timestamp (err u107))

;; Meter types
(define-constant meter-type-steam u1)
(define-constant meter-type-hot-water u2)
(define-constant meter-type-fuel u3)

;; Data Variables
(define-data-var meter-counter uint u0)
(define-data-var reading-counter uint u0)
(define-data-var authorized-verifier principal contract-owner)

;; Data Maps

;; Meter registry with calibration details
(define-map meters
  { meter-id: uint }
  {
    owner: principal,
    meter-type: uint,
    location: (string-ascii 256),
    installation-date: uint,
    last-calibration: uint,
    calibration-valid-until: uint,
    is-active: bool,
    total-readings: uint
  }
)

;; Individual meter readings
(define-map meter-readings
  { reading-id: uint }
  {
    meter-id: uint,
    value: uint,
    unit: (string-ascii 32),
    timestamp: uint,
    recorded-by: principal,
    verified: bool,
    verified-by: (optional principal),
    verification-timestamp: (optional uint)
  }
)

;; Meter owner authorization
(define-map meter-operators
  { meter-id: uint, operator: principal }
  { authorized: bool }
)

;; Read-only functions

(define-read-only (get-meter (meter-id uint))
  (map-get? meters { meter-id: meter-id })
)

(define-read-only (get-reading (reading-id uint))
  (map-get? meter-readings { reading-id: reading-id })
)

(define-read-only (get-meter-count)
  (ok (var-get meter-counter))
)

(define-read-only (get-reading-count)
  (ok (var-get reading-counter))
)

(define-read-only (is-meter-calibrated (meter-id uint))
  (match (map-get? meters { meter-id: meter-id })
    meter-data (ok (>= (get calibration-valid-until meter-data) stacks-block-height))
    (err err-not-found)
  )
)

(define-read-only (is-operator-authorized (meter-id uint) (operator principal))
  (match (map-get? meter-operators { meter-id: meter-id, operator: operator })
    auth-data (ok (get authorized auth-data))
    (ok false)
  )
)

(define-read-only (get-authorized-verifier)
  (ok (var-get authorized-verifier))
)

;; Public functions

;; Register a new meter
(define-public (register-meter 
  (meter-type-id uint)
  (location (string-ascii 256))
  (calibration-valid-blocks uint))
  (let
    (
      (new-meter-id (+ (var-get meter-counter) u1))
    )
    ;; Validate meter type
    (asserts! (or (is-eq meter-type-id meter-type-steam)
                  (or (is-eq meter-type-id meter-type-hot-water)
                      (is-eq meter-type-id meter-type-fuel)))
              err-invalid-meter-type)
    
    ;; Store meter data
    (map-set meters
      { meter-id: new-meter-id }
      {
        owner: tx-sender,
        meter-type: meter-type-id,
        location: location,
        installation-date: stacks-block-height,
        last-calibration: stacks-block-height,
        calibration-valid-until: (+ stacks-block-height calibration-valid-blocks),
        is-active: true,
        total-readings: u0
      }
    )
    
    ;; Authorize owner as operator
    (map-set meter-operators
      { meter-id: new-meter-id, operator: tx-sender }
      { authorized: true }
    )
    
    ;; Increment counter
    (var-set meter-counter new-meter-id)
    (ok new-meter-id)
  )
)

;; Record a meter reading
(define-public (record-reading
  (meter-id uint)
  (value uint)
  (unit (string-ascii 32))
  (timestamp uint))
  (let
    (
      (new-reading-id (+ (var-get reading-counter) u1))
      (meter-data (unwrap! (map-get? meters { meter-id: meter-id }) err-not-found))
    )
    ;; Validate meter is active
    (asserts! (get is-active meter-data) err-invalid-reading)
    
    ;; Validate operator authorization
    (asserts! (unwrap! (is-operator-authorized meter-id tx-sender) err-unauthorized)
              err-unauthorized)
    
    ;; Validate meter calibration
    (asserts! (>= (get calibration-valid-until meter-data) stacks-block-height)
              err-meter-not-calibrated)
    
    ;; Validate timestamp is not in future
    (asserts! (<= timestamp stacks-block-height) err-future-timestamp)
    
    ;; Validate reading value
    (asserts! (> value u0) err-invalid-reading)
    
    ;; Store reading
    (map-set meter-readings
      { reading-id: new-reading-id }
      {
        meter-id: meter-id,
        value: value,
        unit: unit,
        timestamp: timestamp,
        recorded-by: tx-sender,
        verified: false,
        verified-by: none,
        verification-timestamp: none
      }
    )
    
    ;; Update meter total readings
    (map-set meters
      { meter-id: meter-id }
      (merge meter-data { total-readings: (+ (get total-readings meter-data) u1) })
    )
    
    ;; Increment counter
    (var-set reading-counter new-reading-id)
    (ok new-reading-id)
  )
)

;; Verify a reading (authorized verifier only)
(define-public (verify-reading (reading-id uint))
  (let
    (
      (reading-data (unwrap! (map-get? meter-readings { reading-id: reading-id }) err-not-found))
    )
    ;; Only authorized verifier can verify
    (asserts! (is-eq tx-sender (var-get authorized-verifier)) err-unauthorized)
    
    ;; Update reading with verification
    (map-set meter-readings
      { reading-id: reading-id }
      (merge reading-data {
        verified: true,
        verified-by: (some tx-sender),
        verification-timestamp: (some stacks-block-height)
      })
    )
    (ok true)
  )
)

;; Recalibrate meter
(define-public (recalibrate-meter (meter-id uint) (valid-blocks uint))
  (let
    (
      (meter-data (unwrap! (map-get? meters { meter-id: meter-id }) err-not-found))
    )
    ;; Only meter owner can recalibrate
    (asserts! (is-eq tx-sender (get owner meter-data)) err-unauthorized)
    
    ;; Update calibration
    (map-set meters
      { meter-id: meter-id }
      (merge meter-data {
        last-calibration: stacks-block-height,
        calibration-valid-until: (+ stacks-block-height valid-blocks)
      })
    )
    (ok true)
  )
)

;; Authorize operator for a meter
(define-public (authorize-operator (meter-id uint) (operator principal))
  (let
    (
      (meter-data (unwrap! (map-get? meters { meter-id: meter-id }) err-not-found))
    )
    ;; Only meter owner can authorize
    (asserts! (is-eq tx-sender (get owner meter-data)) err-unauthorized)
    
    (map-set meter-operators
      { meter-id: meter-id, operator: operator }
      { authorized: true }
    )
    (ok true)
  )
)

;; Revoke operator authorization
(define-public (revoke-operator (meter-id uint) (operator principal))
  (let
    (
      (meter-data (unwrap! (map-get? meters { meter-id: meter-id }) err-not-found))
    )
    ;; Only meter owner can revoke
    (asserts! (is-eq tx-sender (get owner meter-data)) err-unauthorized)
    
    (map-set meter-operators
      { meter-id: meter-id, operator: operator }
      { authorized: false }
    )
    (ok true)
  )
)

;; Deactivate meter
(define-public (deactivate-meter (meter-id uint))
  (let
    (
      (meter-data (unwrap! (map-get? meters { meter-id: meter-id }) err-not-found))
    )
    ;; Only meter owner can deactivate
    (asserts! (is-eq tx-sender (get owner meter-data)) err-unauthorized)
    
    (map-set meters
      { meter-id: meter-id }
      (merge meter-data { is-active: false })
    )
    (ok true)
  )
)

;; Set authorized verifier (contract owner only)
(define-public (set-authorized-verifier (new-verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set authorized-verifier new-verifier)
    (ok true)
  )
)

;; title: process-metering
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

