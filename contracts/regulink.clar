;; regulink.clar
;; A contract for managing regulatory compliance reporting.
;; Agencies define reporting requirements, and businesses submit compliance data on-chain.

;; --- Constants and Data Structures ---

(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u400))
(define-constant ERR-REQUIREMENT-NOT-FOUND (err u401))
(define-constant ERR-SUBMISSION-NOT-FOUND (err u402))
(define-constant ERR-REPORTING-PERIOD-CLOSED (err u403))
(define-constant ERR-ALREADY-SUBMITTED (err u404))
(define-constant ERR-INVALID-DATA-HASH (err u405))
(define-constant ERR-BLOCK-INFO-NOT-FOUND (err u406))

(define-map reporting-requirements uint {
  id: uint,
  title: (string-utf8 256),
  agency: principal,
  description-uri: (string-ascii 256),
  reporting-deadline: uint,
  is-active: bool
})

(define-map submissions {requirement-id: uint, business: principal} {
  requirement-id: uint,
  business: principal,
  submission-block: uint,
  data-hash: (buff 64),
  status: (string-ascii 10)
})

(define-data-var requirement-count uint u0)
(define-map authorized-agencies principal bool)

;; --- Private Functions ---

(define-private (is-owner) 
  (is-eq tx-sender CONTRACT-OWNER))

(define-private (is-authorized-agency (agency principal)) 
  (default-to false (map-get? authorized-agencies agency)))

;; --- Admin and Agency Functions ---

(define-public (authorize-agency (agency principal))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set authorized-agencies agency true))))

(define-public (deauthorize-agency (agency principal))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set authorized-agencies agency false))))

;; @desc Creates a new reporting requirement
;; @param title: The title of the requirement
;; @param description-uri: A URI pointing to a detailed description
;; @param deadline-in-blocks: The number of blocks from now until the deadline
(define-public (create-requirement (title (string-utf8 256)) (description-uri (string-ascii 256)) (deadline-in-blocks uint))
  (let (
    (req-id (+ u1 (var-get requirement-count)))
    (current-block block-height)
  )
    (asserts! (is-authorized-agency tx-sender) ERR-NOT-AUTHORIZED)
    (var-set requirement-count req-id)
    (ok (map-set reporting-requirements req-id {
      id: req-id,
      title: title,
      agency: tx-sender,
      description-uri: description-uri,
      reporting-deadline: (+ current-block deadline-in-blocks),
      is-active: true
    }))))

;; --- Business Functions ---

;; @desc Submits a compliance report for a specific requirement
;; @param requirement-id: The ID of the reporting requirement
;; @param data-hash: A hash of the off-chain compliance data
(define-public (submit-report (requirement-id uint) (data-hash (buff 64)))
  (let (
    (requirement (unwrap! (map-get? reporting-requirements requirement-id) ERR-REQUIREMENT-NOT-FOUND))
    (current-block block-height)
    (deadline (get reporting-deadline requirement))
    (status (if (<= current-block deadline) "submitted" "late"))
    (submission-key {requirement-id: requirement-id, business: tx-sender})
  )
    (asserts! (get is-active requirement) ERR-REPORTING-PERIOD-CLOSED)
    (asserts! (is-none (map-get? submissions submission-key)) ERR-ALREADY-SUBMITTED)
    (asserts! (> (len data-hash) u0) ERR-INVALID-DATA-HASH)
    (ok (map-set submissions submission-key {
      requirement-id: requirement-id,
      business: tx-sender,
      submission-block: current-block,
      data-hash: data-hash,
      status: status
    }))))

;; @desc Updates the active status of a requirement (only by the agency that created it)
;; @param requirement-id: The ID of the requirement to update
;; @param is-active: New active status
(define-public (update-requirement-status (requirement-id uint) (is-active bool))
  (let (
    (requirement (unwrap! (map-get? reporting-requirements requirement-id) ERR-REQUIREMENT-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get agency requirement)) ERR-NOT-AUTHORIZED)
    (ok (map-set reporting-requirements requirement-id 
      (merge requirement {is-active: is-active})))))

;; --- Read-Only Functions ---

;; @desc Retrieves the details of a reporting requirement
;; @param requirement-id: The ID of the requirement
(define-read-only (get-requirement-details (requirement-id uint))
  (map-get? reporting-requirements requirement-id))

;; @desc Retrieves the submission details for a business and requirement
;; @param requirement-id: The ID of the requirement
;; @param business: The principal of the business
(define-read-only (get-submission-details (requirement-id uint) (business principal))
  (map-get? submissions {requirement-id: requirement-id, business: business}))

;; @desc Checks if an agency is authorized
;; @param agency: The principal of the agency
(define-read-only (is-agency-authorized (agency principal))
  (is-authorized-agency agency))

;; @desc Gets the current requirement count
(define-read-only (get-requirement-count)
  (ok (var-get requirement-count)))

;; @desc Checks if a submission is late
;; @param requirement-id: The ID of the requirement
;; @param business: The principal of the business
(define-read-only (is-submission-late (requirement-id uint) (business principal))
  (match (map-get? submissions {requirement-id: requirement-id, business: business})
    submission (ok (is-eq (get status submission) "late"))
    (err ERR-SUBMISSION-NOT-FOUND)))