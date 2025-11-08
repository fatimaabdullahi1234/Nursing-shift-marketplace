;; Nursing Shift Marketplace Coordinator
;; A comprehensive smart contract for connecting nurses with healthcare facilities for temporary shift coverage

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-invalid-date (err u106))
(define-constant err-not-qualified (err u107))
(define-constant err-shift-filled (err u108))

;; Nurse status constants
(define-constant nurse-active u1)
(define-constant nurse-inactive u2)
(define-constant nurse-suspended u3)

;; Shift status constants
(define-constant shift-open u1)
(define-constant shift-filled u2)
(define-constant shift-completed u3)
(define-constant shift-cancelled u4)

;; Assignment status constants
(define-constant assignment-pending u1)
(define-constant assignment-confirmed u2)
(define-constant assignment-completed u3)
(define-constant assignment-cancelled u4)

;; Payment status constants
(define-constant payment-pending u1)
(define-constant payment-escrowed u2)
(define-constant payment-released u3)
(define-constant payment-disputed u4)

;; Data Variables
(define-data-var nurse-nonce uint u0)
(define-data-var facility-nonce uint u0)
(define-data-var shift-nonce uint u0)
(define-data-var assignment-nonce uint u0)
(define-data-var credential-nonce uint u0)

;; Nurse Profiles
(define-map nurses
    { nurse-id: uint }
    {
        name: (string-ascii 100),
        license-number: (string-ascii 50),
        license-state: (string-ascii 2),
        specializations: (string-ascii 200),
        contact: (string-ascii 200),
        status: uint,
        rating: uint,
        total-shifts: uint,
        registered-by: principal,
        registration-date: uint
    }
)

;; Healthcare Facilities
(define-map facilities
    { facility-id: uint }
    {
        facility-name: (string-ascii 200),
        facility-type: (string-ascii 100),
        location: (string-ascii 200),
        units: (string-ascii 300),
        contact: (string-ascii 200),
        rating: uint,
        registered-by: principal,
        registration-date: uint,
        active: bool
    }
)

;; Shift Listings
(define-map shifts
    { shift-id: uint }
    {
        facility-id: uint,
        unit: (string-ascii 100),
        shift-date: uint,
        start-time: uint,
        duration: uint,
        required-qualifications: (string-ascii 300),
        pay-rate: uint,
        status: uint,
        posted-by: principal,
        posted-date: uint
    }
)

;; Shift Assignments
(define-map assignments
    { assignment-id: uint }
    {
        shift-id: uint,
        nurse-id: uint,
        status: uint,
        confirmed-date: uint,
        clock-in-time: uint,
        clock-out-time: uint,
        payment-status: uint,
        payment-amount: uint,
        assigned-by: principal
    }
)

;; Nurse Credentials
(define-map credentials
    { credential-id: uint }
    {
        nurse-id: uint,
        credential-type: (string-ascii 100),
        issue-date: uint,
        expiration-date: uint,
        issuing-authority: (string-ascii 200),
        verified: bool,
        verification-date: uint
    }
)

;; Nurse Availability
(define-map nurse-availability
    { nurse-id: uint, date: uint }
    { available: bool, preferences: (string-ascii 200) }
)

;; Shift Applications
(define-map shift-applications
    { shift-id: uint, nurse-id: uint }
    { application-date: uint, status: uint, notes: (string-ascii 300) }
)

;; Payment Escrow
(define-map payment-escrow
    { assignment-id: uint }
    { amount: uint, escrowed-by: principal, escrow-date: uint, released: bool }
)

;; Performance Reviews
(define-map performance-reviews
    { assignment-id: uint }
    {
        reviewer: principal,
        rating: uint,
        comments: (string-ascii 500),
        review-date: uint
    }
)

;; Read-only functions

;; Get nurse profile
(define-read-only (get-nurse (nurse-id uint))
    (map-get? nurses { nurse-id: nurse-id })
)

