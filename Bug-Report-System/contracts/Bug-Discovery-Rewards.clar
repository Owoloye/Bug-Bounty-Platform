;; Bug Bounty Smart Contract
;; A decentralized platform for managing security bug bounties

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-already-paid (err u106))
(define-constant err-invalid-severity (err u107))
(define-constant err-invalid-amount (err u108))
(define-constant err-bug-not-approved (err u109))
(define-constant err-cannot-verify-own (err u110))
(define-constant err-invalid-input (err u111))
(define-constant err-invalid-principal (err u112))

;; Bug severity levels
(define-constant severity-critical u4)
(define-constant severity-high u3)
(define-constant severity-medium u2)
(define-constant severity-low u1)

;; Bug status
(define-constant status-submitted u1)
(define-constant status-under-review u2)
(define-constant status-approved u3)
(define-constant status-rejected u4)
(define-constant status-paid u5)

;; Data Variables
(define-data-var bug-counter uint u0)
(define-data-var contract-paused bool false)
(define-data-var min-bounty-amount uint u1000000) ;; 1 STX in microSTX

;; Bounty rewards by severity (in microSTX)
(define-data-var critical-bounty uint u50000000) ;; 50 STX
(define-data-var high-bounty uint u20000000)     ;; 20 STX
(define-data-var medium-bounty uint u5000000)    ;; 5 STX
(define-data-var low-bounty uint u1000000)       ;; 1 STX

;; Data Maps
;; Bug reports
(define-map bugs
    { bug-id: uint }
    {
        reporter: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        severity: uint,
        status: uint,
        bounty-amount: uint,
        verifier: (optional principal),
        submitted-at: uint,
        verified-at: (optional uint),
        paid-at: (optional uint)
    }
)

;; Authorized verifiers (admins who can approve bugs)
(define-map verifiers
    { verifier: principal }
    { authorized: bool }
)

;; Reporter statistics
(define-map reporter-stats
    { reporter: principal }
    {
        total-bugs: uint,
        approved-bugs: uint,
        total-earned: uint
    }
)

;; Contract balance tracking
(define-map contract-funds
    { fund-type: (string-ascii 20) }
    { amount: uint }
)

;; Private Functions

;; Get bounty amount based on severity
(define-private (get-bounty-by-severity (severity uint))
    (if (is-eq severity severity-critical)
        (var-get critical-bounty)
        (if (is-eq severity severity-high)
            (var-get high-bounty)
            (if (is-eq severity severity-medium)
                (var-get medium-bounty)
                (if (is-eq severity severity-low)
                    (var-get low-bounty)
                    u0
                )
            )
        )
    )
)

;; Validate severity level
(define-private (is-valid-severity (severity uint))
    (or
        (is-eq severity severity-critical)
        (or
            (is-eq severity severity-high)
            (or
                (is-eq severity severity-medium)
                (is-eq severity severity-low)
            )
        )
    )
)

;; Validate principal is not contract or standard principal
(define-private (is-valid-principal (address principal))
    (and
        (not (is-eq address (as-contract tx-sender)))
        (is-standard address)
    )
)

;; Validate string is not empty
(define-private (is-valid-string (str (string-ascii 100)))
    (> (len str) u0)
)

;; Validate description is not empty
(define-private (is-valid-description (desc (string-ascii 500)))
    (> (len desc) u0)
)

;; Validate bug-id exists and is within valid range
(define-private (is-valid-bug-id (bug-id uint))
    (and
        (> bug-id u0)
        (<= bug-id (var-get bug-counter))
    )
)

;; Update reporter statistics
(define-private (update-reporter-stats (reporter principal) (approved bool) (amount uint))
    (let
        (
            (current-stats (default-to
                { total-bugs: u0, approved-bugs: u0, total-earned: u0 }
                (map-get? reporter-stats { reporter: reporter })
            ))
        )
        (map-set reporter-stats
            { reporter: reporter }
            {
                total-bugs: (+ (get total-bugs current-stats) u1),
                approved-bugs: (if approved
                    (+ (get approved-bugs current-stats) u1)
                    (get approved-bugs current-stats)
                ),
                total-earned: (+ (get total-earned current-stats) amount)
            }
        )
    )
)

