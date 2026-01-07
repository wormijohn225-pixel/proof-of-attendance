;; Proof-of-Attendance Protocol
;; On-chain verifiable event attendance system

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u100))
(define-constant err-event-not-found (err u101))
(define-constant err-event-inactive (err u102))
(define-constant err-already-checked-in (err u103))
(define-constant err-capacity-reached (err u104))
(define-constant err-invalid-event-data (err u105))
(define-constant err-event-already-exists (err u106))
(define-constant err-not-event-organizer (err u107))
(define-constant err-invalid-status (err u108))
(define-constant err-check-in-window-closed (err u109))

;; Event status types
(define-constant status-active u1)
(define-constant status-paused u2)
(define-constant status-completed u3)
(define-constant status-cancelled u4)

;; Data Variables
(define-data-var event-nonce uint u0)
(define-data-var total-attendances uint u0)
(define-data-var platform-fee uint u0)

;; Event structure containing all event metadata
(define-map events
  { event-id: uint }
  {
    organizer: principal,
    event-name: (string-ascii 100),
    event-location: (string-ascii 100),
    event-date: uint,
    check-in-start: uint,
    check-in-end: uint,
    max-capacity: uint,
    current-attendance: uint,
    status: uint,
    created-at: uint,
    metadata-uri: (optional (string-ascii 200))
  }
)

;; Attendance records for proof verification
(define-map attendance-records
  { event-id: uint, attendee: principal }
  {
    check-in-time: uint,
    check-in-block: uint,
    attestation-hash: (buff 32)
  }
)

;; User attendance history tracking
(define-map user-attendance-count
  { attendee: principal }
  { total-events: uint }
)

;; Event attendance list for queries
(define-map event-attendees
  { event-id: uint, index: uint }
  { attendee: principal }
)

;; Organizer event management
(define-map organizer-events
  { organizer: principal, event-index: uint }
  { event-id: uint }
)

(define-map organizer-event-count
  { organizer: principal }
  { count: uint }
)

;; Private helper functions

;; Generate attestation hash for attendance proof
(define-private (generate-attestation-hash (event-id uint) (attendee principal) (timestamp uint))
  (keccak256 (concat
    (concat
      (unwrap-panic (to-consensus-buff? event-id))
      (unwrap-panic (to-consensus-buff? attendee))
    )
    (unwrap-panic (to-consensus-buff? timestamp))
  ))
)

;; Validate event exists
(define-private (event-exists (event-id uint))
  (is-some (map-get? events { event-id: event-id }))
)

;; Validate event is active
(define-private (is-event-active (event-id uint))
  (match (map-get? events { event-id: event-id })
    event-data (is-eq (get status event-data) status-active)
    false
  )
)

;; Check if within check-in window
(define-private (is-within-check-in-window (event-id uint))
  (match (map-get? events { event-id: event-id })
    event-data
      (let
        (
          (current-time stacks-block-height)
          (start-time (get check-in-start event-data))
          (end-time (get check-in-end event-data))
        )
        (and (>= current-time start-time) (<= current-time end-time))
      )
    false
  )
)

;; Validate organizer permission
(define-private (is-organizer (event-id uint) (caller principal))
  (match (map-get? events { event-id: event-id })
    event-data (is-eq (get organizer event-data) caller)
    false
  )
)

;; Public functions

;; Create a new event
(define-public (create-event
    (event-name (string-ascii 100))
    (event-location (string-ascii 100))
    (event-date uint)
    (check-in-start uint)
    (check-in-end uint)
    (max-capacity uint)
    (metadata-uri (optional (string-ascii 200)))
  )
  (let
    (
      (new-event-id (+ (var-get event-nonce) u1))
      (organizer-addr tx-sender)
      (current-block stacks-block-height)
    )
    ;; Validation checks
    (asserts! (> (len event-name) u0) err-invalid-event-data)
    (asserts! (> (len event-location) u0) err-invalid-event-data)
    (asserts! (> event-date current-block) err-invalid-event-data)
    (asserts! (< check-in-start check-in-end) err-invalid-event-data)
    (asserts! (> max-capacity u0) err-invalid-event-data)

    ;; Store event data
    (map-set events
      { event-id: new-event-id }
      {
        organizer: organizer-addr,
        event-name: event-name,
        event-location: event-location,
        event-date: event-date,
        check-in-start: check-in-start,
        check-in-end: check-in-end,
        max-capacity: max-capacity,
        current-attendance: u0,
        status: status-active,
        created-at: current-block,
        metadata-uri: metadata-uri
      }
    )

    ;; Update organizer tracking
    (let
      (
        (org-count (default-to { count: u0 } (map-get? organizer-event-count { organizer: organizer-addr })))
        (new-count (+ (get count org-count) u1))
      )
      (map-set organizer-event-count { organizer: organizer-addr } { count: new-count })
      (map-set organizer-events { organizer: organizer-addr, event-index: new-count } { event-id: new-event-id })
    )

    ;; Update event nonce
    (var-set event-nonce new-event-id)
    (ok new-event-id)
  )
)

