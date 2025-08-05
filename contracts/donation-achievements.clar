(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u300))
(define-constant ERR_ACHIEVEMENT_EXISTS (err u301))
(define-constant ERR_INVALID_THRESHOLD (err u302))

(define-data-var total-achievements uint u0)
(define-data-var next-achievement-id uint u1)

(define-map achievement-definitions uint {
    name: (string-ascii 30),
    description: (string-ascii 100),
    threshold: uint,
    bonus-reward: uint,
    rarity-tier: uint
})

(define-map donor-achievements { donor: principal, achievement-id: uint } {
    unlocked-block: uint,
    bonus-claimed: bool
})

(define-map donor-achievement-stats principal {
    total-unlocked: uint,
    total-bonus-earned: uint,
    highest-tier: uint
})

(define-public (initialize-achievements)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (try! (create-achievement "First Drop" "Complete your first donation" u1 u50 u1))
        (try! (create-achievement "Regular Donor" "Complete 5 donations" u5 u200 u2))
        (try! (create-achievement "Dedicated Donor" "Complete 10 donations" u10 u500 u3))
        (try! (create-achievement "Hero Donor" "Complete 25 donations" u25 u1500 u4))
        (try! (create-achievement "Legendary Donor" "Complete 50 donations" u50 u4000 u5))
        (try! (create-achievement "Master Donor" "Complete 100 donations" u100 u10000 u6))
        (ok true)
    )
)

(define-public (create-achievement (name (string-ascii 30)) (description (string-ascii 100)) (threshold uint) (bonus-reward uint) (rarity-tier uint))
    (let ((achievement-id (var-get next-achievement-id)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (> threshold u0) ERR_INVALID_THRESHOLD)
        (map-set achievement-definitions achievement-id {
            name: name,
            description: description,
            threshold: threshold,
            bonus-reward: bonus-reward,
            rarity-tier: rarity-tier
        })
        (var-set next-achievement-id (+ achievement-id u1))
        (var-set total-achievements (+ (var-get total-achievements) u1))
        (ok achievement-id)
    )
)

(define-public (check-and-unlock-achievements (donor principal) (total-donations uint))
    (ok (and
        (check-single-achievement donor u1 total-donations)
        (check-single-achievement donor u2 total-donations)
        (check-single-achievement donor u3 total-donations)
        (check-single-achievement donor u4 total-donations)
        (check-single-achievement donor u5 total-donations)
        (check-single-achievement donor u6 total-donations)
    ))
)

(define-private (check-single-achievement (donor principal) (achievement-id uint) (total-donations uint))
    (let (
        (achievement (map-get? achievement-definitions achievement-id))
        (already-unlocked (map-get? donor-achievements { donor: donor, achievement-id: achievement-id }))
    )
        (if (and (is-some achievement) (is-none already-unlocked))
            (let ((achievement-data (unwrap-panic achievement)))
                (if (>= total-donations (get threshold achievement-data))
                    (unlock-achievement donor achievement-id achievement-data)
                    true
                )
            )
            true
        )
    )
)

(define-private (unlock-achievement (donor principal) (achievement-id uint) (achievement-data { name: (string-ascii 30), description: (string-ascii 100), threshold: uint, bonus-reward: uint, rarity-tier: uint }))
    (let ((current-stats (default-to { total-unlocked: u0, total-bonus-earned: u0, highest-tier: u0 } 
                                    (map-get? donor-achievement-stats donor))))
        (map-set donor-achievements { donor: donor, achievement-id: achievement-id } {
            unlocked-block: stacks-block-height,
            bonus-claimed: false
        })
        (map-set donor-achievement-stats donor {
            total-unlocked: (+ (get total-unlocked current-stats) u1),
            total-bonus-earned: (get total-bonus-earned current-stats),
            highest-tier: (if (> (get rarity-tier achievement-data) (get highest-tier current-stats)) 
                             (get rarity-tier achievement-data) 
                             (get highest-tier current-stats))
        })
        true
    )
)

(define-read-only (get-achievement-definition (achievement-id uint))
    (map-get? achievement-definitions achievement-id)
)

(define-read-only (is-achievement-unlocked (donor principal) (achievement-id uint))
    (is-some (map-get? donor-achievements { donor: donor, achievement-id: achievement-id }))
)

(define-read-only (get-donor-achievement-stats (donor principal))
    (map-get? donor-achievement-stats donor)
)

(define-read-only (get-all-achievements)
    (map get-achievement-definition (list u1 u2 u3 u4 u5 u6))
)

(define-read-only (get-donor-unlocked-count (donor principal))
    (+ 
        (if (is-achievement-unlocked donor u1) u1 u0)
        (+ (if (is-achievement-unlocked donor u2) u1 u0)
        (+ (if (is-achievement-unlocked donor u3) u1 u0)
        (+ (if (is-achievement-unlocked donor u4) u1 u0)
        (+ (if (is-achievement-unlocked donor u5) u1 u0)
           (if (is-achievement-unlocked donor u6) u1 u0)))))
)
)