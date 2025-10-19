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

(define-map reporting-requirements uint {
  id: uint,
  title: (string-utf8 256),
  agency: principal,
  description-uri: (string-ascii 256),
  reporting-deadline: uint,
  is-active: bool
})

(define-map submissions (tuple uint principal) {
  requirement-id: uint,
  business: principal,
  submission-block: uint,
  data-hash: (buff 64),
  status: (string-ascii 10) ;; "submitted", "late"
})

(define-data-var requirement-count uint u0)
(define-map authorized-agencies principal bool)

;; --- Private Functions ---

(define-private (is-owner) (is-eq tx-sender CONTRACT-OWNER))
(define-private (is-authorized-agency (agency principal)) (is-some (map-get? authorized-agencies agency)))

;; --- Admin and Agency Functions ---

(define-public (authorize-agency (agency principal))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (map-set authorized-agencies agency true)
    (ok true)))

(define-public (deauthorize-agency (agency principal))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (map-set authorized-agencies agency false)
    (ok true)))

;; @desc Creates a new reporting requirement
;; @param title: The title of the requirement
;; @param description-uri: A URI pointing to a detailed description
;; @param deadline-in-blocks: The number of blocks from now until the deadline
(define-public (create-requirement (title (string-utf8 256)) (description-uri (string-ascii 256)) (deadline-in-blocks uint))
  (begin
    (asserts! (is-authorized-agency tx-sender) ERR-NOT-AUTHORIZED)
    (let ((req-id (+ u1 (var-get requirement-count)))
          (current-block (get-block-info 'burn-block-height u0)))
      (var-set requirement-count req-id)
      (map-set reporting-requirements req-id {
        id: req-id,
        title: title,
        agency: tx-sender,
        description-uri: description-uri,
        reporting-deadline: (+ current-block deadline-in-blocks),
        is-active: true
      })
      (ok req-id))))

;; --- Business Functions ---

;; @desc Submits a compliance report for a specific requirement
;; @param requirement-id: The ID of the reporting requirement
;; @param data-hash: A hash of the off-chain compliance data
(define-public (submit-report (requirement-id uint) (data-hash (buff 64)))
  (let ((requirement (unwrap! (map-get? reporting-requirements requirement-id) ERR-REQUIREMENT-NOT-FOUND)))
    (asserts! (is-none (map-get? submissions (tuple requirement-id tx-sender))) ERR-ALREADY-SUBMITTED)
    (let ((current-block (get-block-info 'burn-block-height u0))
          (deadline (get reporting-deadline requirement)))
      (let ((status (if (<= current-block deadline) "submitted" "late")))
        (map-set submissions (tuple requirement-id tx-sender) {
          requirement-id: requirement-id,
          business: tx-sender,
          submission-block: current-block,
          data-hash: data-hash,
          status: status
        })
        (ok status)))))

;; --- Read-Only Functions ---

;; @desc Retrieves the details of a reporting requirement
;; @param requirement-id: The ID of the requirement
(define-read-only (get-requirement-details (requirement-id uint))
  (map-get? reporting-requirements requirement-id))

;; @desc Retrieves the submission details for a business and requirement
;; @param requirement-id: The ID of the requirement
;; @param business: The principal of the business
(define-read-only (get-submission-details (requirement-id uint) (business principal))
  (map-get? submissions (tuple requirement-id business)))

;; @desc Checks if an agency is authorized
;; @param agency: The principal of the agency
(define-read-only (is-agency-authorized (agency principal))
  (is-authorized-agency agency))