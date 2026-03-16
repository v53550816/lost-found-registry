;; Lost & Found Registry Smart Contract
;; A decentralized system for registering lost items and verifying ownership

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-claim (err u105))
(define-constant err-claim-period-expired (err u106))
(define-constant err-insufficient-reward (err u107))
(define-constant err-invalid-parameters (err u108))
(define-constant err-item-already-claimed (err u109))
(define-constant err-verification-failed (err u110))

;; Item status constants
(define-constant status-lost u1)
(define-constant status-found u2)
(define-constant status-claimed u3)
(define-constant status-verified u4)
(define-constant status-disputed u5)
(define-constant status-resolved u6)

;; Configuration constants
(define-constant min-claim-period u144) ;; approximately 1 day in blocks
(define-constant max-claim-period u12960) ;; approximately 90 days in blocks
(define-constant platform-fee-percentage u5) ;; 5% platform fee

;; Data variables
(define-data-var item-id-nonce uint u0)
(define-data-var claim-id-nonce uint u0)
(define-data-var total-items-registered uint u0)
(define-data-var total-items-returned uint u0)
(define-data-var total-rewards-distributed uint u0)

;; Data maps
(define-map lost-items
    uint
    {
        owner: principal,
        category: (string-ascii 50),
        description-hash: (buff 32),
        location-lost: (string-ascii 100),
        date-lost: uint,
        reward-amount: uint,
        status: uint,
        registered-at: uint
    }
)

(define-map found-items
    uint
    {
        finder: principal,
        category: (string-ascii 50),
        description-hash: (buff 32),
        location-found: (string-ascii 100),
        date-found: uint,
        status: uint,
        registered-at: uint,
        linked-lost-item: (optional uint)
    }
)

(define-map claims
    uint
    {
        claimant: principal,
        lost-item-id: uint,
        found-item-id: uint,
        proof-hash: (buff 32),
        description-match: (string-ascii 200),
        submitted-at: uint,
        status: uint,
        verifier: (optional principal),
        verified-at: (optional uint)
    }
)

(define-map user-stats
    principal
    {
        items-lost: uint,
        items-found: uint,
        successful-claims: uint,
        failed-claims: uint,
        reputation-score: uint
    }
)

(define-map item-history
    uint
    {
        lost-item-id: uint,
        events: (list 10 {event-type: (string-ascii 20), timestamp: uint, actor: principal})
    }
)

;; Private functions

(define-private (increment-item-id)
    (let ((current-id (var-get item-id-nonce)))
        (var-set item-id-nonce (+ current-id u1))
        current-id
    )
)

(define-private (increment-claim-id)
    (let ((current-id (var-get claim-id-nonce)))
        (var-set claim-id-nonce (+ current-id u1))
        current-id
    )
)

(define-private (calculate-reward-after-fee (amount uint))
    (let ((fee (/ (* amount platform-fee-percentage) u100)))
        (- amount fee)
    )
)

(define-private (is-valid-status (status uint))
    (or 
        (is-eq status status-lost)
        (or (is-eq status status-found)
        (or (is-eq status status-claimed)
        (or (is-eq status status-verified)
        (or (is-eq status status-disputed)
            (is-eq status status-resolved)))))
    )
)

(define-private (update-user-lost-stats (user principal))
    (let ((stats (default-to 
            {items-lost: u0, items-found: u0, successful-claims: u0, failed-claims: u0, reputation-score: u0}
            (map-get? user-stats user))))
        (map-set user-stats user
            (merge stats {items-lost: (+ (get items-lost stats) u1)})
        )
    )
)

(define-private (update-user-found-stats (user principal))
    (let ((stats (default-to 
            {items-lost: u0, items-found: u0, successful-claims: u0, failed-claims: u0, reputation-score: u0}
            (map-get? user-stats user))))
        (map-set user-stats user
            (merge stats {items-found: (+ (get items-found stats) u1)})
        )
    )
)

(define-private (update-successful-claim-stats (user principal))
    (let ((stats (default-to 
            {items-lost: u0, items-found: u0, successful-claims: u0, failed-claims: u0, reputation-score: u0}
            (map-get? user-stats user))))
        (map-set user-stats user
            (merge stats {
                successful-claims: (+ (get successful-claims stats) u1),
                reputation-score: (+ (get reputation-score stats) u10)
            })
        )
    )
)

;; Public functions

(define-public (register-lost-item 
    (category (string-ascii 50))
    (description-hash (buff 32))
    (location-lost (string-ascii 100))
    (reward-amount uint))
    (let ((item-id (increment-item-id)))
        (asserts! (> (len category) u0) err-invalid-parameters)
        (asserts! (> (len location-lost) u0) err-invalid-parameters)
        (map-set lost-items item-id {
            owner: tx-sender,
            category: category,
            description-hash: description-hash,
            location-lost: location-lost,
            date-lost: stacks-block-height,
            reward-amount: reward-amount,
            status: status-lost,
            registered-at: stacks-block-height
        })
        (update-user-lost-stats tx-sender)
        (var-set total-items-registered (+ (var-get total-items-registered) u1))
        (ok item-id)
    )
)

