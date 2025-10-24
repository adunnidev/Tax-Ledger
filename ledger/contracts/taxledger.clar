;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-invalid-rate (err u104))
(define-constant err-already-filed (err u105))

;; Data Variables
(define-data-var transaction-counter uint u0)
(define-data-var default-tax-rate uint u1500) ;; 15%
(define-data-var filing-deadline uint u52560) ;; ~1 year in blocks
(define-data-var total-tax-collected uint u0)

;; Data Maps
(define-map taxpayers
    principal
    {
        total-income: uint,
        total-tax-owed: uint,
        total-tax-paid: uint,
        last-filing: uint,
        is-active: bool,
        tax-rate: uint
    }
)

(define-map transactions
    uint
    {
        taxpayer: principal,
        amount: uint,
        transaction-type: (string-ascii 32),
        tax-amount: uint,
        recorded-at: uint,
        is-taxable: bool,
        category: (string-ascii 64)
    }
)

(define-map tax-filings
    {taxpayer: principal, year: uint}
    {
        total-income: uint,
        total-tax: uint,
        filed-at: uint,
        is-verified: bool
    }
)

(define-map taxpayer-transactions
    principal
    (list 200 uint)
)

(define-map tax-brackets
    uint
    {
        min-income: uint,
        max-income: uint,
        rate: uint
    }
)

(define-map exemptions
    {taxpayer: principal, category: (string-ascii 64)}
    bool
)

;; Read-Only Functions
(define-read-only (get-taxpayer (taxpayer principal))
    (map-get? taxpayers taxpayer)
)

(define-read-only (get-transaction (tx-id uint))
    (map-get? transactions tx-id)
)

(define-read-only (get-tax-filing (taxpayer principal) (year uint))
    (map-get? tax-filings {taxpayer: taxpayer, year: year})
)

(define-read-only (get-taxpayer-transactions (taxpayer principal))
    (default-to (list) (map-get? taxpayer-transactions taxpayer))
)

(define-read-only (get-tax-bracket (bracket-id uint))
    (map-get? tax-brackets bracket-id)
)

(define-read-only (has-exemption (taxpayer principal) (category (string-ascii 64)))
    (default-to false (map-get? exemptions {taxpayer: taxpayer, category: category}))
)

(define-read-only (get-total-tax-collected)
    (var-get total-tax-collected)
)

(define-read-only (calculate-tax (amount uint) (rate uint))
    (ok (/ (* amount rate) u10000))
)

(define-read-only (get-tax-liability (taxpayer principal))
    (match (get-taxpayer taxpayer)
        taxpayer-data (ok (- (get total-tax-owed taxpayer-data) (get total-tax-paid taxpayer-data)))
        (err err-not-found)
    )
)

;; Private Functions
(define-private (add-to-taxpayer-transactions (taxpayer principal) (tx-id uint))
    (let ((current-list (default-to (list) (map-get? taxpayer-transactions taxpayer))))
        (map-set taxpayer-transactions taxpayer 
            (unwrap-panic (as-max-len? (append current-list tx-id) u200))
        )
    )
)

(define-private (determine-tax-rate (income uint))
    (if (<= income u1000000)
        u1000
        (if (<= income u5000000)
            u1500
            (if (<= income u10000000)
                u2000
                u2500
            )
        )
    )
)

;; Public Functions
(define-public (register-taxpayer)
    (begin
        (asserts! (is-none (get-taxpayer tx-sender)) err-unauthorized)
        
        (map-set taxpayers tx-sender {
            total-income: u0,
            total-tax-owed: u0,
            total-tax-paid: u0,
            last-filing: u0,
            is-active: true,
            tax-rate: (var-get default-tax-rate)
        })
        
        (ok true)
    )
)

