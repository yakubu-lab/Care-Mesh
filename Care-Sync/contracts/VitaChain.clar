;; MediVault - Decentralized Healthcare Records Management
;; A secure medical records system built on Stacks blockchain

;; Constants
(define-constant SYSTEM_ADMIN tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_RECORD_NOT_FOUND (err u101))
(define-constant ERR_RECORD_EXISTS (err u102))
(define-constant ERR_INVALID_INPUT (err u103))
(define-constant ERR_CABINET_NOT_FOUND (err u104))
(define-constant ERR_ACCESS_DENIED (err u105))
(define-constant ERR_CABINET_SEALED (err u106))
(define-constant ERR_INVALID_VERIFICATION (err u107))

;; Data structures
(define-map medical-cabinets 
    { cabinet-id: uint } 
    { 
        physician: principal,
        patient-name: (string-ascii 64),
        established-at: uint,
        is-sealed: bool,
        consultation-count: uint
    }
)

(define-map patient-records
    { cabinet-id: uint, record-id: (string-ascii 32) }
    {
        record-hash: (buff 32),
        diagnosis-notes: (string-ascii 256),
        recorded-at: uint,
        last-reviewed: uint,
        confidentiality-level: uint
    }
)

(define-map access-grants
    { cabinet-id: uint, practitioner: principal }
    { 
        clearance-level: uint,
        authorized-at: uint,
        authorized-by: principal
    }
)

(define-map practitioner-cabinets
    { practitioner: principal }
    { cabinet-list: (list 100 uint) }
)

;; Data variables
(define-data-var next-cabinet-id uint u1)
(define-data-var system-locked bool false)

;; Clearance levels
(define-constant CLEARANCE_VIEW u1)
(define-constant CLEARANCE_MODIFY u2)
(define-constant CLEARANCE_MANAGE u3)

;; Private functions
(define-private (is-system-admin)
    (is-eq tx-sender SYSTEM_ADMIN)
)

(define-private (is-primary-physician (cabinet-id uint))
    (match (map-get? medical-cabinets { cabinet-id: cabinet-id })
        cabinet-info (is-eq tx-sender (get physician cabinet-info))
        false
    )
)

(define-private (has-access-clearance (cabinet-id uint) (practitioner principal) (required-clearance uint))
    (or 
        (is-primary-physician cabinet-id)
        (match (map-get? access-grants { cabinet-id: cabinet-id, practitioner: practitioner })
            grant-info (>= (get clearance-level grant-info) required-clearance)
            false
        )
    )
)

(define-private (is-cabinet-sealed (cabinet-id uint))
    (match (map-get? medical-cabinets { cabinet-id: cabinet-id })
        cabinet-info (get is-sealed cabinet-info)
        true
    )
)

(define-private (increment-consultation-count (cabinet-id uint))
    (match (map-get? medical-cabinets { cabinet-id: cabinet-id })
        cabinet-info 
        (map-set medical-cabinets 
            { cabinet-id: cabinet-id }
            (merge cabinet-info { consultation-count: (+ (get consultation-count cabinet-info) u1) })
        )
        false
    )
)

(define-private (add-cabinet-to-practitioner (practitioner principal) (cabinet-id uint))
    (let ((current-cabinets (default-to { cabinet-list: (list) } (map-get? practitioner-cabinets { practitioner: practitioner }))))
        (map-set practitioner-cabinets
            { practitioner: practitioner }
            { cabinet-list: (unwrap-panic (as-max-len? (append (get cabinet-list current-cabinets) cabinet-id) u100)) }
        )
    )
)

(define-private (validate-record-hash (record-hash (buff 32)))
    (> (len record-hash) u0)
)

(define-private (validate-diagnosis-notes (diagnosis-notes (string-ascii 256)))
    (> (len diagnosis-notes) u0)
)

(define-private (validate-record-id (record-id (string-ascii 32)))
    (> (len record-id) u0)
)

(define-private (validate-practitioner (practitioner principal))
    (not (is-eq practitioner tx-sender))
)

;; Public functions

