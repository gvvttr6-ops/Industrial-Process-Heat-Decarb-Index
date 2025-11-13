;; Credit Issuance Contract
;; Minting verified decarb credits per tCO2e reduced
;; Prevents double-counting and maintains credit registry

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-invalid-amount (err u302))
(define-constant err-unauthorized (err u303))
(define-constant err-already-issued (err u304))
(define-constant err-not-verified (err u305))
(define-constant err-insufficient-balance (err u306))
(define-constant err-transfer-failed (err u307))
(define-constant err-invalid-recipient (err u308))
(define-constant err-credit-retired (err u309))

;; Credit precision: 1 credit = 1000 kg CO2e = 1 tCO2e
(define-constant kg-per-credit u1000)

;; Data Variables
(define-data-var credit-counter uint u0)
(define-data-var total-credits-issued uint u0)
(define-data-var total-credits-retired uint u0)
(define-data-var authorized-issuer principal contract-owner)

;; Data Maps

;; Credit registry
(define-map credits
  { credit-id: uint }
  {
    reduction-id: uint,
    amount: uint,              ;; Number of credits (tCO2e)
    kg-co2e-reduced: uint,     ;; Actual kg CO2e reduced
    issued-to: principal,
    issued-date: uint,
    issued-by: principal,
    vintage: uint,             ;; Block height of emission reduction
    is-retired: bool,
    retired-date: (optional uint),
    retired-by: (optional principal),
    serial-number: (string-ascii 64)
  }
)

;; Credit balances per owner
(define-map credit-balances
  { owner: principal }
  { balance: uint }
)

;; Credit ownership tracking
(define-map credit-ownership
  { credit-id: uint }
  { current-owner: principal }
)

;; Reduction ID to Credit ID mapping (prevents double-issuance)
(define-map reduction-to-credit
  { reduction-id: uint }
  { credit-id: uint, issued: bool }
)

;; Transfer history
(define-map transfer-history
  { transfer-id: uint }
  {
    credit-id: uint,
    from: principal,
    to: principal,
    amount: uint,
    timestamp: uint
  }
)

(define-data-var transfer-counter uint u0)

;; Read-only functions

(define-read-only (get-credit (credit-id uint))
  (map-get? credits { credit-id: credit-id })
)

(define-read-only (get-credit-owner (credit-id uint))
  (map-get? credit-ownership { credit-id: credit-id })
)

(define-read-only (get-balance (owner principal))
  (default-to { balance: u0 }
    (map-get? credit-balances { owner: owner }))
)

(define-read-only (get-total-issued)
  (ok (var-get total-credits-issued))
)

(define-read-only (get-total-retired)
  (ok (var-get total-credits-retired))
)

(define-read-only (is-reduction-issued (reduction-id uint))
  (match (map-get? reduction-to-credit { reduction-id: reduction-id })
    mapping (ok (get issued mapping))
    (ok false)
  )
)

(define-read-only (get-credit-count)
  (ok (var-get credit-counter))
)

;; Private functions

(define-private (add-to-balance (owner principal) (amount uint))
  (let
    (
      (current-balance (get balance (get-balance owner)))
      (new-balance (+ current-balance amount))
    )
    (map-set credit-balances
      { owner: owner }
      { balance: new-balance }
    )
    (ok new-balance)
  )
)

(define-private (subtract-from-balance (owner principal) (amount uint))
  (let
    (
      (current-balance (get balance (get-balance owner)))
    )
    (asserts! (>= current-balance amount) err-insufficient-balance)
    (map-set credit-balances
      { owner: owner }
      { balance: (- current-balance amount) }
    )
    (ok true)
  )
)

(define-private (generate-serial (credit-id uint) (vintage uint))
  ;; Simple serial number format: DCI-[credit-id]-[vintage]
  ;; In production, would use more sophisticated format
  "DCI-SERIAL"
)

;; Public functions

