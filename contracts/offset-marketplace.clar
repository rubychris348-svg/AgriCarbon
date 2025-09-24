;; Offset Marketplace Contract for AgriCarbon DAO
;; Handles trading and purchasing of carbon offset credits

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u2000))
(define-constant ERR_INVALID_LISTING (err u2001))
(define-constant ERR_LISTING_NOT_FOUND (err u2002))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u2003))
(define-constant ERR_INSUFFICIENT_CREDITS (err u2004))
(define-constant ERR_INVALID_AMOUNT (err u2005))
(define-constant ERR_CANNOT_BUY_OWN_LISTING (err u2006))
(define-constant ERR_LISTING_EXPIRED (err u2007))
(define-constant ERR_TRANSFER_FAILED (err u2008))

;; Data Variables
(define-data-var listing-counter uint u0)
(define-data-var marketplace-fee uint u250) ;; 2.5% fee in basis points
(define-data-var platform-admin principal CONTRACT_OWNER)
(define-data-var total-volume uint u0)
(define-data-var total-transactions uint u0)

;; Maps
(define-map listings
  { listing-id: uint }
  {
    seller: principal,
    project-id: uint,
    credit-amount: uint,
    price-per-credit: uint,
    total-price: uint,
    created-at: uint,
    expires-at: uint,
    is-active: bool,
    description: (string-ascii 200)
  }
)

(define-map user-credits
  { owner: principal }
  { balance: uint }
)

(define-map marketplace-stats
  { period: uint }
  { volume: uint, transactions: uint }
)

(define-map user-purchases
  { buyer: principal, listing-id: uint }
  { amount: uint, price-paid: uint, purchased-at: uint }
)

(define-map seller-sales
  { seller: principal }
  { total-sold: uint, total-earnings: uint }
)

;; Public Functions

;; Create a new carbon credit listing
(define-public (create-listing 
  (project-id uint)
  (credit-amount uint)
  (price-per-credit uint)
  (expires-in-blocks uint)
  (description (string-ascii 200)))
  (let ((listing-id (+ (var-get listing-counter) u1))
        (total-price (* credit-amount price-per-credit))
        (user-balance (default-to u0 (get balance (map-get? user-credits { owner: tx-sender })))))
    (asserts! (> credit-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> price-per-credit u0) ERR_INVALID_AMOUNT)
    (asserts! (>= user-balance credit-amount) ERR_INSUFFICIENT_CREDITS)
    (asserts! (> expires-in-blocks u0) ERR_INVALID_LISTING)
    
    ;; Create the listing
    (map-set listings
      { listing-id: listing-id }
      {
        seller: tx-sender,
        project-id: project-id,
        credit-amount: credit-amount,
        price-per-credit: price-per-credit,
        total-price: total-price,
        created-at: stacks-block-height,
        expires-at: (+ stacks-block-height expires-in-blocks),
        is-active: true,
        description: description
      }
    )
    
    ;; Reserve credits for the listing
    (map-set user-credits
      { owner: tx-sender }
      { balance: (- user-balance credit-amount) }
    )
    
    (var-set listing-counter listing-id)
    (ok listing-id)
  )
)

;; Purchase carbon credits from a listing
(define-public (purchase-credits (listing-id uint) (credit-amount uint))
  (let ((listing (unwrap! (map-get? listings { listing-id: listing-id }) ERR_LISTING_NOT_FOUND))
        (purchase-price (* credit-amount (get price-per-credit listing)))
        (marketplace-fee-amount (/ (* purchase-price (var-get marketplace-fee)) u10000))
        (seller-amount (- purchase-price marketplace-fee-amount))
        (buyer-balance (default-to u0 (get balance (map-get? user-credits { owner: tx-sender }))))
        (seller-stats (map-get? seller-sales { seller: (get seller listing) })))
    
    ;; Validations
    (asserts! (get is-active listing) ERR_LISTING_NOT_FOUND)
    (asserts! (<= stacks-block-height (get expires-at listing)) ERR_LISTING_EXPIRED)
    (asserts! (not (is-eq tx-sender (get seller listing))) ERR_CANNOT_BUY_OWN_LISTING)
    (asserts! (> credit-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= credit-amount (get credit-amount listing)) ERR_INVALID_AMOUNT)
    
    ;; Transfer STX payment from buyer to seller
    (try! (stx-transfer? seller-amount tx-sender (get seller listing)))
    
    ;; Transfer marketplace fee to platform admin if applicable
    (begin
      (if (> marketplace-fee-amount u0)
        (unwrap-panic (stx-transfer? marketplace-fee-amount tx-sender (var-get platform-admin)))
        true
      )
      true
    )
    
    ;; Transfer credits to buyer
    (map-set user-credits
      { owner: tx-sender }
      { balance: (+ buyer-balance credit-amount) }
    )
    
    ;; Update listing - reduce available credits or deactivate if fully sold
    (if (is-eq credit-amount (get credit-amount listing))
        ;; Full purchase - deactivate listing
        (map-set listings
          { listing-id: listing-id }
          (merge listing { is-active: false, credit-amount: u0 }))
        ;; Partial purchase - reduce available amount
        (map-set listings
          { listing-id: listing-id }
          (merge listing { credit-amount: (- (get credit-amount listing) credit-amount),
                          total-price: (* (- (get credit-amount listing) credit-amount) (get price-per-credit listing)) }))
    )
    
    ;; Record purchase
    (map-set user-purchases
      { buyer: tx-sender, listing-id: listing-id }
      { amount: credit-amount, price-paid: purchase-price, purchased-at: stacks-block-height }
    )
    
    ;; Update seller stats
    (match seller-stats
      existing-stats (map-set seller-sales
        { seller: (get seller listing) }
        { total-sold: (+ (get total-sold existing-stats) credit-amount),
          total-earnings: (+ (get total-earnings existing-stats) seller-amount) })
      (map-set seller-sales
        { seller: (get seller listing) }
        { total-sold: credit-amount, total-earnings: seller-amount })
    )
    
    ;; Update global stats
    (var-set total-volume (+ (var-get total-volume) purchase-price))
    (var-set total-transactions (+ (var-get total-transactions) u1))
    
    (ok credit-amount)
  )
)

