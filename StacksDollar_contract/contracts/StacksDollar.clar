
;; title: StacksDollar
;; version: 1.0.0
;; summary: Synthetic Assets Protocol for Foreign Exchange Hedging
;; description: A smart contract that creates synthetic exposure to traditional assets
;;              and provides hedging instruments for foreign exchange volatility.

;; traits
(define-trait sip-010-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-name () (response (string-ascii 32) uint))
    (get-symbol () (response (string-ascii 32) uint))
    (get-decimals () (response uint uint))
    (get-balance (principal) (response uint uint))
    (get-total-supply () (response uint uint))
    (get-token-uri () (response (optional (string-utf8 256)) uint))
  )
)

;; token definitions
(define-fungible-token stacksdollar)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-TOKEN-OWNER (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-ORACLE-NOT-FOUND (err u104))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u105))
(define-constant ERR-POSITION-NOT-FOUND (err u106))
(define-constant ERR-LIQUIDATION-NOT-ALLOWED (err u107))
(define-constant ERR-INVALID-PRICE (err u108))

;; Collateralization ratio (150% = 15000 basis points)
(define-constant MIN-COLLATERAL-RATIO u15000)
(define-constant LIQUIDATION-RATIO u12000)
(define-constant BASIS-POINTS u10000)

;; Token info
(define-constant TOKEN-NAME "StacksDollar")
(define-constant TOKEN-SYMBOL "SUSD")
(define-constant TOKEN-DECIMALS u6)
(define-constant TOKEN-URI u"https://stacksdollar.com/token-metadata.json")

;; data vars
(define-data-var contract-paused bool false)
(define-data-var total-collateral uint u0)
(define-data-var liquidation-fee uint u500) ;; 5% in basis points
(define-data-var minting-fee uint u100) ;; 1% in basis points

;; data maps
;; Oracle price feeds for different assets
(define-map oracle-prices
  { asset: (string-ascii 10) }
  { 
    price: uint,
    last-updated: uint,
    oracle-address: principal
  }
)

;; User positions tracking collateral and minted synthetic assets
(define-map user-positions
  { user: principal, asset: (string-ascii 10) }
  {
    collateral-amount: uint,
    synthetic-amount: uint,
    last-updated: uint
  }
)

;; Authorized oracles
(define-map authorized-oracles
  { oracle: principal }
  { authorized: bool }
)

;; Asset configurations
(define-map asset-configs
  { asset: (string-ascii 10) }
  {
    enabled: bool,
    min-collateral: uint,
    liquidation-bonus: uint
  }
)

;; public functions

;; SIP-010 Implementation
(define-public (transfer (amount uint) (from principal) (to principal) (memo (optional (buff 34))))
  (begin
    (asserts! (or (is-eq from tx-sender) (is-eq from contract-caller)) ERR-NOT-TOKEN-OWNER)
    (ft-transfer? stacksdollar amount from to)
  )
)

(define-read-only (get-name)
  (ok TOKEN-NAME)
)

(define-read-only (get-symbol)
  (ok TOKEN-SYMBOL)
)

(define-read-only (get-decimals)
  (ok TOKEN-DECIMALS)
)

(define-read-only (get-balance (who principal))
  (ok (ft-get-balance stacksdollar who))
)

(define-read-only (get-total-supply)
  (ok (ft-get-supply stacksdollar))
)

(define-read-only (get-token-uri)
  (ok (some TOKEN-URI))
)

;; Oracle Management
(define-public (add-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (ok (map-set authorized-oracles { oracle: oracle } { authorized: true }))
  )
)

(define-public (remove-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (ok (map-delete authorized-oracles { oracle: oracle }))
  )
)

(define-public (update-price (asset (string-ascii 10)) (price uint))
  (let
    (
      (oracle-auth (default-to { authorized: false } 
        (map-get? authorized-oracles { oracle: tx-sender })))
    )
    (asserts! (get authorized oracle-auth) ERR-OWNER-ONLY)
    (asserts! (> price u0) ERR-INVALID-PRICE)
    (ok (map-set oracle-prices 
      { asset: asset }
      {
        price: price,
        last-updated: block-height,
        oracle-address: tx-sender
      }
    ))
  )
)

