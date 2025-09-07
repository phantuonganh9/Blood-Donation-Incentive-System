(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u400))
(define-constant ERR_REQUEST_NOT_FOUND (err u401))
(define-constant ERR_REQUEST_EXPIRED (err u402))
(define-constant ERR_INVALID_PRIORITY (err u403))
(define-constant ERR_ALREADY_RESPONDED (err u404))
(define-constant ERR_WRONG_BLOOD_TYPE (err u405))

(define-data-var next-request-id uint u1)
(define-data-var total-active-requests uint u0)

(define-map authorized-facilities principal bool)

(define-map emergency-requests uint {
    facility: principal,
    blood-type: (string-ascii 3),
    units-needed: uint,
    priority: uint,
    bonus-multiplier: uint,
    expiry-block: uint,
    location: (string-ascii 50),
    fulfilled: uint,
    is-active: bool
})

(define-map donor-responses { request-id: uint, donor: principal } {
    response-block: uint,
    committed: bool
})

(define-map facility-stats principal {
    total-requests: uint,
    fulfilled-requests: uint,
    total-units-received: uint
})

(define-public (authorize-facility (facility principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (map-set authorized-facilities facility true)
        (map-set facility-stats facility {
            total-requests: u0,
            fulfilled-requests: u0,
            total-units-received: u0
        })
        (ok true)
    )
)

(define-public (create-emergency-request (blood-type (string-ascii 3)) (units-needed uint) (priority uint) (duration uint) (location (string-ascii 50)))
    (let ((request-id (var-get next-request-id)))
        (asserts! (default-to false (map-get? authorized-facilities tx-sender)) ERR_NOT_AUTHORIZED)
        (asserts! (and (>= priority u1) (<= priority u5)) ERR_INVALID_PRIORITY)
        (map-set emergency-requests request-id {
            facility: tx-sender,
            blood-type: blood-type,
            units-needed: units-needed,
            priority: priority,
            bonus-multiplier: (* priority u50),
            expiry-block: (+ stacks-block-height duration),
            location: location,
            fulfilled: u0,
            is-active: true
        })
        (update-facility-request-stats tx-sender)
        (var-set next-request-id (+ request-id u1))
        (var-set total-active-requests (+ (var-get total-active-requests) u1))
        (ok request-id)
    )
)

(define-public (respond-to-request (request-id uint))
    (let ((request (map-get? emergency-requests request-id)))
        (asserts! (is-some request) ERR_REQUEST_NOT_FOUND)
        (let ((request-data (unwrap! request ERR_REQUEST_NOT_FOUND)))
            (asserts! (get is-active request-data) ERR_REQUEST_EXPIRED)
            (asserts! (< stacks-block-height (get expiry-block request-data)) ERR_REQUEST_EXPIRED)
            (asserts! (is-none (map-get? donor-responses { request-id: request-id, donor: tx-sender })) ERR_ALREADY_RESPONDED)
            (map-set donor-responses { request-id: request-id, donor: tx-sender } {
                response-block: stacks-block-height,
                committed: false
            })
            (ok true)
        )
    )
)

(define-public (fulfill-request (request-id uint) (donor principal))
    (let ((request (map-get? emergency-requests request-id)))
        (asserts! (is-some request) ERR_REQUEST_NOT_FOUND)
        (let ((request-data (unwrap! request ERR_REQUEST_NOT_FOUND)))
            (asserts! (is-eq tx-sender (get facility request-data)) ERR_NOT_AUTHORIZED)
            (asserts! (get is-active request-data) ERR_REQUEST_EXPIRED)
            (let ((response (map-get? donor-responses { request-id: request-id, donor: donor })))
                (asserts! (is-some response) ERR_REQUEST_NOT_FOUND)
                (map-set donor-responses { request-id: request-id, donor: donor }
                    (merge (unwrap-panic response) { committed: true }))
                (let ((new-fulfilled (+ (get fulfilled request-data) u1)))
                    (map-set emergency-requests request-id 
                        (merge request-data { 
                            fulfilled: new-fulfilled,
                            is-active: (< new-fulfilled (get units-needed request-data))
                        }))
                    (if (>= new-fulfilled (get units-needed request-data))
                        (var-set total-active-requests (- (var-get total-active-requests) u1))
                        true)
                    (update-facility-fulfillment-stats (get facility request-data))
                    (ok (get bonus-multiplier request-data))
                )
            )
        )
    )
)

(define-private (update-facility-request-stats (facility principal))
    (let ((stats (default-to { total-requests: u0, fulfilled-requests: u0, total-units-received: u0 }
                            (map-get? facility-stats facility))))
        (map-set facility-stats facility 
            (merge stats { total-requests: (+ (get total-requests stats) u1) }))
    )
)

(define-private (update-facility-fulfillment-stats (facility principal))
    (let ((stats (unwrap-panic (map-get? facility-stats facility))))
        (map-set facility-stats facility 
            (merge stats { 
                fulfilled-requests: (+ (get fulfilled-requests stats) u1),
                total-units-received: (+ (get total-units-received stats) u1)
            }))
    )
)

(define-read-only (get-emergency-request (request-id uint))
    (map-get? emergency-requests request-id)
)

(define-read-only (get-active-requests)
    (map get-emergency-request (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10))
)

(define-read-only (get-donor-response (request-id uint) (donor principal))
    (map-get? donor-responses { request-id: request-id, donor: donor })
)

(define-read-only (get-facility-stats (facility principal))
    (map-get? facility-stats facility)
)

(define-read-only (get-total-active-requests)
    (var-get total-active-requests)
)

(define-private (is-request-active-and-matching (request-id uint) (blood-type (string-ascii 3)))
    (let ((request (map-get? emergency-requests request-id)))
        (if (is-some request)
            (let ((request-data (unwrap-panic request)))
                (and (get is-active request-data)
                     (< stacks-block-height (get expiry-block request-data))
                     (is-eq (get blood-type request-data) blood-type)))
            false)
    )
)