;; Public Functions

;; Initialize contract with verifiers
(define-public (add-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-valid-principal verifier) err-invalid-principal)
        (asserts! (not (is-eq verifier contract-owner)) err-invalid-principal)
        (ok (map-set verifiers { verifier: verifier } { authorized: true }))
    )
)

;; Remove verifier
(define-public (remove-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-valid-principal verifier) err-invalid-principal)
        (ok (map-set verifiers { verifier: verifier } { authorized: false }))
    )
)

;; Submit a bug report
(define-public (submit-bug (title (string-ascii 100)) (description (string-ascii 500)) (severity uint))
    (let
        (
            (bug-id (+ (var-get bug-counter) u1))
            (bounty-amount (get-bounty-by-severity severity))
        )
        (asserts! (not (var-get contract-paused)) err-invalid-status)
        (asserts! (is-valid-string title) err-invalid-input)
        (asserts! (is-valid-description description) err-invalid-input)
        (asserts! (is-valid-severity severity) err-invalid-severity)
        (asserts! (> bounty-amount u0) err-invalid-amount)
        
        ;; Create bug entry
        (map-set bugs
            { bug-id: bug-id }
            {
                reporter: tx-sender,
                title: title,
                description: description,
                severity: severity,
                status: status-submitted,
                bounty-amount: bounty-amount,
                verifier: none,
                submitted-at: stacks-block-height,
                verified-at: none,
                paid-at: none
            }
        )
        
        ;; Update counter
        (var-set bug-counter bug-id)
        
        ;; Update reporter stats
        (update-reporter-stats tx-sender false u0)
        
        (ok bug-id)
    )
)

;; Move bug to under review
(define-public (mark-under-review (bug-id uint))
    (let
        (
            (bug (unwrap! (map-get? bugs { bug-id: bug-id }) err-not-found))
            (is-verifier (default-to false (get authorized (map-get? verifiers { verifier: tx-sender }))))
        )
        (asserts! (is-valid-bug-id bug-id) err-invalid-input)
        (asserts! (or (is-eq tx-sender contract-owner) is-verifier) err-unauthorized)
        (asserts! (is-eq (get status bug) status-submitted) err-invalid-status)
        
        (ok (map-set bugs
            { bug-id: bug-id }
            (merge bug { status: status-under-review })
        ))
    )
)

;; Approve bug and set final bounty amount
(define-public (approve-bug (bug-id uint) (final-bounty uint))
    (let
        (
            (bug (unwrap! (map-get? bugs { bug-id: bug-id }) err-not-found))
            (is-verifier (default-to false (get authorized (map-get? verifiers { verifier: tx-sender }))))
        )
        (asserts! (is-valid-bug-id bug-id) err-invalid-input)
        (asserts! (or (is-eq tx-sender contract-owner) is-verifier) err-unauthorized)
        (asserts! (not (is-eq tx-sender (get reporter bug))) err-cannot-verify-own)
        (asserts! (or (is-eq (get status bug) status-submitted) (is-eq (get status bug) status-under-review)) err-invalid-status)
        (asserts! (>= final-bounty (var-get min-bounty-amount)) err-invalid-amount)
        
        (ok (map-set bugs
            { bug-id: bug-id }
            (merge bug {
                status: status-approved,
                bounty-amount: final-bounty,
                verifier: (some tx-sender),
                verified-at: (some stacks-block-height)
            })
        ))
    )
)

