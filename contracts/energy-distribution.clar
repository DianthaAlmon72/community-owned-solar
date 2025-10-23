;; Energy Distribution Contract
;; Manages distribution of solar energy benefits to community members

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-amount (err u203))
(define-constant err-already-claimed (err u204))
(define-constant err-insufficient-balance (err u205))
(define-constant err-distribution-exists (err u206))

;; Data Variables
(define-data-var distribution-counter uint u0)
(define-data-var total-credits-distributed uint u0)
(define-data-var total-revenue-distributed uint u0)

;; Data Maps
;; Distribution periods
(define-map distribution-periods
  { distribution-id: uint }
  {
    installation-id: uint,
    period-start: uint,
    period-end: uint,
    total-energy: uint,  ;; in kWh
    total-credits: uint,  ;; in micro-STX
    total-revenue: uint,
    recs-issued: uint,
    finalized: bool
  }
)

;; Member benefits per distribution
(define-map member-benefits
  { distribution-id: uint, member: principal }
  {
    energy-share: uint,
    credit-amount: uint,
    revenue-share: uint,
    recs-allocated: uint,
    claimed: bool,
    claim-block: uint
  }
)

;; Net metering credits
(define-map net-metering-credits
  { member: principal }
  {
    total-credits: uint,
    credits-used: uint,
    credits-available: uint,
    last-updated: uint
  }
)

;; Renewable Energy Certificates (RECs)
(define-map rec-registry
  { rec-id: uint }
  {
    installation-id: uint,
    energy-amount: uint,
    issue-date: uint,
    owner: principal,
    retired: bool
  }
)

(define-map rec-counter
  { installation-id: uint }
  { counter: uint }
)

;; Excess energy sales records
(define-map energy-sales
  { sale-id: uint }
  {
    distribution-id: uint,
    energy-sold: uint,
    revenue: uint,
    sale-date: uint,
    buyer: (string-ascii 50)
  }
)

(define-data-var sale-counter uint u0)

;; Member claim history
(define-map claim-history
  { member: principal, claim-id: uint }
  {
    distribution-id: uint,
    amount: uint,
    claim-type: (string-ascii 20),
    timestamp: uint
  }
)

;; Read-only functions
(define-read-only (get-distribution (distribution-id uint))
  (ok (map-get? distribution-periods { distribution-id: distribution-id }))
)

(define-read-only (get-member-benefits (distribution-id uint) (member principal))
  (ok (map-get? member-benefits { distribution-id: distribution-id, member: member }))
)

(define-read-only (get-net-metering-credits (member principal))
  (ok (map-get? net-metering-credits { member: member }))
)

(define-read-only (get-available-credits (member principal))
  (let
    (
      (credit-data (default-to 
        { total-credits: u0, credits-used: u0, credits-available: u0, last-updated: u0 }
        (map-get? net-metering-credits { member: member })
      ))
    )
    (ok (get credits-available credit-data))
  )
)

(define-read-only (get-rec (rec-id uint))
  (ok (map-get? rec-registry { rec-id: rec-id }))
)

(define-read-only (get-energy-sale (sale-id uint))
  (ok (map-get? energy-sales { sale-id: sale-id }))
)

(define-read-only (get-total-distributions)
  (ok (var-get distribution-counter))
)

(define-read-only (get-distribution-stats)
  (ok {
    total-credits: (var-get total-credits-distributed),
    total-revenue: (var-get total-revenue-distributed),
    total-distributions: (var-get distribution-counter)
  })
)

