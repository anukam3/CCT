;; CrossChain Token (CCT) - A cross-chain compatible token implementation
;; This contract follows SIP-010 fungible token standard with cross-chain bridge functionality

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-TOKEN-OWNER (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-BRIDGE-PAUSED (err u104))
(define-constant ERR-UNAUTHORIZED-BRIDGE (err u105))
(define-constant ERR-INVALID-CHAIN (err u106))
(define-constant ERR-BRIDGE-LIMIT-EXCEEDED (err u107))

;; Token configuration
(define-constant TOKEN-NAME "CrossChain Token")
(define-constant TOKEN-SYMBOL "CCT")
(define-constant TOKEN-DECIMALS u8)
(define-constant INITIAL-SUPPLY u10000000000000000) ;; 100M tokens with 8 decimals

;; Define the fungible token
(define-fungible-token cct-token)

;; Data variables
(define-data-var token-uri (optional (string-utf8 256)) none)
(define-data-var bridge-paused bool false)
(define-data-var daily-bridge-limit uint u1000000000000000) ;; 10M tokens daily limit

;; Data maps
(define-map allowances {owner: principal, spender: principal} uint)
(define-map authorized-bridges principal bool)
(define-map bridge-transactions 
  {txid: (buff 32), target-chain: uint} 
  {sender: principal, recipient: (buff 64), amount: uint, timestamp: uint})
(define-map daily-bridge-volume {date: uint, target-chain: uint} uint)
(define-map supported-chains uint {name: (string-ascii 32), bridge-fee: uint, min-amount: uint})

;; Initialize contract
(ft-mint? cct-token INITIAL-SUPPLY CONTRACT-OWNER)

;; Add supported chains (example chains)
(map-set supported-chains u1 {name: "Ethereum", bridge-fee: u100000000, min-amount: u100000000})
(map-set supported-chains u2 {name: "Polygon", bridge-fee: u50000000, min-amount: u50000000})
(map-set supported-chains u3 {name: "BSC", bridge-fee: u30000000, min-amount: u50000000})

;; SIP-010 Standard Functions

