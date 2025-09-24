;; Carbon Registry Contract for AgriCarbon DAO
;; Manages farmland carbon projects and credit issuance

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u1000))
(define-constant ERR_INVALID_PROJECT (err u1001))
(define-constant ERR_PROJECT_NOT_FOUND (err u1002))
(define-constant ERR_INVALID_AMOUNT (err u1003))
(define-constant ERR_PROJECT_NOT_VERIFIED (err u1004))
(define-constant ERR_INSUFFICIENT_BALANCE (err u1005))
(define-constant ERR_CREDITS_ALREADY_ISSUED (err u1006))

;; Data Variables
(define-data-var project-counter uint u0)
(define-data-var total-credits-issued uint u0)
(define-data-var registry-admin principal CONTRACT_OWNER)

;; Maps
(define-map projects
  { project-id: uint }
  {
    owner: principal,
    farm-location: (string-ascii 100),
    farm-size: uint,
    project-type: (string-ascii 50),
    sequestration-rate: uint,
    verification-status: bool,
    credits-issued: uint,
    created-at: uint,
    verified-at: (optional uint)
  }
)

(define-map carbon-credits
  { owner: principal }
  { balance: uint }
)

(define-map project-credits
  { project-id: uint }
  { total-credits: uint, available-credits: uint }
)

(define-map verifiers
  { verifier: principal }
  { authorized: bool }
)

;; Public Functions

;; Register a new carbon sequestration project
(define-public (register-project 
  (farm-location (string-ascii 100))
  (farm-size uint)
  (project-type (string-ascii 50))
  (sequestration-rate uint))
  (let ((project-id (+ (var-get project-counter) u1)))
    (asserts! (> farm-size u0) ERR_INVALID_PROJECT)
    (asserts! (> sequestration-rate u0) ERR_INVALID_PROJECT)
    (map-set projects
      { project-id: project-id }
      {
        owner: tx-sender,
        farm-location: farm-location,
        farm-size: farm-size,
        project-type: project-type,
        sequestration-rate: sequestration-rate,
        verification-status: false,
        credits-issued: u0,
        created-at: stacks-block-height,
        verified-at: none
      }
    )
    (var-set project-counter project-id)
    (ok project-id)
  )
)

;; Verify a project (admin/verifier only)
(define-public (verify-project (project-id uint))
  (let ((project (unwrap! (map-get? projects { project-id: project-id }) ERR_PROJECT_NOT_FOUND)))
    (asserts! (or (is-eq tx-sender (var-get registry-admin))
                  (default-to false (get authorized (map-get? verifiers { verifier: tx-sender })))) 
              ERR_NOT_AUTHORIZED)
    (map-set projects
      { project-id: project-id }
      (merge project { verification-status: true, verified-at: (some stacks-block-height) })
    )
    (ok true)
  )
)

;; Issue carbon credits for verified project
(define-public (issue-credits (project-id uint) (credit-amount uint))
  (let ((project (unwrap! (map-get? projects { project-id: project-id }) ERR_PROJECT_NOT_FOUND))
        (current-owner-balance (default-to u0 (get balance (map-get? carbon-credits { owner: (get owner project) }))))
        (current-project-credits (map-get? project-credits { project-id: project-id })))
    (asserts! (get verification-status project) ERR_PROJECT_NOT_VERIFIED)
    (asserts! (> credit-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (or (is-eq tx-sender (var-get registry-admin))
                  (default-to false (get authorized (map-get? verifiers { verifier: tx-sender })))) 
              ERR_NOT_AUTHORIZED)
    
    ;; Update owner's carbon credit balance
    (map-set carbon-credits
      { owner: (get owner project) }
      { balance: (+ current-owner-balance credit-amount) }
    )
    
    ;; Update project credits
    (match current-project-credits
      existing-credits (map-set project-credits
        { project-id: project-id }
        { total-credits: (+ (get total-credits existing-credits) credit-amount),
          available-credits: (+ (get available-credits existing-credits) credit-amount) })
      (map-set project-credits
        { project-id: project-id }
        { total-credits: credit-amount, available-credits: credit-amount })
    )
    
    ;; Update project issued credits
    (map-set projects
      { project-id: project-id }
      (merge project { credits-issued: (+ (get credits-issued project) credit-amount) })
    )
    
    ;; Update global total
    (var-set total-credits-issued (+ (var-get total-credits-issued) credit-amount))
    (ok credit-amount)
  )
)

;; Transfer credits between accounts
(define-public (transfer-credits (recipient principal) (amount uint))
  (let ((sender-balance (default-to u0 (get balance (map-get? carbon-credits { owner: tx-sender }))))
        (recipient-balance (default-to u0 (get balance (map-get? carbon-credits { owner: recipient })))))
    (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Update balances
    (map-set carbon-credits
      { owner: tx-sender }
      { balance: (- sender-balance amount) }
    )
    (map-set carbon-credits
      { owner: recipient }
      { balance: (+ recipient-balance amount) }
    )
    (ok amount)
  )
)

;; Add authorized verifier (admin only)
(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender (var-get registry-admin)) ERR_NOT_AUTHORIZED)
    (map-set verifiers { verifier: verifier } { authorized: true })
    (ok true)
  )
)

;; Remove verifier authorization (admin only)
(define-public (remove-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender (var-get registry-admin)) ERR_NOT_AUTHORIZED)
    (map-set verifiers { verifier: verifier } { authorized: false })
    (ok true)
  )
)

;; Update registry admin (admin only)
(define-public (update-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get registry-admin)) ERR_NOT_AUTHORIZED)
    (var-set registry-admin new-admin)
    (ok true)
  )
)

;; Read-only functions

;; Get project details
(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

;; Get carbon credit balance
(define-read-only (get-credit-balance (owner principal))
  (default-to u0 (get balance (map-get? carbon-credits { owner: owner })))
)

;; Get project credits information
(define-read-only (get-project-credits (project-id uint))
  (map-get? project-credits { project-id: project-id })
)

;; Check if address is authorized verifier
(define-read-only (is-verifier (address principal))
  (default-to false (get authorized (map-get? verifiers { verifier: address })))
)

;; Get total projects registered
(define-read-only (get-total-projects)
  (var-get project-counter)
)

;; Get total credits issued
(define-read-only (get-total-credits-issued)
  (var-get total-credits-issued)
)

;; Get current admin
(define-read-only (get-admin)
  (var-get registry-admin)
)

;; Check if project is verified
(define-read-only (is-project-verified (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project (get verification-status project)
    false
  )
)