;; Public functions
(define-public (create-distribution 
  (installation-id uint) 
  (period-start uint) 
  (period-end uint)
  (total-energy uint)
  (total-credits uint)
)
  (let
    (
      (new-id (+ (var-get distribution-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (< period-start period-end) err-invalid-amount)
    (asserts! (> total-energy u0) err-invalid-amount)
    
    (map-set distribution-periods
      { distribution-id: new-id }
      {
        installation-id: installation-id,
        period-start: period-start,
        period-end: period-end,
        total-energy: total-energy,
        total-credits: total-credits,
        total-revenue: u0,
        recs-issued: u0,
        finalized: false
      }
    )
    
    (var-set distribution-counter new-id)
    (ok new-id)
  )
)

(define-public (allocate-benefits
  (distribution-id uint)
  (member principal)
  (energy-share uint)
  (credit-amount uint)
  (recs uint)
)
  (let
    (
      (distribution (unwrap! (map-get? distribution-periods { distribution-id: distribution-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get finalized distribution)) err-unauthorized)
    
    (map-set member-benefits
      { distribution-id: distribution-id, member: member }
      {
        energy-share: energy-share,
        credit-amount: credit-amount,
        revenue-share: u0,
        recs-allocated: recs,
        claimed: false,
        claim-block: u0
      }
    )
    
    (ok true)
  )
)

(define-public (claim-credits (distribution-id uint))
  (let
    (
      (distribution (unwrap! (map-get? distribution-periods { distribution-id: distribution-id }) err-not-found))
      (benefits (unwrap! (map-get? member-benefits { distribution-id: distribution-id, member: tx-sender }) err-not-found))
      (current-credits (default-to 
        { total-credits: u0, credits-used: u0, credits-available: u0, last-updated: u0 }
        (map-get? net-metering-credits { member: tx-sender })
      ))
    )
    (asserts! (get finalized distribution) err-unauthorized)
    (asserts! (not (get claimed benefits)) err-already-claimed)
    (asserts! (> (get credit-amount benefits) u0) err-invalid-amount)
    
    ;; Update member benefits as claimed
    (map-set member-benefits
      { distribution-id: distribution-id, member: tx-sender }
      (merge benefits { claimed: true, claim-block: stacks-block-height })
    )
    
    ;; Update net metering credits
    (map-set net-metering-credits
      { member: tx-sender }
      {
        total-credits: (+ (get total-credits current-credits) (get credit-amount benefits)),
        credits-used: (get credits-used current-credits),
        credits-available: (+ (get credits-available current-credits) (get credit-amount benefits)),
        last-updated: stacks-block-height
      }
    )
    
    (var-set total-credits-distributed (+ (var-get total-credits-distributed) (get credit-amount benefits)))
    (ok true)
  )
)

(define-public (use-credits (amount uint))
  (let
    (
      (credit-data (unwrap! (map-get? net-metering-credits { member: tx-sender }) err-not-found))
    )
    (asserts! (>= (get credits-available credit-data) amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set net-metering-credits
      { member: tx-sender }
      {
        total-credits: (get total-credits credit-data),
        credits-used: (+ (get credits-used credit-data) amount),
        credits-available: (- (get credits-available credit-data) amount),
        last-updated: stacks-block-height
      }
    )
    
    (ok true)
  )
)

(define-public (issue-rec (installation-id uint) (energy-amount uint) (owner principal))
  (let
    (
      (counter-data (default-to { counter: u0 } (map-get? rec-counter { installation-id: installation-id })))
      (new-rec-id (+ (get counter counter-data) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> energy-amount u0) err-invalid-amount)
    
    (map-set rec-registry
      { rec-id: new-rec-id }
      {
        installation-id: installation-id,
        energy-amount: energy-amount,
        issue-date: stacks-block-height,
        owner: owner,
        retired: false
      }
    )
    
    (map-set rec-counter
      { installation-id: installation-id }
      { counter: new-rec-id }
    )
    
    (ok new-rec-id)
  )
)

(define-public (retire-rec (rec-id uint))
  (let
    (
      (rec (unwrap! (map-get? rec-registry { rec-id: rec-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner rec)) err-unauthorized)
    (asserts! (not (get retired rec)) err-already-claimed)
    
    (map-set rec-registry
      { rec-id: rec-id }
      (merge rec { retired: true })
    )
    
    (ok true)
  )
)

(define-public (record-energy-sale 
  (distribution-id uint) 
  (energy-sold uint) 
  (revenue uint)
  (buyer (string-ascii 50))
)
  (let
    (
      (distribution (unwrap! (map-get? distribution-periods { distribution-id: distribution-id }) err-not-found))
      (new-sale-id (+ (var-get sale-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> energy-sold u0) err-invalid-amount)
    
    (map-set energy-sales
      { sale-id: new-sale-id }
      {
        distribution-id: distribution-id,
        energy-sold: energy-sold,
        revenue: revenue,
        sale-date: stacks-block-height,
        buyer: buyer
      }
    )
    
    ;; Update distribution total revenue
    (map-set distribution-periods
      { distribution-id: distribution-id }
      (merge distribution { total-revenue: (+ (get total-revenue distribution) revenue) })
    )
    
    (var-set sale-counter new-sale-id)
    (var-set total-revenue-distributed (+ (var-get total-revenue-distributed) revenue))
    (ok new-sale-id)
  )
)

(define-public (distribute-revenue (distribution-id uint) (member principal) (amount uint))
  (let
    (
      (distribution (unwrap! (map-get? distribution-periods { distribution-id: distribution-id }) err-not-found))
      (benefits (unwrap! (map-get? member-benefits { distribution-id: distribution-id, member: member }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get finalized distribution) err-unauthorized)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set member-benefits
      { distribution-id: distribution-id, member: member }
      (merge benefits { revenue-share: (+ (get revenue-share benefits) amount) })
    )
    
    (ok true)
  )
)

(define-public (finalize-distribution (distribution-id uint))
  (let
    (
      (distribution (unwrap! (map-get? distribution-periods { distribution-id: distribution-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get finalized distribution)) err-already-claimed)
    
    (map-set distribution-periods
      { distribution-id: distribution-id }
      (merge distribution { finalized: true })
    )
    
    (ok true)
  )
)

;; title: energy-distribution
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