(define-public (register-found-item
    (category (string-ascii 50))
    (description-hash (buff 32))
    (location-found (string-ascii 100)))
    (let ((item-id (increment-item-id)))
        (asserts! (> (len category) u0) err-invalid-parameters)
        (asserts! (> (len location-found) u0) err-invalid-parameters)
        (map-set found-items item-id {
            finder: tx-sender,
            category: category,
            description-hash: description-hash,
            location-found: location-found,
            date-found: stacks-block-height,
            status: status-found,
            registered-at: stacks-block-height,
            linked-lost-item: none
        })
        (update-user-found-stats tx-sender)
        (ok item-id)
    )
)

(define-public (submit-claim
    (lost-item-id uint)
    (found-item-id uint)
    (proof-hash (buff 32))
    (description-match (string-ascii 200)))
    (let (
        (claim-id (increment-claim-id))
        (lost-item (unwrap! (map-get? lost-items lost-item-id) err-not-found))
        (found-item (unwrap! (map-get? found-items found-item-id) err-not-found))
    )
        (asserts! (is-eq (get owner lost-item) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status lost-item) status-lost) err-invalid-status)
        (asserts! (is-eq (get status found-item) status-found) err-invalid-status)
        (asserts! (> (len description-match) u0) err-invalid-parameters)
        
        (map-set claims claim-id {
            claimant: tx-sender,
            lost-item-id: lost-item-id,
            found-item-id: found-item-id,
            proof-hash: proof-hash,
            description-match: description-match,
            submitted-at: stacks-block-height,
            status: status-claimed,
            verifier: none,
            verified-at: none
        })
        
        (map-set lost-items lost-item-id
            (merge lost-item {status: status-claimed})
        )
        
        (map-set found-items found-item-id
            (merge found-item {status: status-claimed, linked-lost-item: (some lost-item-id)})
        )
        
        (ok claim-id)
    )
)

(define-public (verify-claim (claim-id uint) (approved bool))
    (let (
        (claim (unwrap! (map-get? claims claim-id) err-not-found))
        (lost-item (unwrap! (map-get? lost-items (get lost-item-id claim)) err-not-found))
        (found-item (unwrap! (map-get? found-items (get found-item-id claim)) err-not-found))
    )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status claim) status-claimed) err-invalid-status)
        
        (if approved
            (begin
                (map-set claims claim-id
                    (merge claim {
                        status: status-verified,
                        verifier: (some tx-sender),
                        verified-at: (some stacks-block-height)
                    })
                )
                (map-set lost-items (get lost-item-id claim)
                    (merge lost-item {status: status-verified})
                )
                (map-set found-items (get found-item-id claim)
                    (merge found-item {status: status-verified})
                )
                (update-successful-claim-stats (get claimant claim))
                (var-set total-items-returned (+ (var-get total-items-returned) u1))
                (ok true)
            )
            (begin
                (map-set claims claim-id
                    (merge claim {status: status-disputed})
                )
                (map-set lost-items (get lost-item-id claim)
                    (merge lost-item {status: status-lost})
                )
                (map-set found-items (get found-item-id claim)
                    (merge found-item {status: status-found, linked-lost-item: none})
                )
                (ok false)
            )
        )
    )
)

(define-public (update-item-status (item-id uint) (new-status uint) (is-lost-item bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-valid-status new-status) err-invalid-status)
        
        (if is-lost-item
            (let ((item (unwrap! (map-get? lost-items item-id) err-not-found)))
                (map-set lost-items item-id
                    (merge item {status: new-status})
                )
                (ok true)
            )
            (let ((item (unwrap! (map-get? found-items item-id) err-not-found)))
                (map-set found-items item-id
                    (merge item {status: new-status})
                )
                (ok true)
            )
        )
    )
)

(define-public (dispute-claim (claim-id uint) (reason (string-ascii 200)))
    (let ((claim (unwrap! (map-get? claims claim-id) err-not-found)))
        (asserts! (is-eq (get status claim) status-verified) err-invalid-status)
        (asserts! (> (len reason) u0) err-invalid-parameters)
        
        (map-set claims claim-id
            (merge claim {status: status-disputed})
        )
        (ok true)
    )
)

;; Read-only functions

(define-read-only (get-lost-item (item-id uint))
    (ok (map-get? lost-items item-id))
)

(define-read-only (get-found-item (item-id uint))
    (ok (map-get? found-items item-id))
)

(define-read-only (get-claim (claim-id uint))
    (ok (map-get? claims claim-id))
)

(define-read-only (get-user-stats (user principal))
    (ok (map-get? user-stats user))
)

(define-read-only (get-total-items-registered)
    (ok (var-get total-items-registered))
)

(define-read-only (get-total-items-returned)
    (ok (var-get total-items-returned))
)

(define-read-only (get-total-rewards-distributed)
    (ok (var-get total-rewards-distributed))
)

(define-read-only (calculate-platform-fee (amount uint))
    (ok (/ (* amount platform-fee-percentage) u100))
)

(define-read-only (get-contract-info)
    (ok {
        total-items: (var-get total-items-registered),
        items-returned: (var-get total-items-returned),
        rewards-distributed: (var-get total-rewards-distributed),
        platform-fee: platform-fee-percentage
    })
)