;; Cancel an active listing
(define-public (cancel-listing (listing-id uint))
  (let ((listing (unwrap! (map-get? listings { listing-id: listing-id }) ERR_LISTING_NOT_FOUND))
        (seller-balance (default-to u0 (get balance (map-get? user-credits { owner: (get seller listing) })))))
    (asserts! (is-eq tx-sender (get seller listing)) ERR_NOT_AUTHORIZED)
    (asserts! (get is-active listing) ERR_LISTING_NOT_FOUND)
    
    ;; Return credits to seller
    (map-set user-credits
      { owner: (get seller listing) }
      { balance: (+ seller-balance (get credit-amount listing)) }
    )
    
    ;; Deactivate listing
    (map-set listings
      { listing-id: listing-id }
      (merge listing { is-active: false, credit-amount: u0 })
    )
    
    (ok true)
  )
)

;; Deposit credits to marketplace account
(define-public (deposit-credits (amount uint))
  (let ((current-balance (default-to u0 (get balance (map-get? user-credits { owner: tx-sender })))))
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; This would typically integrate with the carbon-registry contract
    ;; For now, we'll assume credits are transferred from external source
    (map-set user-credits
      { owner: tx-sender }
      { balance: (+ current-balance amount) }
    )
    (ok amount)
  )
)

;; Withdraw credits from marketplace account
(define-public (withdraw-credits (amount uint))
  (let ((current-balance (default-to u0 (get balance (map-get? user-credits { owner: tx-sender })))))
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= current-balance amount) ERR_INSUFFICIENT_CREDITS)
    
    (map-set user-credits
      { owner: tx-sender }
      { balance: (- current-balance amount) }
    )
    (ok amount)
  )
)

;; Update marketplace fee (admin only)
(define-public (update-marketplace-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender (var-get platform-admin)) ERR_NOT_AUTHORIZED)
    (asserts! (<= new-fee u1000) ERR_INVALID_AMOUNT) ;; Max 10% fee
    (var-set marketplace-fee new-fee)
    (ok new-fee)
  )
)

;; Update platform admin (admin only)
(define-public (update-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get platform-admin)) ERR_NOT_AUTHORIZED)
    (var-set platform-admin new-admin)
    (ok true)
  )
)

;; Read-only functions

;; Get listing details
(define-read-only (get-listing (listing-id uint))
  (map-get? listings { listing-id: listing-id })
)

;; Get user credit balance
(define-read-only (get-user-balance (user principal))
  (default-to u0 (get balance (map-get? user-credits { owner: user })))
)

;; Get seller statistics
(define-read-only (get-seller-stats (seller principal))
  (map-get? seller-sales { seller: seller })
)

;; Get purchase details
(define-read-only (get-purchase (buyer principal) (listing-id uint))
  (map-get? user-purchases { buyer: buyer, listing-id: listing-id })
)

;; Get marketplace fee
(define-read-only (get-marketplace-fee)
  (var-get marketplace-fee)
)

;; Get total listings created
(define-read-only (get-total-listings)
  (var-get listing-counter)
)

;; Get marketplace statistics
(define-read-only (get-marketplace-stats)
  {
    total-volume: (var-get total-volume),
    total-transactions: (var-get total-transactions),
    current-fee: (var-get marketplace-fee)
  }
)

;; Get platform admin
(define-read-only (get-admin)
  (var-get platform-admin)
)

;; Check if listing is active and not expired
(define-read-only (is-listing-available (listing-id uint))
  (match (map-get? listings { listing-id: listing-id })
    listing (and (get is-active listing)
                 (> (get expires-at listing) stacks-block-height)
                 (> (get credit-amount listing) u0))
    false
  )
)


