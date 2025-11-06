(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u600))
(define-constant ERR_SELF_REFERRAL (err u601))
(define-constant ERR_ALREADY_REFERRED (err u602))
(define-constant ERR_REFERRER_NOT_FOUND (err u603))
(define-constant ERR_BONUS_CLAIMED (err u604))

(define-data-var total-referrals uint u0)
(define-data-var total-bonuses-paid uint u0)
(define-data-var base-referral-bonus uint u100)

(define-map referral-links principal {
    referrer: principal,
    joined-block: uint,
    first-donation-completed: bool,
    bonus-claimed: bool
})

(define-map referrer-stats principal {
    total-referrals: uint,
    successful-referrals: uint,
    total-bonus-earned: uint,
    referral-tier: uint,
    conversion-rate: uint
})

(define-public (register-referral (referee principal) (referrer principal))
    (begin
        (asserts! (not (is-eq referee referrer)) ERR_SELF_REFERRAL)
        (asserts! (is-none (map-get? referral-links referee)) ERR_ALREADY_REFERRED)
        (map-set referral-links referee {
            referrer: referrer,
            joined-block: stacks-block-height,
            first-donation-completed: false,
            bonus-claimed: false
        })
        (update-referrer-count referrer)
        (ok true)
    )
)

(define-public (process-referral-bonus (referee principal))
    (match (map-get? referral-links referee)
        referral-info
            (if (get bonus-claimed referral-info)
                ERR_BONUS_CLAIMED
                (let (
                    (referrer (get referrer referral-info))
                    (referrer-tier (get-referrer-tier referrer))
                    (referrer-bonus (* (var-get base-referral-bonus) referrer-tier))
                    (referee-bonus (var-get base-referral-bonus))
                )
                    (map-set referral-links referee 
                        (merge referral-info { 
                            first-donation-completed: true,
                            bonus-claimed: true 
                        }))
                    (update-successful-referral referrer referrer-bonus)
                    (var-set total-referrals (+ (var-get total-referrals) u1))
                    (var-set total-bonuses-paid (+ (var-get total-bonuses-paid) (+ referrer-bonus referee-bonus)))
                    (ok { referrer-bonus: referrer-bonus, referee-bonus: referee-bonus })
                )
            )
        (ok { referrer-bonus: u0, referee-bonus: u0 })
    )
)

(define-private (update-referrer-count (referrer principal))
    (let ((stats (default-to { total-referrals: u0, successful-referrals: u0, total-bonus-earned: u0, referral-tier: u1, conversion-rate: u0 }
                            (map-get? referrer-stats referrer))))
        (map-set referrer-stats referrer 
            (merge stats { total-referrals: (+ (get total-referrals stats) u1) }))
    )
)

(define-private (update-successful-referral (referrer principal) (bonus uint))
    (let ((stats (unwrap-panic (map-get? referrer-stats referrer))))
        (let (
            (new-successful (+ (get successful-referrals stats) u1))
            (new-bonus (+ (get total-bonus-earned stats) bonus))
            (new-tier (calculate-tier new-successful))
            (new-rate (/ (* new-successful u100) (get total-referrals stats)))
        )
            (map-set referrer-stats referrer {
                total-referrals: (get total-referrals stats),
                successful-referrals: new-successful,
                total-bonus-earned: new-bonus,
                referral-tier: new-tier,
                conversion-rate: new-rate
            })
        )
    )
)

(define-private (get-referrer-tier (referrer principal))
    (let ((stats (map-get? referrer-stats referrer)))
        (if (is-some stats)
            (get referral-tier (unwrap-panic stats))
            u1
        )
    )
)

(define-private (calculate-tier (successful-referrals uint))
    (if (>= successful-referrals u50) u5
    (if (>= successful-referrals u25) u4
    (if (>= successful-referrals u10) u3
    (if (>= successful-referrals u5) u2 u1))))
)

(define-read-only (get-referral-info (referee principal))
    (map-get? referral-links referee)
)

(define-read-only (get-referrer-stats (referrer principal))
    (map-get? referrer-stats referrer)
)

(define-read-only (get-system-stats)
    {
        total-referrals: (var-get total-referrals),
        total-bonuses-paid: (var-get total-bonuses-paid),
        base-bonus: (var-get base-referral-bonus)
    }
)
