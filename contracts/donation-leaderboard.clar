(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u200))
(define-constant ERR_CHALLENGE_NOT_FOUND (err u201))
(define-constant ERR_CHALLENGE_ENDED (err u202))
(define-constant ERR_ALREADY_JOINED (err u203))
(define-constant ERR_NOT_PARTICIPANT (err u204))

(define-data-var next-challenge-id uint u1)
(define-data-var leaderboard-size uint u10)

(define-map leaderboard-entries uint {
    donor: principal,
    total-donations: uint,
    reputation-score: uint,
    last-updated: uint
})

(define-map donor-rankings principal {
    current-rank: uint,
    best-rank: uint,
    rank-changes: uint
})

(define-map active-challenges uint {
    title: (string-ascii 50),
    description: (string-ascii 200),
    start-block: uint,
    end-block: uint,
    target-donations: uint,
    reward-multiplier: uint,
    participants: uint,
    is-active: bool
})

(define-map challenge-participants { challenge-id: uint, participant: principal } {
    donations-made: uint,
    joined-block: uint,
    completed: bool
})

(define-map challenge-leaderboard { challenge-id: uint, rank: uint } principal)

(define-public (create-challenge (title (string-ascii 50)) (description (string-ascii 200)) (duration uint) (target-donations uint) (reward-multiplier uint))
    (let ((challenge-id (var-get next-challenge-id)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (map-set active-challenges challenge-id {
            title: title,
            description: description,
            start-block: stacks-block-height,
            end-block: (+ stacks-block-height duration),
            target-donations: target-donations,
            reward-multiplier: reward-multiplier,
            participants: u0,
            is-active: true
        })
        (var-set next-challenge-id (+ challenge-id u1))
        (ok challenge-id)
    )
)

(define-public (join-challenge (challenge-id uint))
    (let ((challenge (map-get? active-challenges challenge-id)))
        (asserts! (is-some challenge) ERR_CHALLENGE_NOT_FOUND)
        (let ((challenge-data (unwrap! challenge ERR_CHALLENGE_NOT_FOUND)))
            (asserts! (get is-active challenge-data) ERR_CHALLENGE_ENDED)
            (asserts! (< stacks-block-height (get end-block challenge-data)) ERR_CHALLENGE_ENDED)
            (asserts! (is-none (map-get? challenge-participants { challenge-id: challenge-id, participant: tx-sender })) ERR_ALREADY_JOINED)
            
            (map-set challenge-participants { challenge-id: challenge-id, participant: tx-sender } {
                donations-made: u0,
                joined-block: stacks-block-height,
                completed: false
            })
            
            (map-set active-challenges challenge-id 
                (merge challenge-data { participants: (+ (get participants challenge-data) u1) }))
            (ok true)
        )
    )
)

(define-public (update-leaderboard (donor principal) (donations uint) (reputation uint))
    (let ((entry-rank (find-leaderboard-position donations reputation)))
        (if (< entry-rank (var-get leaderboard-size))
            (begin
                (map-set leaderboard-entries entry-rank {
                    donor: donor,
                    total-donations: donations,
                    reputation-score: reputation,
                    last-updated: stacks-block-height
                })
                (update-donor-ranking donor entry-rank)
                (ok true)
            )
            (ok false)
        )
    )
)

(define-public (record-challenge-donation (challenge-id uint) (participant principal))
    (let (
        (participant-data (map-get? challenge-participants { challenge-id: challenge-id, participant: participant }))
        (challenge-data (map-get? active-challenges challenge-id))
    )
        (asserts! (is-some participant-data) ERR_NOT_PARTICIPANT)
        (asserts! (is-some challenge-data) ERR_CHALLENGE_NOT_FOUND)
        
        (let (
            (current-data (unwrap! participant-data ERR_NOT_PARTICIPANT))
            (challenge-info (unwrap! challenge-data ERR_CHALLENGE_NOT_FOUND))
        )
            (asserts! (get is-active challenge-info) ERR_CHALLENGE_ENDED)
            (asserts! (< stacks-block-height (get end-block challenge-info)) ERR_CHALLENGE_ENDED)
            
            (let ((new-donations (+ (get donations-made current-data) u1)))
                (map-set challenge-participants { challenge-id: challenge-id, participant: participant } 
                    (merge current-data { 
                        donations-made: new-donations,
                        completed: (>= new-donations (get target-donations challenge-info))
                    }))
                (ok true)
            )
        )
    )
)

(define-private (find-leaderboard-position (donations uint) (reputation uint))
    (let ((score (+ (* donations u100) reputation)))
        (fold check-leaderboard-position (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9) score)
    )
)

(define-private (check-leaderboard-position (rank uint) (score uint))
    (let ((entry (map-get? leaderboard-entries rank)))
        (if (is-some entry)
            (let ((entry-data (unwrap-panic entry)))
                (let ((entry-score (+ (* (get total-donations entry-data) u100) (get reputation-score entry-data))))
                    (if (> score entry-score) rank (+ rank u1))
                )
            )
            rank
        )
    )
)

(define-private (update-donor-ranking (donor principal) (new-rank uint))
    (let ((current-ranking (map-get? donor-rankings donor)))
        (if (is-some current-ranking)
            (let ((ranking-data (unwrap-panic current-ranking)))
                (map-set donor-rankings donor {
                    current-rank: new-rank,
                    best-rank: (if (< new-rank (get best-rank ranking-data)) new-rank (get best-rank ranking-data)),
                    rank-changes: (+ (get rank-changes ranking-data) u1)
                })
            )
            (map-set donor-rankings donor {
                current-rank: new-rank,
                best-rank: new-rank,
                rank-changes: u1
            })
        )
    )
)

(define-read-only (get-leaderboard)
    (map get-leaderboard-entry (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9))
)

(define-read-only (get-leaderboard-entry (rank uint))
    (map-get? leaderboard-entries rank)
)

(define-read-only (get-donor-ranking (donor principal))
    (map-get? donor-rankings donor)
)

(define-read-only (get-challenge-info (challenge-id uint))
    (map-get? active-challenges challenge-id)
)

(define-read-only (get-challenge-participant (challenge-id uint) (participant principal))
    (map-get? challenge-participants { challenge-id: challenge-id, participant: participant })
)

(define-read-only (get-active-challenges)
    (filter is-challenge-active (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9))
)

(define-read-only (is-challenge-active (challenge-id uint))
    (let ((challenge (map-get? active-challenges challenge-id)))
        (if (is-some challenge)
            (let ((challenge-data (unwrap-panic challenge)))
                (and (get is-active challenge-data) (< stacks-block-height (get end-block challenge-data)))
            )
            false
        )
    )
)