;; Create a new medical cabinet
(define-public (establish-cabinet (patient-name (string-ascii 64)))
    (let ((cabinet-id (var-get next-cabinet-id)))
        (asserts! (not (var-get system-locked)) ERR_NOT_AUTHORIZED)
        (asserts! (> (len patient-name) u0) ERR_INVALID_INPUT)
        
        (map-set medical-cabinets
            { cabinet-id: cabinet-id }
            {
                physician: tx-sender,
                patient-name: patient-name,
                established-at: block-height,
                is-sealed: false,
                consultation-count: u0
            }
        )
        
        (add-cabinet-to-practitioner tx-sender cabinet-id)
        (var-set next-cabinet-id (+ cabinet-id u1))
        
        (ok cabinet-id)
    )
)

;; Store a medical record
(define-public (file-record 
    (cabinet-id uint) 
    (record-id (string-ascii 32)) 
    (record-hash (buff 32))
    (diagnosis-notes (string-ascii 256))
    (confidentiality-level uint)
)
    (begin
        (asserts! (not (var-get system-locked)) ERR_NOT_AUTHORIZED)
        (asserts! (has-access-clearance cabinet-id tx-sender CLEARANCE_MODIFY) ERR_ACCESS_DENIED)
        (asserts! (not (is-cabinet-sealed cabinet-id)) ERR_CABINET_SEALED)
        (asserts! (validate-record-id record-id) ERR_INVALID_INPUT)
        (asserts! (validate-record-hash record-hash) ERR_INVALID_INPUT)
        (asserts! (validate-diagnosis-notes diagnosis-notes) ERR_INVALID_INPUT)
        (asserts! (<= confidentiality-level u3) ERR_INVALID_INPUT)
        
        (asserts! (is-none (map-get? patient-records { cabinet-id: cabinet-id, record-id: record-id })) ERR_RECORD_EXISTS)
        
        (map-set patient-records
            { cabinet-id: cabinet-id, record-id: record-id }
            {
                record-hash: record-hash,
                diagnosis-notes: diagnosis-notes,
                recorded-at: block-height,
                last-reviewed: block-height,
                confidentiality-level: confidentiality-level
            }
        )
        
        (increment-consultation-count cabinet-id)
        (ok true)
    )
)

;; Retrieve a medical record
(define-public (review-record (cabinet-id uint) (record-id (string-ascii 32)))
    (begin
        (asserts! (not (var-get system-locked)) ERR_NOT_AUTHORIZED)
        (asserts! (has-access-clearance cabinet-id tx-sender CLEARANCE_VIEW) ERR_ACCESS_DENIED)
        (asserts! (not (is-cabinet-sealed cabinet-id)) ERR_CABINET_SEALED)
        (asserts! (validate-record-id record-id) ERR_INVALID_INPUT)
        
        (match (map-get? patient-records { cabinet-id: cabinet-id, record-id: record-id })
            record-info
            (begin
                (map-set patient-records
                    { cabinet-id: cabinet-id, record-id: record-id }
                    (merge record-info { last-reviewed: block-height })
                )
                (increment-consultation-count cabinet-id)
                (ok record-info)
            )
            ERR_RECORD_NOT_FOUND
        )
    )
)

;; Update record notes
(define-public (update-diagnosis 
    (cabinet-id uint) 
    (record-id (string-ascii 32))
    (new-notes (string-ascii 256))
)
    (begin
        (asserts! (not (var-get system-locked)) ERR_NOT_AUTHORIZED)
        (asserts! (has-access-clearance cabinet-id tx-sender CLEARANCE_MODIFY) ERR_ACCESS_DENIED)
        (asserts! (not (is-cabinet-sealed cabinet-id)) ERR_CABINET_SEALED)
        (asserts! (validate-record-id record-id) ERR_INVALID_INPUT)
        (asserts! (validate-diagnosis-notes new-notes) ERR_INVALID_INPUT)
        
        (match (map-get? patient-records { cabinet-id: cabinet-id, record-id: record-id })
            record-info
            (begin
                (map-set patient-records
                    { cabinet-id: cabinet-id, record-id: record-id }
                    (merge record-info { 
                        diagnosis-notes: new-notes,
                        last-reviewed: block-height 
                    })
                )
                (ok true)
            )
            ERR_RECORD_NOT_FOUND
        )
    )
)

;; Delete a medical record
(define-public (remove-record (cabinet-id uint) (record-id (string-ascii 32)))
    (begin
        (asserts! (not (var-get system-locked)) ERR_NOT_AUTHORIZED)
        (asserts! (has-access-clearance cabinet-id tx-sender CLEARANCE_MANAGE) ERR_ACCESS_DENIED)
        (asserts! (not (is-cabinet-sealed cabinet-id)) ERR_CABINET_SEALED)
        (asserts! (validate-record-id record-id) ERR_INVALID_INPUT)
        
        (asserts! (is-some (map-get? patient-records { cabinet-id: cabinet-id, record-id: record-id })) ERR_RECORD_NOT_FOUND)
        
        (map-delete patient-records { cabinet-id: cabinet-id, record-id: record-id })
        (ok true)
    )
)

