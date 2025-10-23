;; Solar Ownership Contract
;; Manages fractional ownership of community solar installations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-shares (err u102))
(define-constant err-invalid-percentage (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-amount (err u106))

;; Data Variables
(define-data-var installation-counter uint u0)
(define-data-var total-installations uint u0)

;; Data Maps
;; Installation details
(define-map installations
  { installation-id: uint }
  {
    name: (string-ascii 50),
    capacity: uint,  ;; in watts
    total-shares: uint,
    available-shares: uint,
    installation-cost: uint,
    maintenance-fund: uint,
    total-production: uint,  ;; cumulative energy in kWh
    active: bool
  }
)

;; Owner shares in each installation
(define-map ownership
  { installation-id: uint, owner: principal }
  {
    shares: uint,
    investment: uint,
    maintenance-paid: uint,
    energy-claimed: uint,
    join-block: uint
  }
)

;; Energy production records
(define-map production-records
  { installation-id: uint, record-id: uint }
  {
    energy-produced: uint,  ;; in kWh
    timestamp: uint,
    recorded-by: principal
  }
)

;; Production record counter per installation
(define-map production-counter
  { installation-id: uint }
  { counter: uint }
)

;; Maintenance requests
(define-map maintenance-requests
  { installation-id: uint, request-id: uint }
  {
    cost: uint,
    description: (string-ascii 200),
    completed: bool,
    requested-at: uint
  }
)

;; Read-only functions
(define-read-only (get-installation (installation-id uint))
  (ok (map-get? installations { installation-id: installation-id }))
)

(define-read-only (get-ownership (installation-id uint) (owner principal))
  (ok (map-get? ownership { installation-id: installation-id, owner: owner }))
)

(define-read-only (get-ownership-percentage (installation-id uint) (owner principal))
  (let
    (
      (installation (unwrap! (map-get? installations { installation-id: installation-id }) err-not-found))
      (owner-data (unwrap! (map-get? ownership { installation-id: installation-id, owner: owner }) err-not-found))
    )
    (ok (/ (* (get shares owner-data) u10000) (get total-shares installation)))
  )
)

(define-read-only (get-total-installations)
  (ok (var-get total-installations))
)

(define-read-only (get-production-record (installation-id uint) (record-id uint))
  (ok (map-get? production-records { installation-id: installation-id, record-id: record-id }))
)

(define-read-only (calculate-owner-energy (installation-id uint) (owner principal))
  (let
    (
      (installation (unwrap! (map-get? installations { installation-id: installation-id }) err-not-found))
      (owner-data (unwrap! (map-get? ownership { installation-id: installation-id, owner: owner }) err-not-found))
      (ownership-pct (/ (* (get shares owner-data) u10000) (get total-shares installation)))
    )
    (ok (/ (* (get total-production installation) ownership-pct) u10000))
  )
)

;; Public functions
(define-public (create-installation (name (string-ascii 50)) (capacity uint) (total-shares uint) (cost uint))
  (let
    (
      (new-id (+ (var-get installation-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> total-shares u0) err-invalid-amount)
    (asserts! (> capacity u0) err-invalid-amount)
    
    (map-set installations
      { installation-id: new-id }
      {
        name: name,
        capacity: capacity,
        total-shares: total-shares,
        available-shares: total-shares,
        installation-cost: cost,
        maintenance-fund: u0,
        total-production: u0,
        active: true
      }
    )
    
    (var-set installation-counter new-id)
    (var-set total-installations (+ (var-get total-installations) u1))
    (ok new-id)
  )
)

(define-public (purchase-shares (installation-id uint) (shares uint) (payment uint))
  (let
    (
      (installation (unwrap! (map-get? installations { installation-id: installation-id }) err-not-found))
      (existing-ownership (map-get? ownership { installation-id: installation-id, owner: tx-sender }))
    )
    (asserts! (get active installation) err-unauthorized)
    (asserts! (>= (get available-shares installation) shares) err-insufficient-shares)
    (asserts! (> shares u0) err-invalid-amount)
    
    (match existing-ownership
      existing-data
      ;; Update existing ownership
      (map-set ownership
        { installation-id: installation-id, owner: tx-sender }
        {
          shares: (+ (get shares existing-data) shares),
          investment: (+ (get investment existing-data) payment),
          maintenance-paid: (get maintenance-paid existing-data),
          energy-claimed: (get energy-claimed existing-data),
          join-block: (get join-block existing-data)
        }
      )
      ;; Create new ownership record
      (map-set ownership
        { installation-id: installation-id, owner: tx-sender }
        {
          shares: shares,
          investment: payment,
          maintenance-paid: u0,
          energy-claimed: u0,
          join-block: stacks-block-height
        }
      )
    )
    
    (map-set installations
      { installation-id: installation-id }
      (merge installation { available-shares: (- (get available-shares installation) shares) })
    )
    
    (ok true)
  )
)

(define-public (transfer-shares (installation-id uint) (recipient principal) (shares uint))
  (let
    (
      (sender-ownership (unwrap! (map-get? ownership { installation-id: installation-id, owner: tx-sender }) err-not-found))
      (recipient-ownership (map-get? ownership { installation-id: installation-id, owner: recipient }))
    )
    (asserts! (>= (get shares sender-ownership) shares) err-insufficient-shares)
    (asserts! (> shares u0) err-invalid-amount)
    
    ;; Update sender ownership
    (map-set ownership
      { installation-id: installation-id, owner: tx-sender }
      (merge sender-ownership { shares: (- (get shares sender-ownership) shares) })
    )
    
    ;; Update or create recipient ownership
    (match recipient-ownership
      existing-data
      (map-set ownership
        { installation-id: installation-id, owner: recipient }
        (merge existing-data { shares: (+ (get shares existing-data) shares) })
      )
      (map-set ownership
        { installation-id: installation-id, owner: recipient }
        {
          shares: shares,
          investment: u0,
          maintenance-paid: u0,
          energy-claimed: u0,
          join-block: stacks-block-height
        }
      )
    )
    
    (ok true)
  )
)

(define-public (record-energy-production (installation-id uint) (energy uint))
  (let
    (
      (installation (unwrap! (map-get? installations { installation-id: installation-id }) err-not-found))
      (counter-data (default-to { counter: u0 } (map-get? production-counter { installation-id: installation-id })))
      (new-record-id (+ (get counter counter-data) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get active installation) err-unauthorized)
    (asserts! (> energy u0) err-invalid-amount)
    
    ;; Record production
    (map-set production-records
      { installation-id: installation-id, record-id: new-record-id }
      {
        energy-produced: energy,
        timestamp: stacks-block-height,
        recorded-by: tx-sender
      }
    )
    
    ;; Update counter
    (map-set production-counter
      { installation-id: installation-id }
      { counter: new-record-id }
    )
    
    ;; Update total production
    (map-set installations
      { installation-id: installation-id }
      (merge installation { total-production: (+ (get total-production installation) energy) })
    )
    
    (ok new-record-id)
  )
)

(define-public (contribute-maintenance (installation-id uint) (amount uint))
  (let
    (
      (installation (unwrap! (map-get? installations { installation-id: installation-id }) err-not-found))
      (owner-data (unwrap! (map-get? ownership { installation-id: installation-id, owner: tx-sender }) err-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Update maintenance fund
    (map-set installations
      { installation-id: installation-id }
      (merge installation { maintenance-fund: (+ (get maintenance-fund installation) amount) })
    )
    
    ;; Update owner's maintenance contribution
    (map-set ownership
      { installation-id: installation-id, owner: tx-sender }
      (merge owner-data { maintenance-paid: (+ (get maintenance-paid owner-data) amount) })
    )
    
    (ok true)
  )
)

(define-public (toggle-installation-status (installation-id uint))
  (let
    (
      (installation (unwrap! (map-get? installations { installation-id: installation-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set installations
      { installation-id: installation-id }
      (merge installation { active: (not (get active installation)) })
    )
    
    (ok true)
  )
)

;; title: solar-ownership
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

