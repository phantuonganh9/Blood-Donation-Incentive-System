(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u500))
(define-constant ERR_SLOT_NOT_FOUND (err u501))
(define-constant ERR_SLOT_TAKEN (err u502))
(define-constant ERR_APPOINTMENT_NOT_FOUND (err u503))
(define-constant ERR_INVALID_TIME (err u504))
(define-constant ERR_ALREADY_BOOKED (err u505))
(define-constant ERR_TOO_LATE_CANCEL (err u506))

(define-data-var next-slot-id uint u1)
(define-data-var next-appointment-id uint u1)
(define-data-var cancellation-window uint u48)

(define-map authorized-schedulers principal bool)

(define-map time-slots uint {
    facility: principal,
    scheduled-block: uint,
    capacity: uint,
    booked: uint,
    location: (string-ascii 50),
    is-active: bool
})

(define-map appointments uint {
    donor: principal,
    slot-id: uint,
    facility: principal,
    scheduled-block: uint,
    status: (string-ascii 20),
    created-block: uint,
    location: (string-ascii 50)
})

(define-map donor-schedules principal {
    total-scheduled: uint,
    total-completed: uint,
    total-cancelled: uint,
    no-shows: uint,
    reliability-score: uint
})

(define-map facility-schedules principal {
    total-slots-created: uint,
    total-bookings: uint,
    completion-rate: uint
})