;; Grant access to a practitioner
(define-public (authorize-practitioner 
    (cabinet-id uint) 
    (practitioner principal) 
    (clearance-level uint)
)
    (begin
        (asserts! (not (var-get system-locked)) ERR_NOT_AUTHORIZED)
        (asserts! (is-primary-physician cabinet-id) ERR_ACCESS_DENIED)
        (asserts! (<= clearance-level CLEARANCE_MANAGE) ERR_INVALID_INPUT)
        (asserts! (validate-practitioner practitioner) ERR_INVALID_INPUT)
        
        (map-set access-grants
            { cabinet-id: cabinet-id, practitioner: practitioner }
            {
                clearance-level: clearance-level,
                authorized-at: block-height,
                authorized-by: tx-sender
            }
        )
        
        (add-cabinet-to-practitioner practitioner cabinet-id)
        (ok true)
    )
)

;; Revoke practitioner access
(define-public (revoke-access (cabinet-id uint) (practitioner principal))
    (begin
        (asserts! (not (var-get system-locked)) ERR_NOT_AUTHORIZED)
        (asserts! (is-primary-physician cabinet-id) ERR_ACCESS_DENIED)
        (asserts! (validate-practitioner practitioner) ERR_INVALID_INPUT)
        
        (map-delete access-grants { cabinet-id: cabinet-id, practitioner: practitioner })
        (ok true)
    )
)

;; Seal/unseal a cabinet
(define-public (toggle-cabinet-seal (cabinet-id uint) (sealed bool))
    (begin
        (asserts! (not (var-get system-locked)) ERR_NOT_AUTHORIZED)
        (asserts! (has-access-clearance cabinet-id tx-sender CLEARANCE_MANAGE) ERR_ACCESS_DENIED)
        
        (match (map-get? medical-cabinets { cabinet-id: cabinet-id })
            cabinet-info
            (begin
                (map-set medical-cabinets
                    { cabinet-id: cabinet-id }
                    (merge cabinet-info { is-sealed: sealed })
                )
                (ok true)
            )
            ERR_CABINET_NOT_FOUND
        )
    )
)

;; Transfer primary physician role
(define-public (transfer-primary-care (cabinet-id uint) (new-physician principal))
    (begin
        (asserts! (not (var-get system-locked)) ERR_NOT_AUTHORIZED)
        (asserts! (is-primary-physician cabinet-id) ERR_ACCESS_DENIED)
        (asserts! (not (is-eq new-physician tx-sender)) ERR_INVALID_INPUT)
        
        (match (map-get? medical-cabinets { cabinet-id: cabinet-id })
            cabinet-info
            (begin
                (map-set medical-cabinets
                    { cabinet-id: cabinet-id }
                    (merge cabinet-info { physician: new-physician })
                )
                (add-cabinet-to-practitioner new-physician cabinet-id)
                (ok true)
            )
            ERR_CABINET_NOT_FOUND
        )
    )
)

;; Emergency system lock (admin only)
(define-public (emergency-lockdown (locked bool))
    (begin
        (asserts! (is-system-admin) ERR_NOT_AUTHORIZED)
        (var-set system-locked locked)
        (ok true)
    )
)

;; Read-only functions

(define-read-only (get-cabinet-info (cabinet-id uint))
    (map-get? medical-cabinets { cabinet-id: cabinet-id })
)

(define-read-only (get-practitioner-clearance (cabinet-id uint) (practitioner principal))
    (map-get? access-grants { cabinet-id: cabinet-id, practitioner: practitioner })
)

(define-read-only (get-practitioner-cabinets (practitioner principal))
    (map-get? practitioner-cabinets { practitioner: practitioner })
)

(define-read-only (record-exists (cabinet-id uint) (record-id (string-ascii 32)))
    (is-some (map-get? patient-records { cabinet-id: cabinet-id, record-id: record-id }))
)

(define-read-only (get-next-cabinet-id)
    (var-get next-cabinet-id)
)

(define-read-only (is-system-locked)
    (var-get system-locked)
)