;; Get facility details
(define-read-only (get-facility (facility-id uint))
    (map-get? facilities { facility-id: facility-id })
)

;; Get shift details
(define-read-only (get-shift (shift-id uint))
    (map-get? shifts { shift-id: shift-id })
)

;; Get assignment details
(define-read-only (get-assignment (assignment-id uint))
    (map-get? assignments { assignment-id: assignment-id })
)

;; Get credential details
(define-read-only (get-credential (credential-id uint))
    (map-get? credentials { credential-id: credential-id })
)

;; Check nurse availability
(define-read-only (check-availability (nurse-id uint) (date uint))
    (default-to
        { available: false, preferences: "" }
        (map-get? nurse-availability { nurse-id: nurse-id, date: date })
    )
)

;; Get shift application
(define-read-only (get-shift-application (shift-id uint) (nurse-id uint))
    (map-get? shift-applications { shift-id: shift-id, nurse-id: nurse-id })
)

;; Get nurse count
(define-read-only (get-nurse-count)
    (ok (var-get nurse-nonce))
)

;; Get shift count
(define-read-only (get-shift-count)
    (ok (var-get shift-nonce))
)

;; Check if credential is valid
(define-read-only (is-credential-valid (credential-id uint))
    (match (get-credential credential-id)
        credential-data
            (ok (and 
                (get verified credential-data)
                (> (get expiration-date credential-data) block-height)
            ))
        (err err-not-found)
    )
)

;; Public functions

;; Register nurse
(define-public (register-nurse
    (name (string-ascii 100))
    (license-number (string-ascii 50))
    (license-state (string-ascii 2))
    (specializations (string-ascii 200))
    (contact (string-ascii 200)))
    (let
        (
            (new-nurse-id (+ (var-get nurse-nonce) u1))
        )
        (map-set nurses
            { nurse-id: new-nurse-id }
            {
                name: name,
                license-number: license-number,
                license-state: license-state,
                specializations: specializations,
                contact: contact,
                status: nurse-active,
                rating: u0,
                total-shifts: u0,
                registered-by: tx-sender,
                registration-date: block-height
            }
        )
        (var-set nurse-nonce new-nurse-id)
        (ok new-nurse-id)
    )
)

;; Register healthcare facility
(define-public (register-facility
    (facility-name (string-ascii 200))
    (facility-type (string-ascii 100))
    (location (string-ascii 200))
    (units (string-ascii 300))
    (contact (string-ascii 200)))
    (let
        (
            (new-facility-id (+ (var-get facility-nonce) u1))
        )
        (map-set facilities
            { facility-id: new-facility-id }
            {
                facility-name: facility-name,
                facility-type: facility-type,
                location: location,
                units: units,
                contact: contact,
                rating: u0,
                registered-by: tx-sender,
                registration-date: block-height,
                active: true
            }
        )
        (var-set facility-nonce new-facility-id)
        (ok new-facility-id)
    )
)

;; Post open shift
(define-public (post-shift
    (facility-id uint)
    (unit (string-ascii 100))
    (shift-date uint)
    (start-time uint)
    (duration uint)
    (required-qualifications (string-ascii 300))
    (pay-rate uint))
    (let
        (
            (facility-data (unwrap! (get-facility facility-id) err-not-found))
            (new-shift-id (+ (var-get shift-nonce) u1))
        )
        (asserts! (is-eq (get registered-by facility-data) tx-sender) err-unauthorized)
        (asserts! (get active facility-data) err-unauthorized)
        (asserts! (>= shift-date block-height) err-invalid-date)
        (asserts! (> duration u0) err-invalid-date)
        (asserts! (> pay-rate u0) err-insufficient-funds)
        (map-set shifts
            { shift-id: new-shift-id }
            {
                facility-id: facility-id,
                unit: unit,
                shift-date: shift-date,
                start-time: start-time,
                duration: duration,
                required-qualifications: required-qualifications,
                pay-rate: pay-rate,
                status: shift-open,
                posted-by: tx-sender,
                posted-date: block-height
            }
        )
        (var-set shift-nonce new-shift-id)
        (ok new-shift-id)
    )
)

