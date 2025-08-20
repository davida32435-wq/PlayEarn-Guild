;; Guild Token Contract
;; Clarity v2
;; Implements SIP-10 fungible token standard with deflationary mechanics, staking, and yield farming rewards.
;; Features: mint/burn/transfer with fees, approvals, staking with time-based rewards, admin controls.

(define-constant ERR-NOT-AUTHORIZED u100)
(define-constant ERR-INSUFFICIENT-BALANCE u101)
(define-constant ERR-INSUFFICIENT-STAKE u102)
(define-constant ERR-MAX-SUPPLY-REACHED u103)
(define-constant ERR-PAUSED u104)
(define-constant ERR-ZERO-ADDRESS u105)
(define-constant ERR-INVALID-AMOUNT u106)
(define-constant ERR-ALREADY-STAKED u107)
(define-constant ERR-NO-REWARDS u108)
(define-constant ERR-INSUFFICIENT-ALLOWANCE u109)
(define-constant ERR-LOCKUP-NOT-EXPIRED u110)

;; Token metadata (SIP-10 compliant)
(define-constant TOKEN-NAME "Guild Token")
(define-constant TOKEN-SYMBOL "GLD")
(define-constant TOKEN-DECIMALS u6)
(define-constant MAX-SUPPLY u1000000000000000) ;; 1B tokens with decimals

;; Deflationary fee: 0.5% burn on transfers
(define-constant TRANSFER-FEE-BASIS-POINTS u50) ;; 0.5% = 50 basis points
(define-constant BASIS-POINTS u10000)

;; Staking rewards: simple accrual per block
(define-constant REWARD-RATE-PER-BLOCK u100) ;; 100 micro-tokens per block per staked token
(define-constant MIN-LOCKUP-BLOCKS u144) ;; ~1 day assuming 10min blocks

;; Admin and contract state
(define-data-var admin principal tx-sender)
(define-data-var paused bool false)
(define-data-var total-supply uint u0)
(define-data-var reward-pool uint u0) ;; Pool for staking rewards

;; Balances, allowances, stakes
(define-map balances principal uint)
(define-map allowances { owner: principal, spender: principal } uint)
(define-map staked-balances principal uint)
(define-map stake-info principal { amount: uint, start-block: uint, last-claim-block: uint })

;; Private helper: is-admin
(define-private (is-admin)
  (is-eq tx-sender (var-get admin))
)

;; Private helper: ensure not paused
(define-private (ensure-not-paused)
  (asserts! (not (var-get paused)) (err ERR-PAUSED))
)

;; Private helper: calculate transfer fee and net amount
(define-private (calculate-transfer (amount uint))
  (let
    (
      (fee (/ (* amount TRANSFER-FEE-BASIS-POINTS) BASIS-POINTS))
      (net (- amount fee))
    )
    { fee: fee, net: net }
  )
)

;; Private helper: calculate accrued rewards
(define-private (calculate-rewards (account principal))
  (let
    (
      (info (default-to { amount: u0, start-block: u0, last-claim-block: u0 } (map-get? stake-info account)))
      (staked-amount (get amount info))
      (last-block (get last-claim-block info))
      (blocks-passed (- block-height last-block))
    )
    (if (> staked-amount u0)
      (* staked-amount (* blocks-passed REWARD-RATE-PER-BLOCK))
      u0
    )
  )
)