(define-public (record-income 
    (amount uint) 
    (transaction-type (string-ascii 32))
    (category (string-ascii 64))
)
    (let (
        (tx-id (+ (var-get transaction-counter) u1))
        (taxpayer-data (unwrap! (get-taxpayer tx-sender) err-not-found))
        (is-exempt (has-exemption tx-sender category))
        (applicable-rate (if is-exempt u0 (get tax-rate taxpayer-data)))
        (tax-amount (unwrap! (calculate-tax amount applicable-rate) err-invalid-amount))
    )
        (map-set transactions tx-id {
            taxpayer: tx-sender,
            amount: amount,
            transaction-type: transaction-type,
            tax-amount: tax-amount,
            recorded-at: stacks-block-height,
            is-taxable: (not is-exempt),
            category: category
        })
        
        (map-set taxpayers tx-sender
            (merge taxpayer-data {
                total-income: (+ (get total-income taxpayer-data) amount),
                total-tax-owed: (+ (get total-tax-owed taxpayer-data) tax-amount)
            })
        )
        
        (add-to-taxpayer-transactions tx-sender tx-id)
        (var-set transaction-counter tx-id)
        
        (ok {
            transaction-id: tx-id,
            tax-amount: tax-amount,
            net-amount: (- amount tax-amount)
        })
    )
)

(define-public (pay-tax (amount uint))
    (let ((taxpayer-data (unwrap! (get-taxpayer tx-sender) err-not-found)))
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (<= amount (- (get total-tax-owed taxpayer-data) (get total-tax-paid taxpayer-data))) err-invalid-amount)
        
        (map-set taxpayers tx-sender
            (merge taxpayer-data {
                total-tax-paid: (+ (get total-tax-paid taxpayer-data) amount)
            })
        )
        
        (var-set total-tax-collected (+ (var-get total-tax-collected) amount))
        
        (ok true)
    )
)

(define-public (file-tax-return (year uint))
    (let ((taxpayer-data (unwrap! (get-taxpayer tx-sender) err-not-found)))
        (asserts! (is-none (get-tax-filing tx-sender year)) err-already-filed)
        
        (map-set tax-filings {taxpayer: tx-sender, year: year} {
            total-income: (get total-income taxpayer-data),
            total-tax: (get total-tax-owed taxpayer-data),
            filed-at: stacks-block-height,
            is-verified: false
        })
        
        (map-set taxpayers tx-sender
            (merge taxpayer-data {
                last-filing: stacks-block-height
            })
        )
        
        (ok true)
    )
)

(define-public (verify-filing (taxpayer principal) (year uint))
    (let ((filing (unwrap! (get-tax-filing taxpayer year) err-not-found)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set tax-filings {taxpayer: taxpayer, year: year}
            (merge filing {is-verified: true})
        )
        
        (ok true)
    )
)

(define-public (grant-exemption (taxpayer principal) (category (string-ascii 64)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set exemptions {taxpayer: taxpayer, category: category} true)
        
        (ok true)
    )
)

(define-public (revoke-exemption (taxpayer principal) (category (string-ascii 64)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-delete exemptions {taxpayer: taxpayer, category: category})
        
        (ok true)
    )
)

(define-public (update-tax-rate (taxpayer principal) (new-rate uint))
    (let ((taxpayer-data (unwrap! (get-taxpayer taxpayer) err-not-found)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-rate u5000) err-invalid-rate) ;; Max 50%
        
        (map-set taxpayers taxpayer
            (merge taxpayer-data {tax-rate: new-rate})
        )
        
        (ok true)
    )
)

(define-public (set-tax-bracket (bracket-id uint) (min-income uint) (max-income uint) (rate uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (< min-income max-income) err-invalid-amount)
        (asserts! (<= rate u5000) err-invalid-rate)
        
        (map-set tax-brackets bracket-id {
            min-income: min-income,
            max-income: max-income,
            rate: rate
        })
        
        (ok true)
    )
)

(define-public (update-default-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-rate u5000) err-invalid-rate)
        (var-set default-tax-rate new-rate)
        (ok true)
    )
)

(define-public (deactivate-taxpayer (taxpayer principal))
    (let ((taxpayer-data (unwrap! (get-taxpayer taxpayer) err-not-found)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set taxpayers taxpayer
            (merge taxpayer-data {is-active: false})
        )
        
        (ok true)
    )
)