;; Apply for shift
(define-public (apply-for-shift
    (shift-id uint)
    (nurse-id uint)
    (notes (string-ascii 300)))
    (let
        (
            (shift-data (unwrap! (get-shift shift-id) err-not-found))
            (nurse-data (unwrap! (get-nurse nurse-id) err-not-found))
        )
        (asserts! (is-eq (get registered-by nurse-data) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status nurse-data) nurse-active) err-unauthorized)
        (asserts! (is-eq (get status shift-data) shift-open) err-shift-filled)
        (map-set shift-applications
            { shift-id: shift-id, nurse-id: nurse-id }
            {
                application-date: block-height,
                status: assignment-pending,
                notes: notes
            }
        )
        (ok true)
    )
)

;; Approve shift assignment
(define-public (approve-assignment
    (shift-id uint)
    (nurse-id uint))
    (let
        (
            (shift-data (unwrap! (get-shift shift-id) err-not-found))
            (nurse-data (unwrap! (get-nurse nurse-id) err-not-found))
            (application (unwrap! (get-shift-application shift-id nurse-id) err-not-found))
            (new-assignment-id (+ (var-get assignment-nonce) u1))
        )
        (asserts! (is-eq (get posted-by shift-data) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status shift-data) shift-open) err-shift-filled)
        (asserts! (is-eq (get status nurse-data) nurse-active) err-unauthorized)
        (map-set assignments
            { assignment-id: new-assignment-id }
            {
                shift-id: shift-id,
                nurse-id: nurse-id,
                status: assignment-confirmed,
                confirmed-date: block-height,
                clock-in-time: u0,
                clock-out-time: u0,
                payment-status: payment-pending,
                payment-amount: (get pay-rate shift-data),
                assigned-by: tx-sender
            }
        )
        (map-set shifts
            { shift-id: shift-id }
            (merge shift-data { status: shift-filled })
        )
        (map-set shift-applications
            { shift-id: shift-id, nurse-id: nurse-id }
            (merge application { status: assignment-confirmed })
        )
        (var-set assignment-nonce new-assignment-id)
        (ok new-assignment-id)
    )
)

;; Clock in for shift
(define-public (clock-in (assignment-id uint))
    (let
        (
            (assignment-data (unwrap! (get-assignment assignment-id) err-not-found))
            (nurse-data (unwrap! (get-nurse (get nurse-id assignment-data)) err-not-found))
        )
        (asserts! (is-eq (get registered-by nurse-data) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status assignment-data) assignment-confirmed) err-invalid-status)
        (asserts! (is-eq (get clock-in-time assignment-data) u0) err-invalid-status)
        (map-set assignments
            { assignment-id: assignment-id }
            (merge assignment-data { clock-in-time: block-height })
        )
        (ok true)
    )
)

;; Clock out and complete shift
(define-public (clock-out (assignment-id uint))
    (let
        (
            (assignment-data (unwrap! (get-assignment assignment-id) err-not-found))
            (nurse-data (unwrap! (get-nurse (get nurse-id assignment-data)) err-not-found))
            (shift-data (unwrap! (get-shift (get shift-id assignment-data)) err-not-found))
        )
        (asserts! (is-eq (get registered-by nurse-data) tx-sender) err-unauthorized)
        (asserts! (> (get clock-in-time assignment-data) u0) err-invalid-status)
        (asserts! (is-eq (get clock-out-time assignment-data) u0) err-invalid-status)
        (map-set assignments
            { assignment-id: assignment-id }
            (merge assignment-data {
                clock-out-time: block-height,
                status: assignment-completed
            })
        )
        (map-set shifts
            { shift-id: (get shift-id assignment-data) }
            (merge shift-data { status: shift-completed })
        )
        (map-set nurses
            { nurse-id: (get nurse-id assignment-data) }
            (merge nurse-data { total-shifts: (+ (get total-shifts nurse-data) u1) })
        )
        (ok true)
    )
)