;; Issue credits for verified emission reduction
(define-public (issue-credits
  (reduction-id uint)
  (kg-co2e-reduced uint)
  (vintage uint)
  (recipient principal))
  (let
    (
      (new-credit-id (+ (var-get credit-counter) u1))
      (credit-amount (/ kg-co2e-reduced kg-per-credit))
      (serial (generate-serial new-credit-id vintage))
    )
    ;; Only authorized issuer can issue credits
    (asserts! (is-eq tx-sender (var-get authorized-issuer)) err-unauthorized)
    
    ;; Validate amount
    (asserts! (> kg-co2e-reduced u0) err-invalid-amount)
    (asserts! (> credit-amount u0) err-invalid-amount)
    
    ;; Validate recipient
    (asserts! (not (is-eq recipient contract-owner)) err-invalid-recipient)
    
    ;; Check if credits already issued for this reduction
    (asserts! (not (unwrap! (is-reduction-issued reduction-id) err-already-issued))
              err-already-issued)
    
    ;; Create credit
    (map-set credits
      { credit-id: new-credit-id }
      {
        reduction-id: reduction-id,
        amount: credit-amount,
        kg-co2e-reduced: kg-co2e-reduced,
        issued-to: recipient,
        issued-date: stacks-block-height,
        issued-by: tx-sender,
        vintage: vintage,
        is-retired: false,
        retired-date: none,
        retired-by: none,
        serial-number: serial
      }
    )
    
    ;; Set ownership
    (map-set credit-ownership
      { credit-id: new-credit-id }
      { current-owner: recipient }
    )
    
    ;; Mark reduction as issued
    (map-set reduction-to-credit
      { reduction-id: reduction-id }
      { credit-id: new-credit-id, issued: true }
    )
    
    ;; Update recipient balance
    (unwrap! (add-to-balance recipient credit-amount) err-transfer-failed)
    
    ;; Update counters
    (var-set credit-counter new-credit-id)
    (var-set total-credits-issued (+ (var-get total-credits-issued) credit-amount))
    
    (ok new-credit-id)
  )
)

;; Transfer credits to another owner
(define-public (transfer-credits (credit-id uint) (recipient principal) (amount uint))
  (let
    (
      (credit-data (unwrap! (map-get? credits { credit-id: credit-id }) err-not-found))
      (ownership (unwrap! (map-get? credit-ownership { credit-id: credit-id }) err-not-found))
      (new-transfer-id (+ (var-get transfer-counter) u1))
    )
    ;; Must be current owner
    (asserts! (is-eq tx-sender (get current-owner ownership)) err-unauthorized)
    
    ;; Cannot transfer retired credits
    (asserts! (not (get is-retired credit-data)) err-credit-retired)
    
    ;; Validate amount
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount (get amount credit-data)) err-invalid-amount)
    
    ;; Update balances
    (unwrap! (subtract-from-balance tx-sender amount) err-insufficient-balance)
    (unwrap! (add-to-balance recipient amount) err-transfer-failed)
    
    ;; If transferring all, update ownership
    (if (is-eq amount (get amount credit-data))
      (map-set credit-ownership
        { credit-id: credit-id }
        { current-owner: recipient }
      )
      true
    )
    
    ;; Record transfer
    (map-set transfer-history
      { transfer-id: new-transfer-id }
      {
        credit-id: credit-id,
        from: tx-sender,
        to: recipient,
        amount: amount,
        timestamp: stacks-block-height
      }
    )
    
    (var-set transfer-counter new-transfer-id)
    (ok true)
  )
)

;; Retire credits (permanently remove from circulation)
(define-public (retire-credits (credit-id uint) (amount uint))
  (let
    (
      (credit-data (unwrap! (map-get? credits { credit-id: credit-id }) err-not-found))
      (ownership (unwrap! (map-get? credit-ownership { credit-id: credit-id }) err-not-found))
    )
    ;; Must be current owner
    (asserts! (is-eq tx-sender (get current-owner ownership)) err-unauthorized)
    
    ;; Cannot retire already retired credits
    (asserts! (not (get is-retired credit-data)) err-credit-retired)
    
    ;; Validate amount
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount (get amount credit-data)) err-invalid-amount)
    
    ;; Update balance
    (unwrap! (subtract-from-balance tx-sender amount) err-insufficient-balance)
    
    ;; If retiring all, mark as retired
    (if (is-eq amount (get amount credit-data))
      (map-set credits
        { credit-id: credit-id }
        (merge credit-data {
          is-retired: true,
          retired-date: (some stacks-block-height),
          retired-by: (some tx-sender)
        })
      )
      true
    )
    
    ;; Update retired counter
    (var-set total-credits-retired (+ (var-get total-credits-retired) amount))
    
    (ok true)
  )
)

;; Set authorized issuer (contract owner only)
(define-public (set-authorized-issuer (new-issuer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set authorized-issuer new-issuer)
    (ok true)
  )
)

;; Get transfer history
(define-read-only (get-transfer (transfer-id uint))
  (map-get? transfer-history { transfer-id: transfer-id })
)

;; title: credit-issuance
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