;; Transfer admin rights
(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-admin) (err ERR-NOT-AUTHORIZED))
    (asserts! (not (is-eq new-admin 'SP000000000000000000002Q6VF78)) (err ERR-ZERO-ADDRESS))
    (var-set admin new-admin)
    (print { event: "admin-transfer", new-admin: new-admin })
    (ok true)
  )
)

;; Pause/unpause the contract
(define-public (set-paused (pause bool))
  (begin
    (asserts! (is-admin) (err ERR-NOT-AUTHORIZED))
    (var-set paused pause)
    (print { event: "pause-set", paused: pause })
    (ok pause)
  )
)

;; Fund the reward pool (admin only)
(define-public (fund-rewards (amount uint))
  (begin
    (asserts! (is-admin) (err ERR-NOT-AUTHORIZED))
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (try! (transfer (var-get admin) amount))
    (var-set reward-pool (+ (var-get reward-pool) amount))
    (print { event: "rewards-funded", amount: amount })
    (ok true)
  )
)

;; Mint new tokens (SIP-10)
(define-public (mint (recipient principal) (amount uint))
  (begin
    (asserts! (is-admin) (err ERR-NOT-AUTHORIZED))
    (asserts! (not (is-eq recipient 'SP000000000000000000002Q6VF78)) (err ERR-ZERO-ADDRESS))
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (let ((new-supply (+ (var-get total-supply) amount)))
      (asserts! (<= new-supply MAX-SUPPLY) (err ERR-MAX-SUPPLY-REACHED))
      (map-set balances recipient (+ amount (default-to u0 (map-get? balances recipient))))
      (var-set total-supply new-supply)
      (print { event: "mint", recipient: recipient, amount: amount })
      (ok true)
    )
  )
)

;; Burn tokens (SIP-10)
(define-public (burn (amount uint))
  (begin
    (ensure-not-paused)
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (let ((balance (default-to u0 (map-get? balances tx-sender))))
      (asserts! (>= balance amount) (err ERR-INSUFFICIENT-BALANCE))
      (map-set balances tx-sender (- balance amount))
      (var-set total-supply (- (var-get total-supply) amount))
      (print { event: "burn", sender: tx-sender, amount: amount })
      (ok true)
    )
  )
)

;; Transfer tokens with deflationary fee (SIP-10)
(define-public (transfer (recipient principal) (amount uint))
  (begin
    (ensure-not-paused)
    (asserts! (not (is-eq recipient 'SP000000000000000000002Q6VF78)) (err ERR-ZERO-ADDRESS))
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (let
      (
        (sender-balance (default-to u0 (map-get? balances tx-sender)))
        (calc (calculate-transfer amount))
        (fee (get fee calc))
        (net (get net calc))
      )
      (asserts! (>= sender-balance amount) (err ERR-INSUFFICIENT-BALANCE))
      (map-set balances tx-sender (- sender-balance amount))
      (map-set balances recipient (+ net (default-to u0 (map-get? balances recipient))))
      (var-set total-supply (- (var-get total-supply) fee)) ;; Burn the fee
      (print { event: "transfer", sender: tx-sender, recipient: recipient, amount: net, fee: fee })
      (ok true)
    )
  )
)

;; Approve spender (SIP-10)
(define-public (approve (spender principal) (amount uint))
  (begin
    (ensure-not-paused)
    (asserts! (not (is-eq spender 'SP000000000000000000002Q6VF78)) (err ERR-ZERO-ADDRESS))
    (map-set allowances { owner: tx-sender, spender: spender } amount)
    (print { event: "approval", owner: tx-sender, spender: spender, amount: amount })
    (ok true)
  )
)

;; Transfer from (SIP-10)
(define-public (transfer-from (owner principal) (recipient principal) (amount uint))
  (begin
    (ensure-not-paused)
    (asserts! (not (is-eq recipient 'SP000000000000000000002Q6VF78)) (err ERR-ZERO-ADDRESS))
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (let
      (
        (owner-balance (default-to u0 (map-get? balances owner)))
        (allowance (default-to u0 (map-get? allowances { owner: owner, spender: tx-sender })))
        (calc (calculate-transfer amount))
        (fee (get fee calc))
        (net (get net calc))
      )
      (asserts! (>= owner-balance amount) (err ERR-INSUFFICIENT-BALANCE))
      (asserts! (>= allowance amount) (err ERR-INSUFFICIENT-ALLOWANCE))
      (map-set balances owner (- owner-balance amount))
      (map-set balances recipient (+ net (default-to u0 (map-get? balances recipient))))
      (map-set allowances { owner: owner, spender: tx-sender } (- allowance amount))
      (var-set total-supply (- (var-get total-supply) fee))
      (print { event: "transfer-from", owner: owner, spender: tx-sender, recipient: recipient, amount: net, fee: fee })
      (ok true)
    )
  )
)

;; Stake tokens for rewards
(define-public (stake (amount uint))
  (begin
    (ensure-not-paused)
    (asserts! (> amount u0) (err ERR-INVALID-AMOUNT))
    (let
      (
        (balance (default-to u0 (map-get? balances tx-sender)))
        (existing-stake (default-to { amount: u0, start-block: u0, last-claim-block: u0 } (map-get? stake-info tx-sender)))
      )
      (asserts! (>= balance amount) (err ERR-INSUFFICIENT-BALANCE))
      (asserts! (is-eq (get amount existing-stake) u0) (err ERR-ALREADY-STAKED)) ;; Simple: no additional staking if already staked
      (map-set balances tx-sender (- balance amount))
      (map-set staked-balances tx-sender amount)
      (map-set stake-info tx-sender { amount: amount, start-block: block-height, last-claim-block: block-height })
      (print { event: "stake", staker: tx-sender, amount: amount })
      (ok true)
    )
  )
)

;; Claim accrued rewards
(define-public (claim-rewards)
  (begin
    (ensure-not-paused)
    (let
      (
        (rewards (calculate-rewards tx-sender))
      )
      (asserts! (> rewards u0) (err ERR-NO-REWARDS))
      (asserts! (>= (var-get reward-pool) rewards) (err ERR-NO-REWARDS))
      (var-set reward-pool (- (var-get reward-pool) rewards))
      (map-set balances tx-sender (+ rewards (default-to u0 (map-get? balances tx-sender))))
      (map-set stake-info tx-sender (merge (unwrap-panic (map-get? stake-info tx-sender)) { last-claim-block: block-height }))
      (print { event: "claim-rewards", claimant: tx-sender, amount: rewards })
      (ok rewards)
    )
  )
)

;; Unstake tokens (after lockup)
(define-public (unstake)
  (begin
    (ensure-not-paused)
    (let
      (
        (info (unwrap-panic (map-get? stake-info tx-sender)))
        (amount (get amount info))
        (start-block (get start-block info))
        (rewards (calculate-rewards tx-sender))
      )
      (asserts! (> amount u0) (err ERR-INSUFFICIENT-STAKE))
      (asserts! (>= (- block-height start-block) MIN-LOCKUP-BLOCKS) (err ERR-LOCKUP-NOT-EXPIRED))
      ;; Claim any pending rewards
      (if (> rewards u0)
        (begin
          (asserts! (>= (var-get reward-pool) rewards) (err ERR-NO-REWARDS))
          (var-set reward-pool (- (var-get reward-pool) rewards))
          (map-set balances tx-sender (+ rewards (default-to u0 (map-get? balances tx-sender))))
        )
        false
      )
      (map-set staked-balances tx-sender u0)
      (map-delete stake-info tx-sender)
      (map-set balances tx-sender (+ amount (default-to u0 (map-get? balances tx-sender))))
      (print { event: "unstake", staker: tx-sender, amount: amount, rewards: rewards })
      (ok true)
    )
  )
)

;; Read-only: get name (SIP-10)
(define-read-only (get-name)
  (ok TOKEN-NAME)
)

;; Read-only: get symbol (SIP-10)
(define-read-only (get-symbol)
  (ok TOKEN-SYMBOL)
)

;; Read-only: get decimals (SIP-10)
(define-read-only (get-decimals)
  (ok TOKEN-DECIMALS)
)

;; Read-only: get balance (SIP-10)
(define-read-only (get-balance (account principal))
  (ok (default-to u0 (map-get? balances account)))
)

;; Read-only: get allowance
(define-read-only (get-allowance (owner principal) (spender principal))
  (ok (default-to u0 (map-get? allowances { owner: owner, spender: spender })))
)

;; Read-only: get staked balance
(define-read-only (get-staked-balance (account principal))
  (ok (default-to u0 (map-get? staked-balances account)))
)

;; Read-only: get accrued rewards
(define-read-only (get-accrued-rewards (account principal))
  (ok (calculate-rewards account))
)

;; Read-only: get total supply (SIP-10)
(define-read-only (get-total-supply)
  (ok (var-get total-supply))
)

;; Read-only: get reward pool
(define-read-only (get-reward-pool)
  (ok (var-get reward-pool))
)

;; Read-only: get admin
(define-read-only (get-admin)
  (ok (var-get admin))
)

;; Read-only: check if paused
(define-read-only (is-paused)
  (ok (var-get paused))
)