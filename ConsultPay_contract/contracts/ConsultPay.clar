
;; title: ConsultPay
;; version: 1.0.0
;; summary: Escrow system smart contract for consulting service payment protection
;; description: A secure escrow contract that holds payments for consulting services
;;              until work is completed and approved by the client

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u401))
(define-constant ERR_ESCROW_NOT_FOUND (err u404))
(define-constant ERR_INSUFFICIENT_FUNDS (err u400))
(define-constant ERR_ESCROW_ALREADY_EXISTS (err u409))
(define-constant ERR_INVALID_STATUS (err u422))
(define-constant ERR_NOT_CONSULTANT (err u403))
(define-constant ERR_NOT_CLIENT (err u403))
(define-constant ERR_WORK_NOT_DELIVERED (err u424))

;; escrow status definitions
(define-constant STATUS_CREATED u0)
(define-constant STATUS_FUNDED u1)
(define-constant STATUS_WORK_DELIVERED u2)
(define-constant STATUS_COMPLETED u3)
(define-constant STATUS_DISPUTED u4)
(define-constant STATUS_CANCELLED u5)

;; data vars
(define-data-var next-escrow-id uint u1)

;; data maps
(define-map escrows
  { escrow-id: uint }
  {
    client: principal,
    consultant: principal,
    amount: uint,
    description: (string-ascii 256),
    status: uint,
    created-at: uint,
    deadline: uint
  }
)

(define-map escrow-deliverables
  { escrow-id: uint }
  { deliverable-hash: (buff 32) }
)

;; public functions

;; Create a new escrow for consulting services
(define-public (create-escrow (consultant principal) (amount uint) (description (string-ascii 256)) (deadline uint))
  (let
    (
      (escrow-id (var-get next-escrow-id))
      (current-block-height block-height)
    )
    (asserts! (> amount u0) ERR_INSUFFICIENT_FUNDS)
    (asserts! (> deadline current-block-height) ERR_INVALID_STATUS)
    (asserts! (is-none (map-get? escrows { escrow-id: escrow-id })) ERR_ESCROW_ALREADY_EXISTS)

    (map-set escrows
      { escrow-id: escrow-id }
      {
        client: tx-sender,
        consultant: consultant,
        amount: amount,
        description: description,
        status: STATUS_CREATED,
        created-at: current-block-height,
        deadline: deadline
      }
    )

    (var-set next-escrow-id (+ escrow-id u1))
    (ok escrow-id)
  )
)

;; Fund an escrow (client deposits payment)
(define-public (fund-escrow (escrow-id uint))
  (let
    (
      (escrow-data (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR_ESCROW_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get client escrow-data)) ERR_NOT_CLIENT)
    (asserts! (is-eq (get status escrow-data) STATUS_CREATED) ERR_INVALID_STATUS)

    ;; Transfer STX from client to contract
    (try! (stx-transfer? (get amount escrow-data) tx-sender (as-contract tx-sender)))

    ;; Update escrow status to funded
    (map-set escrows
      { escrow-id: escrow-id }
      (merge escrow-data { status: STATUS_FUNDED })
    )

    (ok true)
  )
)

;; Submit work deliverable (consultant uploads work)
(define-public (submit-deliverable (escrow-id uint) (deliverable-hash (buff 32)))
  (let
    (
      (escrow-data (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR_ESCROW_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get consultant escrow-data)) ERR_NOT_CONSULTANT)
    (asserts! (is-eq (get status escrow-data) STATUS_FUNDED) ERR_INVALID_STATUS)
    (asserts! (< block-height (get deadline escrow-data)) ERR_INVALID_STATUS)

    ;; Store deliverable hash
    (map-set escrow-deliverables
      { escrow-id: escrow-id }
      { deliverable-hash: deliverable-hash }
    )

    ;; Update escrow status to work delivered
    (map-set escrows
      { escrow-id: escrow-id }
      (merge escrow-data { status: STATUS_WORK_DELIVERED })
    )

    (ok true)
  )
)