;; Add nurse credential
(define-public (add-credential
    (nurse-id uint)
    (credential-type (string-ascii 100))
    (issue-date uint)
    (expiration-date uint)
    (issuing-authority (string-ascii 200)))
    (let
        (
            (nurse-data (unwrap! (get-nurse nurse-id) err-not-found))
            (new-credential-id (+ (var-get credential-nonce) u1))
        )
        (asserts! (is-eq (get registered-by nurse-data) tx-sender) err-unauthorized)
        (asserts! (< issue-date expiration-date) err-invalid-date)
        (map-set credentials
            { credential-id: new-credential-id }
            {
                nurse-id: nurse-id,
                credential-type: credential-type,
                issue-date: issue-date,
                expiration-date: expiration-date,
                issuing-authority: issuing-authority,
                verified: false,
                verification-date: u0
            }
        )
        (var-set credential-nonce new-credential-id)
        (ok new-credential-id)
    )
)

;; Verify credential (admin only)
(define-public (verify-credential (credential-id uint))
    (let
        (
            (credential-data (unwrap! (get-credential credential-id) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set credentials
            { credential-id: credential-id }
            (merge credential-data {
                verified: true,
                verification-date: block-height
            })
        )
        (ok true)
    )
)

;; Update nurse status
(define-public (update-nurse-status (nurse-id uint) (new-status uint))
    (let
        (
            (nurse-data (unwrap! (get-nurse nurse-id) err-not-found))
        )
        (asserts! (or (is-eq (get registered-by nurse-data) tx-sender) (is-eq tx-sender contract-owner)) err-unauthorized)
        (asserts! (or (is-eq new-status nurse-active)
                     (is-eq new-status nurse-inactive)
                     (is-eq new-status nurse-suspended)) err-invalid-status)
        (map-set nurses
            { nurse-id: nurse-id }
            (merge nurse-data { status: new-status })
        )
        (ok true)
    )
)

;; Set nurse availability
(define-public (set-availability
    (nurse-id uint)
    (date uint)
    (available bool)
    (preferences (string-ascii 200)))
    (let
        (
            (nurse-data (unwrap! (get-nurse nurse-id) err-not-found))
        )
        (asserts! (is-eq (get registered-by nurse-data) tx-sender) err-unauthorized)
        (map-set nurse-availability
            { nurse-id: nurse-id, date: date }
            { available: available, preferences: preferences }
        )
        (ok true)
    )
)

;; Submit performance review
(define-public (submit-review
    (assignment-id uint)
    (rating uint)
    (comments (string-ascii 500)))
    (let
        (
            (assignment-data (unwrap! (get-assignment assignment-id) err-not-found))
            (shift-data (unwrap! (get-shift (get shift-id assignment-data)) err-not-found))
        )
        (asserts! (is-eq (get posted-by shift-data) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status assignment-data) assignment-completed) err-invalid-status)
        (asserts! (<= rating u100) err-invalid-status)
        (map-set performance-reviews
            { assignment-id: assignment-id }
            {
                reviewer: tx-sender,
                rating: rating,
                comments: comments,
                review-date: block-height
            }
        )
        (ok true)
    )
)

;; Cancel shift
(define-public (cancel-shift (shift-id uint))
    (let
        (
            (shift-data (unwrap! (get-shift shift-id) err-not-found))
        )
        (asserts! (is-eq (get posted-by shift-data) tx-sender) err-unauthorized)
        (asserts! (or (is-eq (get status shift-data) shift-open)
                     (is-eq (get status shift-data) shift-filled)) err-invalid-status)
        (map-set shifts
            { shift-id: shift-id }
            (merge shift-data { status: shift-cancelled })
        )
        (ok true)
    )
)