;; Record attendance check-in
(define-public (check-in-attendee (event-id uint) (attendee principal))
  (let
    (
      (event-data (unwrap! (map-get? events { event-id: event-id }) err-event-not-found))
      (current-time stacks-block-height)
      (attestation (generate-attestation-hash event-id attendee current-time))
    )
    ;; Validate permissions and conditions
    (asserts! (is-eq tx-sender (get organizer event-data)) err-not-event-organizer)
    (asserts! (is-eq (get status event-data) status-active) err-event-inactive)
    (asserts! (is-within-check-in-window event-id) err-check-in-window-closed)
    (asserts! (is-none (map-get? attendance-records { event-id: event-id, attendee: attendee })) err-already-checked-in)
    (asserts! (< (get current-attendance event-data) (get max-capacity event-data)) err-capacity-reached)

    ;; Record attendance
    (map-set attendance-records
      { event-id: event-id, attendee: attendee }
      {
        check-in-time: current-time,
        check-in-block: current-time,
        attestation-hash: attestation
      }
    )

    ;; Update event attendance count
    (map-set events
      { event-id: event-id }
      (merge event-data { current-attendance: (+ (get current-attendance event-data) u1) })
    )

    ;; Store in event attendees list
    (map-set event-attendees
      { event-id: event-id, index: (get current-attendance event-data) }
      { attendee: attendee }
    )

    ;; Update user attendance count
    (let
      (
        (user-count (default-to { total-events: u0 } (map-get? user-attendance-count { attendee: attendee })))
      )
      (map-set user-attendance-count
        { attendee: attendee }
        { total-events: (+ (get total-events user-count) u1) }
      )
    )

    ;; Update global counter
    (var-set total-attendances (+ (var-get total-attendances) u1))
    (ok true)
  )
)

;; Update event status
(define-public (update-event-status (event-id uint) (new-status uint))
  (let
    (
      (event-data (unwrap! (map-get? events { event-id: event-id }) err-event-not-found))
    )
    ;; Validate organizer
    (asserts! (is-eq tx-sender (get organizer event-data)) err-not-event-organizer)
    ;; Validate status value
    (asserts! (or (is-eq new-status status-active)
                  (or (is-eq new-status status-paused)
                      (or (is-eq new-status status-completed)
                          (is-eq new-status status-cancelled))))
              err-invalid-status)

    ;; Update status
    (map-set events
      { event-id: event-id }
      (merge event-data { status: new-status })
    )
    (ok true)
  )
)

;; Read-only functions

;; Get event details
(define-read-only (get-event-details (event-id uint))
  (ok (unwrap! (map-get? events { event-id: event-id }) err-event-not-found))
)

;; Verify attendance
(define-read-only (verify-attendance (event-id uint) (attendee principal))
  (ok (map-get? attendance-records { event-id: event-id, attendee: attendee }))
)

;; Get attendance record
(define-read-only (get-attendance-record (event-id uint) (attendee principal))
  (ok (unwrap! (map-get? attendance-records { event-id: event-id, attendee: attendee }) err-event-not-found))
)

;; Get user total attendance count
(define-read-only (get-user-attendance-count (attendee principal))
  (ok (default-to { total-events: u0 } (map-get? user-attendance-count { attendee: attendee })))
)

;; Get event attendee by index
(define-read-only (get-event-attendee (event-id uint) (index uint))
  (ok (map-get? event-attendees { event-id: event-id, index: index }))
)

;; Get organizer event by index
(define-read-only (get-organizer-event (organizer principal) (event-index uint))
  (ok (map-get? organizer-events { organizer: organizer, event-index: event-index }))
)

;; Get organizer event count
(define-read-only (get-organizer-event-count (organizer principal))
  (ok (default-to { count: u0 } (map-get? organizer-event-count { organizer: organizer })))
)

;; Get current event nonce
(define-read-only (get-event-nonce)
  (ok (var-get event-nonce))
)

;; Get total platform attendances
(define-read-only (get-total-attendances)
  (ok (var-get total-attendances))
)

;; Get platform fee
(define-read-only (get-platform-fee)
  (ok (var-get platform-fee))
)

;; Check if user attended event
(define-read-only (has-attended (event-id uint) (attendee principal))
  (ok (is-some (map-get? attendance-records { event-id: event-id, attendee: attendee })))
)

;; Get event capacity info
(define-read-only (get-event-capacity-info (event-id uint))
  (match (map-get? events { event-id: event-id })
    event-data
      (ok {
        current: (get current-attendance event-data),
        maximum: (get max-capacity event-data),
        remaining: (- (get max-capacity event-data) (get current-attendance event-data)),
        is-full: (is-eq (get current-attendance event-data) (get max-capacity event-data))
      })
    err-event-not-found
  )
)

;; title: event-attendance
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