;; Approve work and release payment (client approves)
(define-public (approve-and-release (escrow-id uint))
  (let
    (
      (escrow-data (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR_ESCROW_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get client escrow-data)) ERR_NOT_CLIENT)
    (asserts! (is-eq (get status escrow-data) STATUS_WORK_DELIVERED) ERR_WORK_NOT_DELIVERED)

    ;; Transfer payment to consultant
    (try! (as-contract (stx-transfer? (get amount escrow-data) tx-sender (get consultant escrow-data))))

    ;; Update escrow status to completed
    (map-set escrows
      { escrow-id: escrow-id }
      (merge escrow-data { status: STATUS_COMPLETED })
    )

    (ok true)
  )
)

;; Dispute escrow (either party can dispute)
(define-public (dispute-escrow (escrow-id uint))
  (let
    (
      (escrow-data (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR_ESCROW_NOT_FOUND))
    )
    (asserts!
      (or
        (is-eq tx-sender (get client escrow-data))
        (is-eq tx-sender (get consultant escrow-data))
      )
      ERR_NOT_AUTHORIZED
    )
    (asserts!
      (or
        (is-eq (get status escrow-data) STATUS_FUNDED)
        (is-eq (get status escrow-data) STATUS_WORK_DELIVERED)
      )
      ERR_INVALID_STATUS
    )

    ;; Update escrow status to disputed
    (map-set escrows
      { escrow-id: escrow-id }
      (merge escrow-data { status: STATUS_DISPUTED })
    )

    (ok true)
  )
)

;; Resolve dispute (contract owner arbitrates)
(define-public (resolve-dispute (escrow-id uint) (release-to-consultant bool))
  (let
    (
      (escrow-data (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR_ESCROW_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status escrow-data) STATUS_DISPUTED) ERR_INVALID_STATUS)

    (if release-to-consultant
      ;; Release to consultant
      (try! (as-contract (stx-transfer? (get amount escrow-data) tx-sender (get consultant escrow-data))))
      ;; Refund to client
      (try! (as-contract (stx-transfer? (get amount escrow-data) tx-sender (get client escrow-data))))
    )

    ;; Update escrow status to completed
    (map-set escrows
      { escrow-id: escrow-id }
      (merge escrow-data { status: STATUS_COMPLETED })
    )

    (ok true)
  )
)

;; Cancel escrow (only if not funded or past deadline)
(define-public (cancel-escrow (escrow-id uint))
  (let
    (
      (escrow-data (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR_ESCROW_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get client escrow-data)) ERR_NOT_CLIENT)
    (asserts!
      (or
        (is-eq (get status escrow-data) STATUS_CREATED)
        (and
          (is-eq (get status escrow-data) STATUS_FUNDED)
          (>= block-height (get deadline escrow-data))
        )
      )
      ERR_INVALID_STATUS
    )

    ;; If funded, refund to client
    (if (is-eq (get status escrow-data) STATUS_FUNDED)
      (try! (as-contract (stx-transfer? (get amount escrow-data) tx-sender (get client escrow-data))))
      true
    )

    ;; Update escrow status to cancelled
    (map-set escrows
      { escrow-id: escrow-id }
      (merge escrow-data { status: STATUS_CANCELLED })
    )

    (ok true)
  )
)

;; read only functions

;; Get escrow details
(define-read-only (get-escrow (escrow-id uint))
  (map-get? escrows { escrow-id: escrow-id })
)

;; Get deliverable hash for an escrow
(define-read-only (get-deliverable (escrow-id uint))
  (map-get? escrow-deliverables { escrow-id: escrow-id })
)

;; Get next escrow ID
(define-read-only (get-next-escrow-id)
  (var-get next-escrow-id)
)

;; Check if escrow exists
(define-read-only (escrow-exists (escrow-id uint))
  (is-some (map-get? escrows { escrow-id: escrow-id }))
)

;; Get escrow status as human-readable string
(define-read-only (get-status-name (status uint))
  (if (is-eq status STATUS_CREATED) "CREATED"
    (if (is-eq status STATUS_FUNDED) "FUNDED"
      (if (is-eq status STATUS_WORK_DELIVERED) "WORK_DELIVERED"
        (if (is-eq status STATUS_COMPLETED) "COMPLETED"
          (if (is-eq status STATUS_DISPUTED) "DISPUTED"
            (if (is-eq status STATUS_CANCELLED) "CANCELLED"
              "UNKNOWN"
            )
          )
        )
      )
    )
  )
)

;; private functions
;;