(define-public (authorize-scheduler (scheduler principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (map-set authorized-schedulers scheduler true)
        (ok true)
    )
)

(define-public (create-time-slot (scheduled-block uint) (capacity uint) (location (string-ascii 50)))
    (let ((slot-id (var-get next-slot-id)))
        (asserts! (default-to false (map-get? authorized-schedulers tx-sender)) ERR_NOT_AUTHORIZED)
        (asserts! (> scheduled-block stacks-block-height) ERR_INVALID_TIME)
        (map-set time-slots slot-id {
            facility: tx-sender,
            scheduled-block: scheduled-block,
            capacity: capacity,
            booked: u0,
            location: location,
            is-active: true
        })
        (update-facility-slot-stats tx-sender)
        (var-set next-slot-id (+ slot-id u1))
        (ok slot-id)
    )
)

(define-public (book-appointment (slot-id uint))
    (let (
        (slot (map-get? time-slots slot-id))
        (appointment-id (var-get next-appointment-id))
    )
        (asserts! (is-some slot) ERR_SLOT_NOT_FOUND)
        (let ((slot-data (unwrap! slot ERR_SLOT_NOT_FOUND)))
            (asserts! (get is-active slot-data) ERR_SLOT_NOT_FOUND)
            (asserts! (< (get booked slot-data) (get capacity slot-data)) ERR_SLOT_TAKEN)
            (asserts! (> (get scheduled-block slot-data) stacks-block-height) ERR_INVALID_TIME)
            (asserts! (not (has-active-appointment tx-sender)) ERR_ALREADY_BOOKED)
            
            (map-set appointments appointment-id {
                donor: tx-sender,
                slot-id: slot-id,
                facility: (get facility slot-data),
                scheduled-block: (get scheduled-block slot-data),
                status: "scheduled",
                created-block: stacks-block-height,
                location: (get location slot-data)
            })
            
            (map-set time-slots slot-id 
                (merge slot-data { booked: (+ (get booked slot-data) u1) }))
            
            (update-donor-schedule-stats tx-sender true false false)
            (update-facility-booking-stats (get facility slot-data))
            (var-set next-appointment-id (+ appointment-id u1))
            (ok appointment-id)
        )
    )
)

(define-public (cancel-appointment (appointment-id uint))
    (let ((appointment (map-get? appointments appointment-id)))
        (asserts! (is-some appointment) ERR_APPOINTMENT_NOT_FOUND)
        (let ((appt-data (unwrap! appointment ERR_APPOINTMENT_NOT_FOUND)))
            (asserts! (is-eq tx-sender (get donor appt-data)) ERR_NOT_AUTHORIZED)
            (asserts! (is-eq (get status appt-data) "scheduled") ERR_APPOINTMENT_NOT_FOUND)
            (asserts! (>= (- (get scheduled-block appt-data) stacks-block-height) (var-get cancellation-window)) ERR_TOO_LATE_CANCEL)
            
            (map-set appointments appointment-id (merge appt-data { status: "cancelled" }))
            (update-donor-schedule-stats tx-sender false true false)
            (ok true)
        )
    )
)

(define-public (mark-completed (appointment-id uint))
    (let ((appointment (map-get? appointments appointment-id)))
        (asserts! (is-some appointment) ERR_APPOINTMENT_NOT_FOUND)
        (let ((appt-data (unwrap! appointment ERR_APPOINTMENT_NOT_FOUND)))
            (asserts! (is-eq tx-sender (get facility appt-data)) ERR_NOT_AUTHORIZED)
            (map-set appointments appointment-id (merge appt-data { status: "completed" }))
            (update-donor-schedule-stats (get donor appt-data) false false true)
            (ok true)
        )
    )
)

(define-private (has-active-appointment (donor principal))
    (or
        (check-donor-active-appointment donor u1)
        (check-donor-active-appointment donor u2)
        (check-donor-active-appointment donor u3)
        (check-donor-active-appointment donor u4)
        (check-donor-active-appointment donor u5)
    )
)

(define-private (check-donor-active-appointment (donor principal) (id uint))
    (match (map-get? appointments id)
        appointment (and
            (is-eq (get donor appointment) donor)
            (is-eq (get status appointment) "scheduled")
        )
        false
    )
)

(define-private (update-donor-schedule-stats (donor principal) (scheduled bool) (cancelled bool) (completed bool))
    (let ((stats (default-to { total-scheduled: u0, total-completed: u0, total-cancelled: u0, no-shows: u0, reliability-score: u100 }
                            (map-get? donor-schedules donor))))
        (map-set donor-schedules donor {
            total-scheduled: (if scheduled (+ (get total-scheduled stats) u1) (get total-scheduled stats)),
            total-completed: (if completed (+ (get total-completed stats) u1) (get total-completed stats)),
            total-cancelled: (if cancelled (+ (get total-cancelled stats) u1) (get total-cancelled stats)),
            no-shows: (get no-shows stats),
            reliability-score: (calculate-reliability stats scheduled cancelled completed)
        })
    )
)

(define-private (calculate-reliability (stats { total-scheduled: uint, total-completed: uint, total-cancelled: uint, no-shows: uint, reliability-score: uint }) (scheduled bool) (cancelled bool) (completed bool))
    (let ((total (get total-scheduled stats)))
        (if (> total u0)
            (/ (* (get total-completed stats) u100) total)
            u100
        )
    )
)

(define-private (update-facility-slot-stats (facility principal))
    (let ((stats (default-to { total-slots-created: u0, total-bookings: u0, completion-rate: u0 }
                            (map-get? facility-schedules facility))))
        (map-set facility-schedules facility 
            (merge stats { total-slots-created: (+ (get total-slots-created stats) u1) }))
    )
)

(define-private (update-facility-booking-stats (facility principal))
    (let ((stats (unwrap-panic (map-get? facility-schedules facility))))
        (map-set facility-schedules facility 
            (merge stats { total-bookings: (+ (get total-bookings stats) u1) }))
    )
)

(define-read-only (get-time-slot (slot-id uint))
    (map-get? time-slots slot-id)
)

(define-read-only (get-appointment (appointment-id uint))
    (map-get? appointments appointment-id)
)

(define-read-only (get-donor-schedule-stats (donor principal))
    (map-get? donor-schedules donor)
)

(define-read-only (get-facility-schedule-stats (facility principal))
    (map-get? facility-schedules facility)
)

(define-read-only (get-available-slots)
    (map get-time-slot (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10))
)