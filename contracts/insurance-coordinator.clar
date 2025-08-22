;; Insurance Coordinator Contract
;; Manages insurance claims and coverage verification

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u500))
(define-constant ERR-CLAIM-NOT-FOUND (err u501))
(define-constant ERR-INVALID-STATUS (err u502))
(define-constant ERR-INVALID-INPUT (err u503))
(define-constant ERR-COVERAGE-EXPIRED (err u504))

;; Claim Status Constants
(define-constant CLAIM-PENDING u1)
(define-constant CLAIM-UNDER-REVIEW u2)
(define-constant CLAIM-APPROVED u3)
(define-constant CLAIM-DENIED u4)
(define-constant CLAIM-PAID u5)

;; Coverage Types
(define-constant COVERAGE-BASIC u1)
(define-constant COVERAGE-PREMIUM u2)
(define-constant COVERAGE-COMPREHENSIVE u3)

;; Data Variables
(define-data-var next-claim-id uint u1)
(define-data-var total-claims uint u0)
(define-data-var total-payouts uint u0)

;; Data Maps
(define-map insurance-policies
  { policy-holder: principal }
  {
    policy-number: (string-ascii 20),
    coverage-type: uint,
    coverage-limit: uint,
    deductible: uint,
    premium: uint,
    start-date: uint,
    end-date: uint,
    is-active: bool,
    claims-count: uint
  }
)

(define-map insurance-claims
  { claim-id: uint }
  {
    policy-holder: principal,
    request-id: uint,
    claim-amount: uint,
    incident-description: (string-ascii 300),
    status: uint,
    filed-at: uint,
    reviewed-at: (optional uint),
    approved-amount: (optional uint),
    denial-reason: (optional (string-ascii 100)),
    paid-at: (optional uint)
  }
)

(define-map coverage-details
  { coverage-type: uint }
  {
    name: (string-ascii 30),
    max-coverage: uint,
    deductible: uint,
    premium-rate: uint, ;; per block
    includes-towing: bool,
    includes-roadside: bool,
    includes-rental: bool
  }
)

(define-map claim-documents
  { claim-id: uint, document-type: (string-ascii 20) }
  {
    document-hash: (buff 32),
    uploaded-at: uint,
    verified: bool
  }
)

;; Public Functions

;; Initialize coverage types
(define-public (initialize-coverage-types)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Basic Coverage
    (map-set coverage-details
      { coverage-type: COVERAGE-BASIC }
      {
        name: "Basic Coverage",
        max-coverage: u10000000, ;; 10 STX
        deductible: u1000000, ;; 1 STX
        premium-rate: u100, ;; 0.0001 STX per block
        includes-towing: true,
        includes-roadside: true,
        includes-rental: false
      }
    )

    ;; Premium Coverage
    (map-set coverage-details
      { coverage-type: COVERAGE-PREMIUM }
      {
        name: "Premium Coverage",
        max-coverage: u25000000, ;; 25 STX
        deductible: u500000, ;; 0.5 STX
        premium-rate: u200, ;; 0.0002 STX per block
        includes-towing: true,
        includes-roadside: true,
        includes-rental: true
      }
    )

    ;; Comprehensive Coverage
    (map-set coverage-details
      { coverage-type: COVERAGE-COMPREHENSIVE }
      {
        name: "Comprehensive Coverage",
        max-coverage: u50000000, ;; 50 STX
        deductible: u0, ;; No deductible
        premium-rate: u400, ;; 0.0004 STX per block
        includes-towing: true,
        includes-roadside: true,
        includes-rental: true
      }
    )

    (ok true)
  )
)

;; Purchase insurance policy
(define-public (purchase-policy
  (policy-number (string-ascii 20))
  (coverage-type uint)
  (duration-blocks uint))
  (let
    (
      (coverage-data (unwrap! (map-get? coverage-details { coverage-type: coverage-type }) ERR-INVALID-INPUT))
      (premium-cost (* (get premium-rate coverage-data) duration-blocks))
    )
    (asserts! (> (len policy-number) u0) ERR-INVALID-INPUT)
    (asserts! (> duration-blocks u0) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? insurance-policies { policy-holder: tx-sender })) ERR-INVALID-INPUT)

    ;; Transfer premium payment
    (try! (stx-transfer? premium-cost tx-sender CONTRACT-OWNER))

    ;; Create policy
    (map-set insurance-policies
      { policy-holder: tx-sender }
      {
        policy-number: policy-number,
        coverage-type: coverage-type,
        coverage-limit: (get max-coverage coverage-data),
        deductible: (get deductible coverage-data),
        premium: premium-cost,
        start-date: block-height,
        end-date: (+ block-height duration-blocks),
        is-active: true,
        claims-count: u0
      }
    )

    (ok true)
  )
)