(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (begin
    (asserts! (or (is-eq tx-sender sender) (is-eq contract-caller sender)) ERR-NOT-TOKEN-OWNER)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (ft-transfer? cct-token amount sender recipient)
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
  (ok (ft-get-balance cct-token who))
)

(define-read-only (get-total-supply)
  (ok (ft-get-supply cct-token))
)

(define-read-only (get-token-uri)
  (ok (var-get token-uri))
)

;; Cross-chain bridge functions

(define-public (bridge-out (amount uint) (recipient-chain uint) (recipient-address (buff 64)))
  (let (
    (sender tx-sender)
    (current-balance (ft-get-balance cct-token sender))
    (chain-info (unwrap! (map-get? supported-chains recipient-chain) ERR-INVALID-CHAIN))
    (bridge-fee (get bridge-fee chain-info))
    (min-amount (get min-amount chain-info))
    (total-amount (+ amount bridge-fee))
    (today (/ block-height u144)) ;; Approximate daily blocks
  )
    (asserts! (not (var-get bridge-paused)) ERR-BRIDGE-PAUSED)
    (asserts! (>= amount min-amount) ERR-INVALID-AMOUNT)
    (asserts! (>= current-balance total-amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Check daily bridge limit
    (let ((daily-volume (default-to u0 (map-get? daily-bridge-volume {date: today, target-chain: recipient-chain}))))
      (asserts! (<= (+ daily-volume amount) (var-get daily-bridge-limit)) ERR-BRIDGE-LIMIT-EXCEEDED)
      (map-set daily-bridge-volume {date: today, target-chain: recipient-chain} (+ daily-volume amount))
    )
    
    ;; Burn tokens from sender (including fee)
    (try! (ft-burn? cct-token total-amount sender))
    
    ;; Generate transaction ID (simplified)
    (let ((txid (unwrap-panic (as-max-len? (concat (unwrap-panic (to-consensus-buff? block-height)) 
                                                   (unwrap-panic (to-consensus-buff? tx-sender))) u32))))
      ;; Record bridge transaction
      (map-set bridge-transactions 
        {txid: txid, target-chain: recipient-chain}
        {sender: sender, recipient: recipient-address, amount: amount, timestamp: block-height})
      
      (print {
        action: "bridge-out",
        sender: sender,
        amount: amount,
        fee: bridge-fee,
        recipient-chain: recipient-chain,
        recipient-address: recipient-address,
        txid: txid
      })
      
      (ok true)
    )
  )
)

(define-public (bridge-in (amount uint) (sender-chain uint) (sender-address (buff 64)) (recipient principal) (txid (buff 32)))
  (begin
    (asserts! (default-to false (map-get? authorized-bridges tx-sender)) ERR-UNAUTHORIZED-BRIDGE)
    (asserts! (not (var-get bridge-paused)) ERR-BRIDGE-PAUSED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-some (map-get? supported-chains sender-chain)) ERR-INVALID-CHAIN)
    
    ;; Check if transaction already processed
    (asserts! (is-none (map-get? bridge-transactions {txid: txid, target-chain: sender-chain})) ERR-INVALID-AMOUNT)
    
    ;; Mint tokens to recipient
    (try! (ft-mint? cct-token amount recipient))
    
    ;; Record bridge transaction
    (map-set bridge-transactions 
      {txid: txid, target-chain: sender-chain}
      {sender: recipient, recipient: sender-address, amount: amount, timestamp: block-height})
    
    (print {
      action: "bridge-in",
      amount: amount,
      sender-chain: sender-chain,
      sender-address: sender-address,
      recipient: recipient,
      txid: txid
    })
    
    (ok true)
  )
)

;; Admin functions

(define-public (set-token-uri (value (optional (string-utf8 256))))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (var-set token-uri value)
    (ok true)
  )
)

(define-public (add-authorized-bridge (bridge-address principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (map-set authorized-bridges bridge-address true)
    (ok true)
  )
)

(define-public (remove-authorized-bridge (bridge-address principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (map-delete authorized-bridges bridge-address)
    (ok true)
  )
)

(define-public (pause-bridge)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (var-set bridge-paused true)
    (ok true)
  )
)

(define-public (unpause-bridge)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (var-set bridge-paused false)
    (ok true)
  )
)

(define-public (set-daily-bridge-limit (new-limit uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (var-set daily-bridge-limit new-limit)
    (ok true)
  )
)

(define-public (add-supported-chain (target-chain-id uint) (name (string-ascii 32)) (bridge-fee uint) (min-amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (map-set supported-chains target-chain-id {name: name, bridge-fee: bridge-fee, min-amount: min-amount})
    (ok true)
  )
)

;; Allowance functions (ERC-20 style)

(define-public (approve (spender principal) (amount uint))
  (begin
    (asserts! (not (is-eq tx-sender spender)) ERR-INVALID-AMOUNT)
    (map-set allowances {owner: tx-sender, spender: spender} amount)
    (print {action: "approve", owner: tx-sender, spender: spender, amount: amount})
    (ok true)
  )
)

(define-public (transfer-from (amount uint) (owner principal) (recipient principal) (memo (optional (buff 34))))
  (let ((allowance (unwrap! (map-get? allowances {owner: owner, spender: tx-sender}) ERR-NOT-TOKEN-OWNER)))
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= allowance amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (not (is-eq owner recipient)) ERR-INVALID-AMOUNT)
    (try! (ft-transfer? cct-token amount owner recipient))
    (map-set allowances {owner: owner, spender: tx-sender} (- allowance amount))
    (print {action: "transfer-from", owner: owner, spender: tx-sender, recipient: recipient, amount: amount})
    (ok true)
  )
)

(define-read-only (get-allowance (owner principal) (spender principal))
  (ok (default-to u0 (map-get? allowances {owner: owner, spender: spender})))
)

;; Read-only functions

(define-read-only (is-bridge-authorized (bridge-address principal))
  (default-to false (map-get? authorized-bridges bridge-address))
)

(define-read-only (is-bridge-paused)
  (var-get bridge-paused)
)

(define-read-only (get-daily-bridge-limit)
  (var-get daily-bridge-limit)
)

(define-read-only (get-bridge-transaction (txid (buff 32)) (target-chain uint))
  (map-get? bridge-transactions {txid: txid, target-chain: target-chain})
)

(define-read-only (get-supported-chain (target-chain uint))
  (map-get? supported-chains target-chain)
)

(define-read-only (get-daily-volume (date uint) (target-chain uint))
  (default-to u0 (map-get? daily-bridge-volume {date: date, target-chain: target-chain})))

(define-read-only (get-contract-owner)
  CONTRACT-OWNER
)