(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_ALREADY_EXISTS (err u101))
(define-constant ERR_NOT_FOUND (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_COOLDOWN_ACTIVE (err u105))
(define-constant ERR_INVALID_DONOR (err u106))

(define-fungible-token reputation-token)

(define-non-fungible-token donation-certificate uint)

(define-data-var next-certificate-id uint u1)
(define-data-var total-donations uint u0)
(define-data-var donation-cooldown uint u144)

(define-map authorized-verifiers principal bool)

(define-map donor-profiles principal {
    total-donations: uint,
    reputation-score: uint,
    last-donation-block: uint,
    donation-streak: uint,
    blood-type: (string-ascii 3),
    is-active: bool
})

(define-map donation-records uint {
    donor: principal,
    verifier: principal,
    donation-date: uint,
    blood-type: (string-ascii 3),
    location: (string-ascii 50),
    volume: uint,
    bonus-multiplier: uint
})

(define-map verifier-stats principal {
    total-verifications: uint,
    reputation: uint,
    is-authorized: bool
})

(define-public (initialize-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (map-set authorized-verifiers CONTRACT_OWNER true)
        (map-set verifier-stats CONTRACT_OWNER {
            total-verifications: u0,
            reputation: u100,
            is-authorized: true
        })
        (ok true)
    )
)

(define-public (register-donor (blood-type (string-ascii 3)))
    (let ((existing-profile (map-get? donor-profiles tx-sender)))
        (asserts! (is-none existing-profile) ERR_ALREADY_EXISTS)
        (map-set donor-profiles tx-sender {
            total-donations: u0,
            reputation-score: u0,
            last-donation-block: u0,
            donation-streak: u0,
            blood-type: blood-type,
            is-active: true
        })
        (ok true)
    )
)

(define-public (add-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (is-none (map-get? authorized-verifiers verifier)) ERR_ALREADY_EXISTS)
        (map-set authorized-verifiers verifier true)
        (map-set verifier-stats verifier {
            total-verifications: u0,
            reputation: u50,
            is-authorized: true
        })
        (ok true)
    )
)

(define-public (verify-donation (donor principal) (blood-type (string-ascii 3)) (location (string-ascii 50)) (volume uint))
    (let (
        (verifier-authorized (default-to false (map-get? authorized-verifiers tx-sender)))
        (donor-profile (map-get? donor-profiles donor))
        (current-block stacks-block-height)
        (certificate-id (var-get next-certificate-id))
    )
        (asserts! verifier-authorized ERR_NOT_AUTHORIZED)
        (asserts! (is-some donor-profile) ERR_NOT_FOUND)
        (asserts! (> volume u0) ERR_INVALID_AMOUNT)
        
        (let ((profile (unwrap! donor-profile ERR_NOT_FOUND)))
            (asserts! (>= (- current-block (get last-donation-block profile)) (var-get donation-cooldown)) ERR_COOLDOWN_ACTIVE)
            
            (let (
                (bonus-multiplier (calculate-bonus-multiplier donor blood-type volume))
                (reputation-reward (* volume bonus-multiplier))
                (new-streak (if (<= (- current-block (get last-donation-block profile)) u1008) 
                               (+ (get donation-streak profile) u1) 
                               u1))
            )
                (try! (ft-mint? reputation-token reputation-reward donor))
                (try! (nft-mint? donation-certificate certificate-id donor))
                
                (map-set donation-records certificate-id {
                    donor: donor,
                    verifier: tx-sender,
                    donation-date: current-block,
                    blood-type: blood-type,
                    location: location,
                    volume: volume,
                    bonus-multiplier: bonus-multiplier
                })
                
                (map-set donor-profiles donor {
                    total-donations: (+ (get total-donations profile) u1),
                    reputation-score: (+ (get reputation-score profile) reputation-reward),
                    last-donation-block: current-block,
                    donation-streak: new-streak,
                    blood-type: (get blood-type profile),
                    is-active: true
                })
                
                (update-verifier-stats tx-sender)
                (var-set next-certificate-id (+ certificate-id u1))
                (var-set total-donations (+ (var-get total-donations) u1))
                
                (ok certificate-id)
            )
        )
    )
)

(define-public (transfer-reputation (amount uint) (recipient principal))
    (let ((sender-balance (ft-get-balance reputation-token tx-sender)))
        (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_BALANCE)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (try! (ft-transfer? reputation-token amount tx-sender recipient))
        (ok true)
    )
)

(define-public (redeem-rewards (amount uint))
    (let ((sender-balance (ft-get-balance reputation-token tx-sender)))
        (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_BALANCE)
        (asserts! (>= amount u100) ERR_INVALID_AMOUNT)
        (try! (ft-burn? reputation-token amount tx-sender))
        (ok true)
    )
)

(define-public (update-donation-cooldown (new-cooldown uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (var-set donation-cooldown new-cooldown)
        (ok true)
    )
)

(define-public (deactivate-donor (donor principal))
    (let ((profile (map-get? donor-profiles donor)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (is-some profile) ERR_NOT_FOUND)
        (let ((current-profile (unwrap! profile ERR_NOT_FOUND)))
            (map-set donor-profiles donor (merge current-profile { is-active: false }))
            (ok true)
        )
    )
)

(define-private (calculate-bonus-multiplier (donor principal) (blood-type (string-ascii 3)) (volume uint))
    (let (
        (profile (unwrap! (map-get? donor-profiles donor) u1))
        (streak-bonus (if (>= (get donation-streak profile) u5) u2 u1))
        (rare-blood-bonus (if (or (is-eq blood-type "AB-") (is-eq blood-type "O-")) u2 u1))
        (volume-bonus (if (>= volume u450) u2 u1))
    )
        (* streak-bonus (* rare-blood-bonus volume-bonus))
    )
)

(define-private (update-verifier-stats (verifier principal))
    (let ((stats (default-to { total-verifications: u0, reputation: u50, is-authorized: true } 
                             (map-get? verifier-stats verifier))))
        (map-set verifier-stats verifier {
            total-verifications: (+ (get total-verifications stats) u1),
            reputation: (+ (get reputation stats) u1),
            is-authorized: (get is-authorized stats)
        })
    )
)

(define-read-only (get-donor-profile (donor principal))
    (map-get? donor-profiles donor)
)

(define-read-only (get-donation-record (certificate-id uint))
    (map-get? donation-records certificate-id)
)

(define-read-only (get-verifier-stats (verifier principal))
    (map-get? verifier-stats verifier)
)

(define-read-only (get-reputation-balance (account principal))
    (ft-get-balance reputation-token account)
)

(define-read-only (get-total-supply)
    (ft-get-supply reputation-token)
)

(define-read-only (get-contract-stats)
    {
        total-donations: (var-get total-donations),
        next-certificate-id: (var-get next-certificate-id),
        donation-cooldown: (var-get donation-cooldown)
    }
)

(define-read-only (is-authorized-verifier (verifier principal))
    (default-to false (map-get? authorized-verifiers verifier))
)

(define-read-only (get-certificate-owner (certificate-id uint))
    (nft-get-owner? donation-certificate certificate-id)
)

(define-read-only (can-donate (donor principal))
    (let ((profile (map-get? donor-profiles donor)))
        (if (is-some profile)
            (let ((donor-data (unwrap! profile false)))
                (and 
                    (get is-active donor-data)
                    (>= (- stacks-block-height (get last-donation-block donor-data)) (var-get donation-cooldown))
                )
            )
            false
        )
    )
)