;; Reject bug
(define-public (reject-bug (bug-id uint))
    (let
        (
            (bug (unwrap! (map-get? bugs { bug-id: bug-id }) err-not-found))
            (is-verifier (default-to false (get authorized (map-get? verifiers { verifier: tx-sender }))))
        )
        (asserts! (is-valid-bug-id bug-id) err-invalid-input)
        (asserts! (or (is-eq tx-sender contract-owner) is-verifier) err-unauthorized)
        (asserts! (not (is-eq tx-sender (get reporter bug))) err-cannot-verify-own)
        (asserts! (or (is-eq (get status bug) status-submitted) (is-eq (get status bug) status-under-review)) err-invalid-status)
        
        (ok (map-set bugs
            { bug-id: bug-id }
            (merge bug {
                status: status-rejected,
                verifier: (some tx-sender),
                verified-at: (some stacks-block-height)
            })
        ))
    )
)

;; Pay bounty to reporter
(define-public (pay-bounty (bug-id uint))
    (let
        (
            (bug (unwrap! (map-get? bugs { bug-id: bug-id }) err-not-found))
            (bounty-amount (get bounty-amount bug))
            (reporter (get reporter bug))
        )
        (asserts! (is-valid-bug-id bug-id) err-invalid-input)
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status bug) status-approved) err-bug-not-approved)
        (asserts! (is-none (get paid-at bug)) err-already-paid)
        (asserts! (is-valid-principal reporter) err-invalid-principal)
        
        ;; Transfer bounty to reporter
        (try! (stx-transfer? bounty-amount (as-contract tx-sender) reporter))
        
        ;; Update bug status
        (map-set bugs
            { bug-id: bug-id }
            (merge bug {
                status: status-paid,
                paid-at: (some stacks-block-height)
            })
        )
        
        ;; Update reporter stats
        (update-reporter-stats reporter true bounty-amount)
        
        (ok true)
    )
)

;; Fund the contract
(define-public (fund-contract (amount uint))
    (begin
        (asserts! (> amount u0) err-invalid-amount)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (ok true)
    )
)

;; Withdraw funds (owner only)
(define-public (withdraw-funds (amount uint) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (is-valid-principal recipient) err-invalid-principal)
        (asserts! (<= amount (stx-get-balance (as-contract tx-sender))) err-insufficient-funds)
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        (ok true)
    )
)

;; Update bounty amounts
(define-public (update-bounty-amount (severity uint) (amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-valid-severity severity) err-invalid-severity)
        (asserts! (>= amount (var-get min-bounty-amount)) err-invalid-amount)
        
        (if (is-eq severity severity-critical)
            (ok (var-set critical-bounty amount))
            (if (is-eq severity severity-high)
                (ok (var-set high-bounty amount))
                (if (is-eq severity severity-medium)
                    (ok (var-set medium-bounty amount))
                    (ok (var-set low-bounty amount))
                )
            )
        )
    )
)

;; Pause/unpause contract
(define-public (set-contract-paused (paused bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set contract-paused paused))
    )
)

;; Update minimum bounty amount
(define-public (set-min-bounty (amount uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> amount u0) err-invalid-amount)
        (ok (var-set min-bounty-amount amount))
    )
)

;; Read-only Functions

;; Get bug details
(define-read-only (get-bug (bug-id uint))
    (map-get? bugs { bug-id: bug-id })
)

;; Get reporter statistics
(define-read-only (get-reporter-stats (reporter principal))
    (map-get? reporter-stats { reporter: reporter })
)

;; Check if address is verifier
(define-read-only (is-verifier (address principal))
    (default-to false (get authorized (map-get? verifiers { verifier: address })))
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (ok contract-owner)
)

;; Get total bugs submitted
(define-read-only (get-bug-count)
    (ok (var-get bug-counter))
)

;; Get contract status
(define-read-only (is-contract-paused)
    (ok (var-get contract-paused))
)

;; Get bounty amounts
(define-read-only (get-bounty-amounts)
    (ok {
        critical: (var-get critical-bounty),
        high: (var-get high-bounty),
        medium: (var-get medium-bounty),
        low: (var-get low-bounty)
    })
)

;; Get minimum bounty
(define-read-only (get-min-bounty)
    (ok (var-get min-bounty-amount))
)

;; Get contract balance
(define-read-only (get-contract-balance)
    (ok (stx-get-balance (as-contract tx-sender)))
)