;; BNS Marketplace Smart Contract
;; A decentralized marketplace for buying, selling, and managing Bitcoin Name Service domains

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-listed (err u102))
(define-constant err-not-listed (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-invalid-price (err u106))
(define-constant err-transfer-failed (err u107))
(define-constant err-already-exists (err u108))
(define-constant err-expired (err u109))
(define-constant err-invalid-bid (err u110))
(define-constant err-invalid-input (err u111))

;; Marketplace fee (2% = 200 basis points)
(define-constant marketplace-fee-bps u200)
(define-constant basis-points u10000)

;; Data Variables
(define-data-var platform-fee-address principal contract-owner)
(define-data-var total-sales uint u0)
(define-data-var paused bool false)

;; Data Maps
(define-map domain-owners { name: (string-ascii 48), namespace: (string-ascii 20) } { owner: principal, registered-at: uint })
(define-map listings { name: (string-ascii 48), namespace: (string-ascii 20) } { seller: principal, price: uint, listed-at: uint, expires-at: uint })
(define-map bids { name: (string-ascii 48), namespace: (string-ascii 20), bidder: principal } { amount: uint, placed-at: uint })
(define-map domain-metadata { name: (string-ascii 48), namespace: (string-ascii 20) } { description: (string-utf8 256), url: (optional (string-ascii 256)) })
(define-map user-listings principal (list 50 { name: (string-ascii 48), namespace: (string-ascii 20) }))

;; Read-only functions
(define-read-only (get-domain-owner (name (string-ascii 48)) (namespace (string-ascii 20)))
  (ok (map-get? domain-owners { name: name, namespace: namespace }))
)

(define-read-only (get-listing (name (string-ascii 48)) (namespace (string-ascii 20)))
  (ok (map-get? listings { name: name, namespace: namespace }))
)

(define-read-only (get-bid (name (string-ascii 48)) (namespace (string-ascii 20)) (bidder principal))
  (ok (map-get? bids { name: name, namespace: namespace, bidder: bidder }))
)

(define-read-only (get-domain-metadata (name (string-ascii 48)) (namespace (string-ascii 20)))
  (ok (map-get? domain-metadata { name: name, namespace: namespace }))
)

(define-read-only (get-user-listings (user principal))
  (ok (default-to (list) (map-get? user-listings user)))
)

(define-read-only (get-total-sales)
  (ok (var-get total-sales))
)

(define-read-only (is-paused)
  (ok (var-get paused))
)

(define-read-only (calculate-fees (price uint))
  (ok { marketplace-fee: (/ (* price marketplace-fee-bps) basis-points), seller-amount: (- price (/ (* price marketplace-fee-bps) basis-points)) })
)

;; Private functions
(define-private (is-owner-check (name (string-ascii 48)) (namespace (string-ascii 20)) (user principal))
  (match (map-get? domain-owners { name: name, namespace: namespace })
    domain-info (is-eq (get owner domain-info) user)
    false
  )
)

;; Public functions - Register domain
(define-public (register-domain (name (string-ascii 48)) (namespace (string-ascii 20)))
  (begin
    (asserts! (not (var-get paused)) err-owner-only)
    (asserts! (and (> (len name) u0) (> (len namespace) u0)) err-invalid-input)
    (asserts! (is-none (map-get? domain-owners { name: name, namespace: namespace })) err-already-exists)
    (ok (map-set domain-owners { name: name, namespace: namespace } { owner: tx-sender, registered-at: block-height }))
  )
)

;; Transfer domain
(define-public (transfer-domain (name (string-ascii 48)) (namespace (string-ascii 20)) (recipient principal))
  (begin
    (asserts! (and (> (len name) u0) (> (len namespace) u0)) err-invalid-input)
    (asserts! (is-owner-check name namespace tx-sender) err-unauthorized)
    (asserts! (is-none (map-get? listings { name: name, namespace: namespace })) err-already-listed)
    (ok (map-set domain-owners { name: name, namespace: namespace } { owner: recipient, registered-at: block-height }))
  )
)

;; List domain for sale
(define-public (list-domain (name (string-ascii 48)) (namespace (string-ascii 20)) (price uint) (duration uint))
  (begin
    (asserts! (not (var-get paused)) err-owner-only)
    (asserts! (and (> (len name) u0) (> (len namespace) u0)) err-invalid-input)
    (asserts! (is-owner-check name namespace tx-sender) err-unauthorized)
    (asserts! (> price u0) err-invalid-price)
    (asserts! (is-none (map-get? listings { name: name, namespace: namespace })) err-already-listed)
    (map-set listings { name: name, namespace: namespace } { seller: tx-sender, price: price, listed-at: block-height, expires-at: (+ block-height duration) })
    (map-set user-listings tx-sender (unwrap-panic (as-max-len? (append (default-to (list) (map-get? user-listings tx-sender)) { name: name, namespace: namespace }) u50)))
    (ok true)
  )
)

;; Update listing price
(define-public (update-listing (name (string-ascii 48)) (namespace (string-ascii 20)) (new-price uint))
  (let ((listing (unwrap! (map-get? listings { name: name, namespace: namespace }) err-not-listed)))
    (asserts! (is-eq tx-sender (get seller listing)) err-unauthorized)
    (asserts! (> new-price u0) err-invalid-price)
    (asserts! (< block-height (get expires-at listing)) err-expired)
    (ok (map-set listings { name: name, namespace: namespace } (merge listing { price: new-price })))
  )
)

;; Cancel listing
(define-public (cancel-listing (name (string-ascii 48)) (namespace (string-ascii 20)))
  (let ((listing (unwrap! (map-get? listings { name: name, namespace: namespace }) err-not-listed)))
    (asserts! (is-eq tx-sender (get seller listing)) err-unauthorized)
    (map-delete listings { name: name, namespace: namespace })
    (ok true)
  )
)

;; Buy domain
(define-public (buy-domain (name (string-ascii 48)) (namespace (string-ascii 20)))
  (let (
    (listing (unwrap! (map-get? listings { name: name, namespace: namespace }) err-not-listed))
    (price (get price listing))
    (seller (get seller listing))
    (fees (unwrap-panic (calculate-fees price)))
    (fee-amount (get marketplace-fee fees))
    (seller-proceeds (get seller-amount fees))
  )
    (asserts! (not (var-get paused)) err-owner-only)
    (asserts! (< block-height (get expires-at listing)) err-expired)
    (asserts! (not (is-eq tx-sender seller)) err-unauthorized)
    (try! (stx-transfer? seller-proceeds tx-sender seller))
    (try! (stx-transfer? fee-amount tx-sender (var-get platform-fee-address)))
    (map-set domain-owners { name: name, namespace: namespace } { owner: tx-sender, registered-at: block-height })
    (map-delete listings { name: name, namespace: namespace })
    (var-set total-sales (+ (var-get total-sales) u1))
    (ok true)
  )
)

;; Place bid
(define-public (place-bid (name (string-ascii 48)) (namespace (string-ascii 20)) (amount uint))
  (begin
    (asserts! (not (var-get paused)) err-owner-only)
    (asserts! (and (> (len name) u0) (> (len namespace) u0)) err-invalid-input)
    (asserts! (> amount u0) err-invalid-bid)
    (asserts! (not (is-owner-check name namespace tx-sender)) err-unauthorized)
    (ok (map-set bids { name: name, namespace: namespace, bidder: tx-sender } { amount: amount, placed-at: block-height }))
  )
)

;; Accept bid
(define-public (accept-bid (name (string-ascii 48)) (namespace (string-ascii 20)) (from-bidder principal))
  (let (
    (bid (unwrap! (map-get? bids { name: name, namespace: namespace, bidder: from-bidder }) err-not-found))
    (bid-amount (get amount bid))
    (fees (unwrap-panic (calculate-fees bid-amount)))
    (fee-amount (get marketplace-fee fees))
    (seller-proceeds (get seller-amount fees))
  )
    (asserts! (not (var-get paused)) err-owner-only)
    (asserts! (is-owner-check name namespace tx-sender) err-unauthorized)
    (try! (stx-transfer? seller-proceeds from-bidder tx-sender))
    (try! (stx-transfer? fee-amount from-bidder (var-get platform-fee-address)))
    (map-set domain-owners { name: name, namespace: namespace } { owner: from-bidder, registered-at: block-height })
    (map-delete bids { name: name, namespace: namespace, bidder: from-bidder })
    (map-delete listings { name: name, namespace: namespace })
    (var-set total-sales (+ (var-get total-sales) u1))
    (ok true)
  )
)

;; Cancel bid
(define-public (cancel-bid (name (string-ascii 48)) (namespace (string-ascii 20)))
  (let ((bid (unwrap! (map-get? bids { name: name, namespace: namespace, bidder: tx-sender }) err-not-found)))
    (ok (map-delete bids { name: name, namespace: namespace, bidder: tx-sender }))
  )
)

;; Set metadata
(define-public (set-metadata (name (string-ascii 48)) (namespace (string-ascii 20)) (desc (string-utf8 256)) (link (optional (string-ascii 256))))
  (begin
    (asserts! (and (> (len name) u0) (> (len namespace) u0)) err-invalid-input)
    (asserts! (is-owner-check name namespace tx-sender) err-unauthorized)
    (ok (map-set domain-metadata { name: name, namespace: namespace } { description: desc, url: link }))
  )
)

;; Admin - Set fee address
(define-public (set-fee-address (address principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set platform-fee-address address))
  )
)

;; Admin - Toggle pause
(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set paused (not (var-get paused))))
  )
)

;; Get domain info
(define-read-only (get-domain-info (name (string-ascii 48)) (namespace (string-ascii 20)))
  (ok {
    owner: (map-get? domain-owners { name: name, namespace: namespace }),
    listing: (map-get? listings { name: name, namespace: namespace }),
    metadata: (map-get? domain-metadata { name: name, namespace: namespace })
  })
)

;; Check if listed
(define-read-only (is-listed (name (string-ascii 48)) (namespace (string-ascii 20)))
  (ok (is-some (map-get? listings { name: name, namespace: namespace })))
)