;; File insurance claim
(define-public (file-claim
  (request-id uint)
  (claim-amount uint)
  (incident-description (string-ascii 300)))
  (let
    (
      (claim-id (var-get next-claim-id))
      (policy-data (unwrap! (map-get? insurance-policies { policy-holder: tx-sender }) ERR-NOT-AUTHORIZED))
    )
    (asserts! (get is-active policy-data) ERR-COVERAGE-EXPIRED)
    (asserts! (<= block-height (get end-date policy-data)) ERR-COVERAGE-EXPIRED)
    (asserts! (> claim-amount u0) ERR-INVALID-INPUT)
    (asserts! (> (len incident-description) u0) ERR-INVALID-INPUT)
    (asserts! (<= claim-amount (get coverage-limit policy-data)) ERR-INVALID-INPUT)

    ;; Create claim
    (map-set insurance-claims
      { claim-id: claim-id }
      {
        policy-holder: tx-sender,
        request-id: request-id,
        claim-amount: claim-amount,
        incident-description: incident-description,
        status: CLAIM-PENDING,
        filed-at: block-height,
        reviewed-at: none,
        approved-amount: none,
        denial-reason: none,
        paid-at: none
      }
    )

    ;; Update counters
    (var-set next-claim-id (+ claim-id u1))
    (var-set total-claims (+ (var-get total-claims) u1))

    ;; Update policy claims count
    (map-set insurance-policies
      { policy-holder: tx-sender }
      (merge policy-data { claims-count: (+ (get claims-count policy-data) u1) })
    )

    (ok claim-id)
  )
)

;; Review claim (admin function)
(define-public (review-claim (claim-id uint) (approved bool) (approved-amount (optional uint)) (denial-reason (optional (string-ascii 100))))
  (let
    (
      (claim-data (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status claim-data) CLAIM-PENDING) ERR-INVALID-STATUS)

    (if approved
      ;; Approve claim
      (map-set insurance-claims
        { claim-id: claim-id }
        (merge claim-data
          {
            status: CLAIM-APPROVED,
            reviewed-at: (some block-height),
            approved-amount: approved-amount
          }
        )
      )
      ;; Deny claim
      (map-set insurance-claims
        { claim-id: claim-id }
        (merge claim-data
          {
            status: CLAIM-DENIED,
            reviewed-at: (some block-height),
            denial-reason: denial-reason
          }
        )
      )
    )

    (ok true)
  )
)

;; Process claim payment
(define-public (process-payment (claim-id uint))
  (let
    (
      (claim-data (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND))
      (policy-data (unwrap! (map-get? insurance-policies { policy-holder: (get policy-holder claim-data) }) ERR-NOT-AUTHORIZED))
      (payout-amount (unwrap! (get approved-amount claim-data) ERR-INVALID-STATUS))
      (final-amount (if (> payout-amount (get deductible policy-data))
                      (- payout-amount (get deductible policy-data))
                      u0))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status claim-data) CLAIM-APPROVED) ERR-INVALID-STATUS)
    (asserts! (> final-amount u0) ERR-INVALID-INPUT)

    ;; Transfer payment to policy holder
    (try! (stx-transfer? final-amount CONTRACT-OWNER (get policy-holder claim-data)))

    ;; Update claim status
    (map-set insurance-claims
      { claim-id: claim-id }
      (merge claim-data
        {
          status: CLAIM-PAID,
          paid-at: (some block-height)
        }
      )
    )

    ;; Update total payouts
    (var-set total-payouts (+ (var-get total-payouts) final-amount))

    (ok final-amount)
  )
)

;; Upload claim document
(define-public (upload-document
  (claim-id uint)
  (document-type (string-ascii 20))
  (document-hash (buff 32)))
  (let
    (
      (claim-data (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get policy-holder claim-data)) ERR-NOT-AUTHORIZED)
    (asserts! (> (len document-type) u0) ERR-INVALID-INPUT)

    (map-set claim-documents
      { claim-id: claim-id, document-type: document-type }
      {
        document-hash: document-hash,
        uploaded-at: block-height,
        verified: false
      }
    )

    (ok true)
  )
)

;; Read-only functions

(define-read-only (get-policy (policy-holder principal))
  (map-get? insurance-policies { policy-holder: policy-holder })
)

(define-read-only (get-claim (claim-id uint))
  (map-get? insurance-claims { claim-id: claim-id })
)

(define-read-only (get-coverage-details (coverage-type uint))
  (map-get? coverage-details { coverage-type: coverage-type })
)

(define-read-only (get-claim-document (claim-id uint) (document-type (string-ascii 20)))
  (map-get? claim-documents { claim-id: claim-id, document-type: document-type })
)

(define-read-only (get-total-claims)
  (var-get total-claims)
)

(define-read-only (get-total-payouts)
  (var-get total-payouts)
)

;; Check if policy is valid and active
(define-read-only (is-policy-valid (policy-holder principal))
  (match (map-get? insurance-policies { policy-holder: policy-holder })
    policy-data
      (and
        (get is-active policy-data)
        (<= block-height (get end-date policy-data))
      )
    false
  )
)

;; Calculate remaining coverage
(define-read-only (get-remaining-coverage (policy-holder principal))
  (match (map-get? insurance-policies { policy-holder: policy-holder })
    policy-data
      (some (get coverage-limit policy-data))
    none
  )
)
