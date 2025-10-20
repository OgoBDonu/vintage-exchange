;; Vintage Collectibles Trading Platform - Authenticated Collectible Exchange
;; Enables secure trading of vintage items with authentication and provenance tracking

(define-constant AUTHENTICATION_AUTHORITY tx-sender)
(define-constant ERR_UNAUTHORIZED (err u4001))
(define-constant ERR_ITEM_NOT_FOUND (err u4002))
(define-constant ERR_DUPLICATE_ITEM (err u4003))
(define-constant ERR_INSUFFICIENT_BALANCE (err u4004))
(define-constant ERR_INVALID_PRICE (err u4005))
(define-constant ERR_SELF_PURCHASE (err u4006))
(define-constant ERR_SELLER_MISMATCH (err u4007))
(define-constant ERR_INVALID_INPUT (err u4008))
(define-constant ERR_OFFER_EXPIRED (err u4009))
(define-constant ERR_OFFER_INACTIVE (err u4010))

;; Vintage item listings
(define-map vintage-items uint {
    item-contract: principal,
    item-id: uint,
    seller-address: principal,
    reserve-price: uint,
    is-available: bool,
    authentication-block: uint
})

;; Collector purchase offers
(define-map collector-offers { item-id: uint, collector: principal } {
    offer-price: uint,
    expiration-block: uint,
    offer-active: bool
})

;; Seller transaction records
(define-map seller-records principal {
    items-sold: uint,
    total-revenue: uint,
    active-items: uint
})

;; Platform configuration
(define-data-var authentication-fee uint u350) ;; 3.5% in basis points
(define-data-var next-item-id uint u1)
(define-data-var total-platform-volume uint u0)

;; Enhanced security with strict validation
(define-public (authenticate-and-list (item-contract <vintage-item-trait>) (item-id uint) (reserve-price uint))
    (let ((listing-id (var-get next-item-id))
          (seller tx-sender)
          (contract-principal (contract-of item-contract)))
        
        ;; Comprehensive validation
        (asserts! (> reserve-price u0) ERR_INVALID_PRICE)
        (asserts! (<= reserve-price u8000000000) ERR_INVALID_PRICE)
        (asserts! (<= item-id u4294967295) ERR_INVALID_INPUT)
        (asserts! (not (is-some (map-get? vintage-items listing-id))) ERR_DUPLICATE_ITEM)
        
        ;; Verify seller owns item
        (asserts! (is-some (unwrap-panic (contract-call? item-contract get-owner item-id))) ERR_SELLER_MISMATCH)
        
        ;; Create authenticated listing
        (map-set vintage-items listing-id {
            item-contract: contract-principal,
            item-id: item-id,
            seller-address: seller,
            reserve-price: reserve-price,
            is-available: true,
            authentication-block: stacks-block-height
        })
        
        ;; Update seller records
        (let ((seller-record (default-to { items-sold: u0, total-revenue: u0, active-items: u0 }
                                          (map-get? seller-records seller))))
            (map-set seller-records seller
                (merge seller-record { active-items: (+ (get active-items seller-record) u1) }))
        )
        
        (var-set next-item-id (+ listing-id u1))
        (ok listing-id)
    ))

(define-public (purchase-vintage-item (listing-id uint))
    (let ((item (unwrap! (map-get? vintage-items listing-id) ERR_ITEM_NOT_FOUND))
          (buyer tx-sender)
          (price (get reserve-price item))
          (seller (get seller-address item))
          (fee (/ (* price (var-get authentication-fee)) u10000))
          (seller-payout (- price fee)))
        
        (asserts! (get is-available item) ERR_ITEM_NOT_FOUND)
        (asserts! (not (is-eq buyer seller)) ERR_SELF_PURCHASE)
        
        ;; Execute transaction
        (try! (stx-transfer? seller-payout buyer seller))
        (try! (stx-transfer? fee buyer AUTHENTICATION_AUTHORITY))
        
        ;; Update item status
        (map-set vintage-items listing-id (merge item { is-available: false }))
        
        ;; Update seller records
        (let ((seller-record (default-to { items-sold: u0, total-revenue: u0, active-items: u0 }
                                          (map-get? seller-records seller)))
              (buyer-record (default-to { items-sold: u0, total-revenue: u0, active-items: u0 }
                                        (map-get? seller-records buyer))))
            (map-set seller-records seller
                (merge seller-record {
                    items-sold: (+ (get items-sold seller-record) u1),
                    total-revenue: (+ (get total-revenue seller-record) price),
                    active-items: (- (get active-items seller-record) u1)
                }))
            (map-set seller-records buyer
                (merge buyer-record {
                    total-revenue: (+ (get total-revenue buyer-record) price)
                }))
        )
        
        (var-set total-platform-volume (+ (var-get total-platform-volume) price))
        (ok true)
    ))

