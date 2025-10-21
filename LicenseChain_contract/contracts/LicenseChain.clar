;; title: LicenseChain
;; version: 1.0.0
;; summary: Software licensing invoice protocol with seat management and upgrade path automation
;; description: A comprehensive smart contract for managing software licenses,
;;              including seat allocation, license upgrades, and invoice tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-seats (err u103))
(define-constant err-insufficient-payment (err u104))
(define-constant err-license-expired (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-invalid-tier (err u107))
(define-constant err-seats-exceeded (err u108))

;; License tier definitions
(define-constant tier-starter u1)
(define-constant tier-professional u2)
(define-constant tier-enterprise u3)

;; Data Variables
(define-data-var license-counter uint u0)
(define-data-var invoice-counter uint u0)

;; License tiers map - defines pricing and features for each tier
(define-map license-tiers
    uint ;; tier-id
    {
        name: (string-ascii 50),
        base-price: uint, ;; price in micro-STX
        price-per-seat: uint,
        max-seats: uint,
        duration-blocks: uint ;; license duration in blocks
    }
)

;; License records - tracks all issued licenses
(define-map licenses
    uint ;; license-id
    {
        customer: principal,
        tier: uint,
        seats-purchased: uint,
        seats-used: uint,
        issued-at: uint,
        expires-at: uint,
        active: bool,
        invoice-id: uint
    }
)

;; Invoice records - tracks all payments
(define-map invoices
    uint ;; invoice-id
    {
        customer: principal,
        license-id: uint,
        amount: uint,
        paid-at: uint,
        is-upgrade: bool,
        previous-license-id: (optional uint)
    }
)

;; Customer licenses - allows quick lookup of licenses by customer
(define-map customer-licenses
    principal ;; customer address
    (list 100 uint) ;; list of license-ids
)

;; Seat assignments - tracks which seats are allocated to specific users
(define-map seat-assignments
    {license-id: uint, seat-index: uint}
    {
        assigned-to: principal,
        assigned-at: uint,
        active: bool
    }
)

;; Initialize default license tiers
(map-set license-tiers tier-starter {
    name: "Starter",
    base-price: u1000000, ;; 1 STX
    price-per-seat: u200000, ;; 0.2 STX per seat
    max-seats: u5,
    duration-blocks: u52560 ;; ~1 year (assuming 10min blocks)
})

(map-set license-tiers tier-professional {
    name: "Professional",
    base-price: u5000000, ;; 5 STX
    price-per-seat: u500000, ;; 0.5 STX per seat
    max-seats: u25,
    duration-blocks: u52560
})

(map-set license-tiers tier-enterprise {
    name: "Enterprise",
    base-price: u20000000, ;; 20 STX
    price-per-seat: u800000, ;; 0.8 STX per seat
    max-seats: u1000,
    duration-blocks: u52560
})

;; Private Functions

(define-private (calculate-license-cost (tier-id uint) (seats uint))
    (let (
        (tier-info (unwrap! (map-get? license-tiers tier-id) u0))
    )
        (+ (get base-price tier-info)
           (* (get price-per-seat tier-info) seats))
    )
)

(define-private (add-license-to-customer (customer principal) (license-id uint))
    (let (
        (current-licenses (default-to (list) (map-get? customer-licenses customer)))
    )
        (map-set customer-licenses customer (unwrap-panic (as-max-len? (append current-licenses license-id) u100)))
    )
)

;; Public Functions

;; Purchase a new license
(define-public (purchase-license (tier-id uint) (seats uint))
    (let (
        (tier-info (unwrap! (map-get? license-tiers tier-id) err-invalid-tier))
        (cost (calculate-license-cost tier-id seats))
        (new-license-id (+ (var-get license-counter) u1))
        (new-invoice-id (+ (var-get invoice-counter) u1))
    )
        ;; Validate seats
        (asserts! (and (> seats u0) (<= seats (get max-seats tier-info))) err-invalid-seats)

        ;; Transfer payment
        (try! (stx-transfer? cost tx-sender contract-owner))

        ;; Create invoice
        (map-set invoices new-invoice-id {
            customer: tx-sender,
            license-id: new-license-id,
            amount: cost,
            paid-at: stacks-block-height,
            is-upgrade: false,
            previous-license-id: none
        })

        ;; Create license
        (map-set licenses new-license-id {
            customer: tx-sender,
            tier: tier-id,
            seats-purchased: seats,
            seats-used: u0,
            issued-at: stacks-block-height,
            expires-at: (+ stacks-block-height (get duration-blocks tier-info)),
            active: true,
            invoice-id: new-invoice-id
        })

        ;; Update counters
        (var-set license-counter new-license-id)
        (var-set invoice-counter new-invoice-id)

        ;; Add to customer's license list
        (add-license-to-customer tx-sender new-license-id)

        (ok new-license-id)
    )
)

;; Upgrade an existing license to a higher tier
(define-public (upgrade-license (license-id uint) (new-tier-id uint) (additional-seats uint))
    (let (
        (license (unwrap! (map-get? licenses license-id) err-not-found))
        (current-tier (get tier license))
        (new-tier-info (unwrap! (map-get? license-tiers new-tier-id) err-invalid-tier))
        (total-seats (+ (get seats-purchased license) additional-seats))
        (upgrade-cost (calculate-license-cost new-tier-id total-seats))
        (new-invoice-id (+ (var-get invoice-counter) u1))
    )
        ;; Validate ownership and upgrade path
        (asserts! (is-eq (get customer license) tx-sender) err-unauthorized)
        (asserts! (get active license) err-license-expired)
        (asserts! (> new-tier-id current-tier) err-invalid-tier)
        (asserts! (<= total-seats (get max-seats new-tier-info)) err-invalid-seats)

        ;; Transfer upgrade payment
        (try! (stx-transfer? upgrade-cost tx-sender contract-owner))

        ;; Create upgrade invoice
        (map-set invoices new-invoice-id {
            customer: tx-sender,
            license-id: license-id,
            amount: upgrade-cost,
            paid-at: stacks-block-height,
            is-upgrade: true,
            previous-license-id: (some license-id)
        })

        ;; Update license with new tier and seats
        (map-set licenses license-id (merge license {
            tier: new-tier-id,
            seats-purchased: total-seats,
            expires-at: (+ stacks-block-height (get duration-blocks new-tier-info)),
            invoice-id: new-invoice-id
        }))

        ;; Update invoice counter
        (var-set invoice-counter new-invoice-id)

        (ok license-id)
    )
)

;; Assign a seat to a user
(define-public (assign-seat (license-id uint) (user principal))
    (let (
        (license (unwrap! (map-get? licenses license-id) err-not-found))
        (current-seats-used (get seats-used license))
    )
        ;; Validate ownership and seat availability
        (asserts! (is-eq (get customer license) tx-sender) err-unauthorized)
        (asserts! (get active license) err-license-expired)
        (asserts! (< stacks-block-height (get expires-at license)) err-license-expired)
        (asserts! (< current-seats-used (get seats-purchased license)) err-seats-exceeded)

        ;; Assign seat
        (map-set seat-assignments
            {license-id: license-id, seat-index: current-seats-used}
            {
                assigned-to: user,
                assigned-at: stacks-block-height,
                active: true
            }
        )

        ;; Update seats used
        (map-set licenses license-id (merge license {
            seats-used: (+ current-seats-used u1)
        }))

        (ok current-seats-used)
    )
)

;; Revoke a seat assignment
(define-public (revoke-seat (license-id uint) (seat-index uint))
    (let (
        (license (unwrap! (map-get? licenses license-id) err-not-found))
        (seat (unwrap! (map-get? seat-assignments {license-id: license-id, seat-index: seat-index}) err-not-found))
    )
        ;; Validate ownership
        (asserts! (is-eq (get customer license) tx-sender) err-unauthorized)

        ;; Deactivate seat
        (map-set seat-assignments
            {license-id: license-id, seat-index: seat-index}
            (merge seat {active: false})
        )

        ;; Decrease seats used
        (map-set licenses license-id (merge license {
            seats-used: (- (get seats-used license) u1)
        }))

        (ok true)
    )
)

;; Renew an existing license
(define-public (renew-license (license-id uint))
    (let (
        (license (unwrap! (map-get? licenses license-id) err-not-found))
        (tier-info (unwrap! (map-get? license-tiers (get tier license)) err-invalid-tier))
        (renewal-cost (calculate-license-cost (get tier license) (get seats-purchased license)))
        (new-invoice-id (+ (var-get invoice-counter) u1))
    )
        ;; Validate ownership
        (asserts! (is-eq (get customer license) tx-sender) err-unauthorized)

        ;; Transfer payment
        (try! (stx-transfer? renewal-cost tx-sender contract-owner))

        ;; Create renewal invoice
        (map-set invoices new-invoice-id {
            customer: tx-sender,
            license-id: license-id,
            amount: renewal-cost,
            paid-at: stacks-block-height,
            is-upgrade: false,
            previous-license-id: (some license-id)
        })

        ;; Extend license
        (map-set licenses license-id (merge license {
            expires-at: (+ (get expires-at license) (get duration-blocks tier-info)),
            active: true,
            invoice-id: new-invoice-id
        }))

        ;; Update invoice counter
        (var-set invoice-counter new-invoice-id)

        (ok license-id)
    )
)

;; Admin function to deactivate a license
(define-public (deactivate-license (license-id uint))
    (let (
        (license (unwrap! (map-get? licenses license-id) err-not-found))
    )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)

        (map-set licenses license-id (merge license {active: false}))

        (ok true)
    )
)