;; Asset Configuration
(define-public (configure-asset (asset (string-ascii 10)) (enabled bool) (min-collateral uint) (liquidation-bonus uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (ok (map-set asset-configs
      { asset: asset }
      {
        enabled: enabled,
        min-collateral: min-collateral,
        liquidation-bonus: liquidation-bonus
      }
    ))
  )
)

;; Core Protocol Functions
(define-public (mint-synthetic (asset (string-ascii 10)) (collateral-amount uint) (synthetic-amount uint))
  (let
    (
      (asset-config (unwrap! (map-get? asset-configs { asset: asset }) ERR-ORACLE-NOT-FOUND))
      (asset-price-data (unwrap! (map-get? oracle-prices { asset: asset }) ERR-ORACLE-NOT-FOUND))
      (asset-price (get price asset-price-data))
      (current-position (default-to 
        { collateral-amount: u0, synthetic-amount: u0, last-updated: u0 }
        (map-get? user-positions { user: tx-sender, asset: asset })))
      (new-collateral (+ (get collateral-amount current-position) collateral-amount))
      (new-synthetic (+ (get synthetic-amount current-position) synthetic-amount))
      (collateral-value (* collateral-amount asset-price))
      (synthetic-value (* synthetic-amount asset-price))
      (collateral-ratio (/ (* collateral-value BASIS-POINTS) synthetic-value))
      (fee-amount (/ (* synthetic-amount (var-get minting-fee)) BASIS-POINTS))
      (net-synthetic-amount (- synthetic-amount fee-amount))
    )
    (asserts! (not (var-get contract-paused)) ERR-OWNER-ONLY)
    (asserts! (get enabled asset-config) ERR-ORACLE-NOT-FOUND)
    (asserts! (> collateral-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> synthetic-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= collateral-ratio MIN-COLLATERAL-RATIO) ERR-INSUFFICIENT-COLLATERAL)
    
    ;; Transfer collateral from user (assuming STX for simplicity)
    (try! (stx-transfer? collateral-amount tx-sender (as-contract tx-sender)))
    
    ;; Update total collateral
    (var-set total-collateral (+ (var-get total-collateral) collateral-amount))
    
    ;; Update user position
    (map-set user-positions
      { user: tx-sender, asset: asset }
      {
        collateral-amount: new-collateral,
        synthetic-amount: new-synthetic,
        last-updated: block-height
      }
    )
    
    ;; Mint synthetic tokens
    (try! (ft-mint? stacksdollar net-synthetic-amount tx-sender))
    
    ;; Mint fee to contract owner
    (if (> fee-amount u0)
      (try! (ft-mint? stacksdollar fee-amount CONTRACT-OWNER))
      true
    )
    
    (ok { minted: net-synthetic-amount, fee: fee-amount })
  )
)

(define-public (burn-synthetic (asset (string-ascii 10)) (synthetic-amount uint))
  (let
    (
      (current-position (unwrap! (map-get? user-positions { user: tx-sender, asset: asset }) ERR-POSITION-NOT-FOUND))
      (asset-price-data (unwrap! (map-get? oracle-prices { asset: asset }) ERR-ORACLE-NOT-FOUND))
      (asset-price (get price asset-price-data))
      (current-synthetic (get synthetic-amount current-position))
      (current-collateral (get collateral-amount current-position))
      (new-synthetic (- current-synthetic synthetic-amount))
      (collateral-to-return (if (is-eq new-synthetic u0)
        current-collateral
        (/ (* synthetic-amount current-collateral) current-synthetic)))
    )
    (asserts! (not (var-get contract-paused)) ERR-OWNER-ONLY)
    (asserts! (>= current-synthetic synthetic-amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (>= (ft-get-balance stacksdollar tx-sender) synthetic-amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Burn synthetic tokens
    (try! (ft-burn? stacksdollar synthetic-amount tx-sender))
    
    ;; Update position
    (if (is-eq new-synthetic u0)
      (map-delete user-positions { user: tx-sender, asset: asset })
      (map-set user-positions
        { user: tx-sender, asset: asset }
        {
          collateral-amount: (- current-collateral collateral-to-return),
          synthetic-amount: new-synthetic,
          last-updated: block-height
        }
      )
    )
    
    ;; Return collateral
    (try! (as-contract (stx-transfer? collateral-to-return tx-sender tx-sender)))
    
    ;; Update total collateral
    (var-set total-collateral (- (var-get total-collateral) collateral-to-return))
    
    (ok collateral-to-return)
  )
)

(define-public (liquidate-position (user principal) (asset (string-ascii 10)))
  (let
    (
      (position (unwrap! (map-get? user-positions { user: user, asset: asset }) ERR-POSITION-NOT-FOUND))
      (asset-price-data (unwrap! (map-get? oracle-prices { asset: asset }) ERR-ORACLE-NOT-FOUND))
      (asset-price (get price asset-price-data))
      (collateral-amount (get collateral-amount position))
      (synthetic-amount (get synthetic-amount position))
      (collateral-value (* collateral-amount asset-price))
      (synthetic-value (* synthetic-amount asset-price))
      (collateral-ratio (/ (* collateral-value BASIS-POINTS) synthetic-value))
      (liquidation-bonus (/ (* collateral-amount (var-get liquidation-fee)) BASIS-POINTS))
      (collateral-to-liquidator (+ synthetic-amount liquidation-bonus))
    )
    (asserts! (not (var-get contract-paused)) ERR-OWNER-ONLY)
    (asserts! (< collateral-ratio LIQUIDATION-RATIO) ERR-LIQUIDATION-NOT-ALLOWED)
    (asserts! (>= (ft-get-balance stacksdollar tx-sender) synthetic-amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Liquidator pays synthetic tokens
    (try! (ft-burn? stacksdollar synthetic-amount tx-sender))
    
    ;; Remove position
    (map-delete user-positions { user: user, asset: asset })
    
    ;; Transfer collateral to liquidator
    (try! (as-contract (stx-transfer? collateral-to-liquidator tx-sender tx-sender)))
    
    ;; Update total collateral
    (var-set total-collateral (- (var-get total-collateral) collateral-amount))
    
    (ok { liquidated-collateral: collateral-amount, bonus: liquidation-bonus })
  )
)

;; Admin functions
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (ok (var-set contract-paused true))
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (ok (var-set contract-paused false))
  )
)

(define-public (set-liquidation-fee (fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (ok (var-set liquidation-fee fee))
  )
)

(define-public (set-minting-fee (fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (ok (var-set minting-fee fee))
  )
)

;; read only functions
(define-read-only (get-asset-price (asset (string-ascii 10)))
  (map-get? oracle-prices { asset: asset })
)

(define-read-only (get-user-position (user principal) (asset (string-ascii 10)))
  (map-get? user-positions { user: user, asset: asset })
)

(define-read-only (get-collateral-ratio (user principal) (asset (string-ascii 10)))
  (match (map-get? user-positions { user: user, asset: asset })
    position
    (match (map-get? oracle-prices { asset: asset })
      price-data
      (let
        (
          (collateral-amount (get collateral-amount position))
          (synthetic-amount (get synthetic-amount position))
          (asset-price (get price price-data))
          (collateral-value (* collateral-amount asset-price))
          (synthetic-value (* synthetic-amount asset-price))
        )
        (if (is-eq synthetic-value u0)
          (some u0)
          (some (/ (* collateral-value BASIS-POINTS) synthetic-value))
        )
      )
      none
    )
    none
  )
)

(define-read-only (is-liquidatable (user principal) (asset (string-ascii 10)))
  (match (get-collateral-ratio user asset)
    ratio (< ratio LIQUIDATION-RATIO)
    false
  )
)

(define-read-only (get-contract-info)
  {
    paused: (var-get contract-paused),
    total-collateral: (var-get total-collateral),
    liquidation-fee: (var-get liquidation-fee),
    minting-fee: (var-get minting-fee),
    min-collateral-ratio: MIN-COLLATERAL-RATIO,
    liquidation-ratio: LIQUIDATION-RATIO
  }
)

(define-read-only (is-oracle-authorized (oracle principal))
  (default-to false (get authorized (map-get? authorized-oracles { oracle: oracle })))
)

;; Initialize contract with default assets
(map-set asset-configs { asset: "USD" } { enabled: true, min-collateral: u1000000, liquidation-bonus: u500 })
(map-set asset-configs { asset: "EUR" } { enabled: true, min-collateral: u1000000, liquidation-bonus: u500 })
(map-set asset-configs { asset: "GBP" } { enabled: true, min-collateral: u1000000, liquidation-bonus: u500 })
(map-set asset-configs { asset: "JPY" } { enabled: true, min-collateral: u1000000, liquidation-bonus: u500 })

;; Add contract owner as initial oracle
(map-set authorized-oracles { oracle: CONTRACT-OWNER } { authorized: true })