(define-public (submit-collector-offer (listing-id uint) (offer-price uint) (validity-blocks uint))
    (let ((item (unwrap! (map-get? vintage-items listing-id) ERR_ITEM_NOT_FOUND))
          (collector tx-sender))
        
        (asserts! (> offer-price u0) ERR_INVALID_PRICE)
        (asserts! (<= offer-price u8000000000) ERR_INVALID_PRICE)
        (asserts! (> validity-blocks u0) ERR_INVALID_INPUT)
        (asserts! (<= validity-blocks u288000) ERR_INVALID_INPUT)
        
        (let ((expiration (+ stacks-block-height validity-blocks)))
            (asserts! (get is-available item) ERR_ITEM_NOT_FOUND)
            (asserts! (not (is-eq collector (get seller-address item))) ERR_SELF_PURCHASE)
            
            ;; Lock offer amount
            (try! (stx-transfer? offer-price collector (as-contract tx-sender)))
            
            ;; Record offer
            (map-set collector-offers { item-id: listing-id, collector: collector } {
                offer-price: offer-price,
                expiration-block: expiration,
                offer-active: true
            })
            
            (ok true)
        )
    ))

(define-public (accept-collector-offer (listing-id uint) (collector principal))
    (let ((item (unwrap! (map-get? vintage-items listing-id) ERR_ITEM_NOT_FOUND))
          (seller tx-sender)
          (offer-key { item-id: listing-id, collector: collector }))
        
        (asserts! (> listing-id u0) ERR_INVALID_INPUT)
        (asserts! (<= listing-id (var-get next-item-id)) ERR_INVALID_INPUT)
        
        (let ((offer (unwrap! (map-get? collector-offers offer-key) ERR_ITEM_NOT_FOUND))
              (amount (get offer-price offer))
              (fee (/ (* amount (var-get authentication-fee)) u10000))
              (seller-payout (- amount fee)))
            
            (asserts! (is-eq seller (get seller-address item)) ERR_UNAUTHORIZED)
            (asserts! (get is-available item) ERR_ITEM_NOT_FOUND)
            (asserts! (get offer-active offer) ERR_OFFER_INACTIVE)
            (asserts! (<= stacks-block-height (get expiration-block offer)) ERR_OFFER_EXPIRED)
            
            ;; Release from escrow
            (try! (as-contract (stx-transfer? seller-payout tx-sender seller)))
            (try! (as-contract (stx-transfer? fee tx-sender AUTHENTICATION_AUTHORITY)))
            
            ;; Update records
            (map-set vintage-items listing-id (merge item { is-available: false }))
            (map-set collector-offers offer-key (merge offer { offer-active: false }))
            
            (var-set total-platform-volume (+ (var-get total-platform-volume) amount))
            (ok true)
        )
    ))

(define-public (delist-vintage-item (listing-id uint))
    (let ((item (unwrap! (map-get? vintage-items listing-id) ERR_ITEM_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get seller-address item)) ERR_UNAUTHORIZED)
        (asserts! (get is-available item) ERR_ITEM_NOT_FOUND)
        
        (map-set vintage-items listing-id (merge item { is-available: false }))
        (ok true)
    ))

(define-public (reclaim-expired-collector-offer (listing-id uint))
    (let ((offer-key { item-id: listing-id, collector: tx-sender }))
        (asserts! (> listing-id u0) ERR_INVALID_INPUT)
        (asserts! (<= listing-id (var-get next-item-id)) ERR_INVALID_INPUT)
        
        (let ((offer (unwrap! (map-get? collector-offers offer-key) ERR_ITEM_NOT_FOUND)))
            (asserts! (get offer-active offer) ERR_OFFER_INACTIVE)
            (asserts! (> stacks-block-height (get expiration-block offer)) ERR_UNAUTHORIZED)
            
            (try! (as-contract (stx-transfer? (get offer-price offer) tx-sender tx-sender)))
            (map-set collector-offers offer-key (merge offer { offer-active: false }))
            (ok (get offer-price offer))
        )
    ))

(define-public (update-authentication-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender AUTHENTICATION_AUTHORITY) ERR_UNAUTHORIZED)
        (asserts! (<= new-fee u1000) ERR_INVALID_PRICE)
        (var-set authentication-fee new-fee)
        (ok new-fee)
    ))

;; Read-only functions
(define-read-only (get-vintage-item (listing-id uint))
    (map-get? vintage-items listing-id))

(define-read-only (get-collector-offer (listing-id uint) (collector principal))
    (map-get? collector-offers { item-id: listing-id, collector: collector }))

(define-read-only (get-seller-records (seller principal))
    (map-get? seller-records seller))

(define-read-only (get-authentication-fee)
    (var-get authentication-fee))

(define-read-only (get-platform-volume)
    (var-get total-platform-volume))

(define-read-only (calculate-authentication-fee (price uint))
    (let ((fee (/ (* price (var-get authentication-fee)) u10000)))
        {
            authentication-fee: fee,
            seller-payout: (- price fee)
        }
    ))

;; Vintage item trait
(define-trait vintage-item-trait
    (
        (get-owner (uint) (response (optional principal) uint))
        (transfer (uint principal principal) (response bool uint))
    ))