;; Admin function to update tier pricing
(define-public (update-tier-pricing (tier-id uint) (base-price uint) (price-per-seat uint))
    (let (
        (tier-info (unwrap! (map-get? license-tiers tier-id) err-invalid-tier))
    )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)

        (map-set license-tiers tier-id (merge tier-info {
            base-price: base-price,
            price-per-seat: price-per-seat
        }))

        (ok true)
    )
)

;; Read-Only Functions

;; Get license information
(define-read-only (get-license (license-id uint))
    (ok (map-get? licenses license-id))
)

;; Get invoice information
(define-read-only (get-invoice (invoice-id uint))
    (ok (map-get? invoices invoice-id))
)

;; Get tier information
(define-read-only (get-tier-info (tier-id uint))
    (ok (map-get? license-tiers tier-id))
)

;; Get customer's licenses
(define-read-only (get-customer-licenses (customer principal))
    (ok (map-get? customer-licenses customer))
)

;; Get seat assignment
(define-read-only (get-seat-assignment (license-id uint) (seat-index uint))
    (ok (map-get? seat-assignments {license-id: license-id, seat-index: seat-index}))
)

;; Check if license is valid
(define-read-only (is-license-valid (license-id uint))
    (match (map-get? licenses license-id)
        license (ok (and
            (get active license)
            (< stacks-block-height (get expires-at license))
        ))
        (ok false)
    )
)

;; Calculate upgrade cost
(define-read-only (calculate-upgrade-cost (license-id uint) (new-tier-id uint) (additional-seats uint))
    (match (map-get? licenses license-id)
        license (let (
            (total-seats (+ (get seats-purchased license) additional-seats))
        )
            (ok (calculate-license-cost new-tier-id total-seats))
        )
        err-not-found
    )
)

;; Get available seats for a license
(define-read-only (get-available-seats (license-id uint))
    (match (map-get? licenses license-id)
        license (ok (- (get seats-purchased license) (get seats-used license)))
        err-not-found
    )
)

;; Get license counter
(define-read-only (get-license-counter)
    (ok (var-get license-counter))
)

;; Get invoice counter
(define-read-only (get-invoice-counter)
    (ok (var-get invoice-counter))
)
