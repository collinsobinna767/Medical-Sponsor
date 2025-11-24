;; Decentralized Medical Treatment Crowdfunding Platform Contract
;; Enables transparent healthcare fundraising with automated fund distribution,
;; contributor tracking, medical verification workflows, and refund mechanisms
;; for unsuccessful campaigns

;; Access control and validation error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-CAMPAIGN-NOT-FOUND (err u101))
(define-constant ERR-CAMPAIGN-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-GOAL-AMOUNT (err u103))
(define-constant ERR-INVALID-DURATION (err u104))
(define-constant ERR-CAMPAIGN-EXPIRED (err u105))
(define-constant ERR-CAMPAIGN-NOT-ACTIVE (err u106))
(define-constant ERR-INSUFFICIENT-FUNDS (err u107))
(define-constant ERR-INVALID-AMOUNT (err u108))
(define-constant ERR-WITHDRAWAL-NOT-ALLOWED (err u109))
(define-constant ERR-REFUND-NOT-AVAILABLE (err u110))
(define-constant ERR-ALREADY-CONTRIBUTED (err u111))
(define-constant ERR-NO-CONTRIBUTION-FOUND (err u112))
(define-constant ERR-GOAL-ALREADY-REACHED (err u113))
(define-constant ERR-INVALID-VERIFICATION-STATUS (err u114))
(define-constant ERR-INVALID-STRING-INPUT (err u115))

;; Platform governance
(define-constant platform-administrator tx-sender)

;; Campaign financial constraints
(define-constant min-funding-goal u1000000)
(define-constant max-funding-goal u1000000000000)
(define-constant min-duration-blocks u144)
(define-constant max-duration-blocks u144000)

;; Campaign lifecycle status codes
(define-constant status-active u1)
(define-constant status-funded u2)
(define-constant status-expired u3)
(define-constant status-cancelled u4)

;; Medical verification status codes
(define-constant verification-pending u1)
(define-constant verification-approved u2)
(define-constant verification-rejected u3)

;; Primary campaign storage with comprehensive metadata
(define-map fundraising-campaigns 
  { campaign-id: uint }
  {
    beneficiary-address: principal,
    title: (string-ascii 100),
    medical-case-description: (string-ascii 500),
    target-amount: uint,
    raised-amount: uint,
    start-block: uint,
    end-block: uint,
    status: uint,
    verification-state: uint,
    backer-count: uint,
    withdrawal-count: uint
  }
)

;; Individual contribution records for transparency and refunds
(define-map contributor-ledger
  { campaign-id: uint, backer-address: principal }
  { donated-amount: uint, donation-block: uint }
)

;; Campaign creator's portfolio tracking
(define-map creator-portfolio
  { creator-address: principal }
  { campaign-ids: (list 50 uint) }
)

;; Contributor activity metrics across platform
(define-map backer-metrics
  { backer-address: principal }
  { lifetime-donations: uint, campaigns-supported: uint }
)

;; Global platform state variables
(define-data-var total-campaigns-created uint u0)
(define-data-var total-platform-funds uint u0)
(define-data-var platform-fee-basis-points uint u250)
(define-data-var next-campaign-id uint u1)
(define-data-var event-log-counter uint u0)

;; Validates campaign title meets length requirements
(define-private (is-valid-title (title-string (string-ascii 100)))
  (let ((string-length (len title-string)))
    (and (> string-length u0) (<= string-length u100))
  )
)

;; Validates medical case description meets length requirements
(define-private (is-valid-description (description-string (string-ascii 500)))
  (let ((string-length (len description-string)))
    (and (> string-length u0) (<= string-length u500))
  )
)

;; Checks campaign existence in storage
(define-private (campaign-exists (campaign-id uint))
  (is-some (map-get? fundraising-campaigns { campaign-id: campaign-id }))
)

;; Creates new medical fundraising campaign with full validation
(define-public (create-campaign 
    (title (string-ascii 100))
    (medical-case-description (string-ascii 500))
    (target-amount uint)
    (duration-in-blocks uint))
  (let (
    (new-id (var-get next-campaign-id))
    (current-block block-height)
  )
    ;; Validate string inputs
    (asserts! (is-valid-title title) ERR-INVALID-STRING-INPUT)
    (asserts! (is-valid-description medical-case-description) ERR-INVALID-STRING-INPUT)
    
    ;; Validate financial parameters
    (asserts! (>= target-amount min-funding-goal) ERR-INVALID-GOAL-AMOUNT)
    (asserts! (<= target-amount max-funding-goal) ERR-INVALID-GOAL-AMOUNT)
    (asserts! (>= duration-in-blocks min-duration-blocks) ERR-INVALID-DURATION)
    (asserts! (<= duration-in-blocks max-duration-blocks) ERR-INVALID-DURATION)
    
    ;; Ensure unique campaign ID
    (asserts! (is-none (map-get? fundraising-campaigns { campaign-id: new-id })) 
              ERR-CAMPAIGN-ALREADY-EXISTS)
    
    ;; Initialize campaign record
    (map-set fundraising-campaigns 
      { campaign-id: new-id }
      {
        beneficiary-address: tx-sender,
        title: title,
        medical-case-description: medical-case-description,
        target-amount: target-amount,
        raised-amount: u0,
        start-block: current-block,
        end-block: (+ current-block duration-in-blocks),
        status: status-active,
        verification-state: verification-pending,
        backer-count: u0,
        withdrawal-count: u0
      }
    )
    
    ;; Update creator portfolio
    (let (
      (existing-campaigns (default-to (list) 
        (get campaign-ids (map-get? creator-portfolio { creator-address: tx-sender }))))
    )
      (map-set creator-portfolio
        { creator-address: tx-sender }
        { campaign-ids: (unwrap! (as-max-len? (append existing-campaigns new-id) u50)
                                ERR-INVALID-AMOUNT) }
      )
    )
    
    ;; Update global counters
    (var-set total-campaigns-created (+ (var-get total-campaigns-created) u1))
    (var-set next-campaign-id (+ new-id u1))
    
    (ok new-id)
  )
)

;; Processes donation to active campaign
(define-public (donate-to-campaign (campaign-id uint) (donation-amount uint))
  (let (
    (campaign-info (unwrap! (map-get? fundraising-campaigns { campaign-id: campaign-id }) 
                      ERR-CAMPAIGN-NOT-FOUND))
    (previous-donation (map-get? contributor-ledger 
                          { campaign-id: campaign-id, backer-address: tx-sender }))
  )
    ;; Validate donation eligibility
    (asserts! (campaign-exists campaign-id) ERR-CAMPAIGN-NOT-FOUND)
    (asserts! (> donation-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-eq (get status campaign-info) status-active) ERR-CAMPAIGN-NOT-ACTIVE)
    (asserts! (<= block-height (get end-block campaign-info)) ERR-CAMPAIGN-EXPIRED)
    (asserts! (< (get raised-amount campaign-info) (get target-amount campaign-info)) 
              ERR-GOAL-ALREADY-REACHED)
    
    ;; Transfer donation to contract
    (try! (stx-transfer? donation-amount tx-sender (as-contract tx-sender)))
    
    ;; Update campaign state
    (let (
      (new-total-raised (+ (get raised-amount campaign-info) donation-amount))
      (is-new-backer (is-none previous-donation))
      (updated-backer-count (if is-new-backer 
                               (+ (get backer-count campaign-info) u1)
                               (get backer-count campaign-info)))
    )
      
      ;; Update campaign record with new totals
      (map-set fundraising-campaigns
        { campaign-id: campaign-id }
        (merge campaign-info {
          raised-amount: new-total-raised,
          backer-count: updated-backer-count,
          status: (if (>= new-total-raised (get target-amount campaign-info))
                    status-funded
                    status-active)
        })
      )
      
      ;; Record or update contributor ledger
      (map-set contributor-ledger
        { campaign-id: campaign-id, backer-address: tx-sender }
        {
          donated-amount: (+ donation-amount (default-to u0 
                   (get donated-amount previous-donation))),
          donation-block: block-height
        }
      )
      
      ;; Update backer lifetime metrics
      (let (
        (backer-stats (default-to { lifetime-donations: u0, campaigns-supported: u0 }
                    (map-get? backer-metrics { backer-address: tx-sender })))
      )
        (map-set backer-metrics
          { backer-address: tx-sender }
          {
            lifetime-donations: (+ (get lifetime-donations backer-stats) donation-amount),
            campaigns-supported: (if is-new-backer
                              (+ (get campaigns-supported backer-stats) u1)
                              (get campaigns-supported backer-stats))
          }
        )
      )
      
      ;; Update platform totals
      (var-set total-platform-funds (+ (var-get total-platform-funds) donation-amount))
      
      (ok new-total-raised)
    )
  )
)

;; Allows beneficiary to withdraw raised funds
(define-public (withdraw-funds (campaign-id uint) (amount-to-withdraw uint))
  (let (
    (campaign-info (unwrap! (map-get? fundraising-campaigns { campaign-id: campaign-id }) 
                      ERR-CAMPAIGN-NOT-FOUND))
  )
    ;; Validate withdrawal authorization
    (asserts! (campaign-exists campaign-id) ERR-CAMPAIGN-NOT-FOUND)
    (asserts! (is-eq tx-sender (get beneficiary-address campaign-info)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> amount-to-withdraw u0) ERR-INVALID-AMOUNT)
    (asserts! (>= (get raised-amount campaign-info) amount-to-withdraw) ERR-INSUFFICIENT-FUNDS)
    (asserts! (or (is-eq (get status campaign-info) status-funded)
                  (is-eq (get verification-state campaign-info) verification-approved))
              ERR-WITHDRAWAL-NOT-ALLOWED)
    
    ;; Calculate fee and net amount
    (let (
      (platform-fee (/ (* amount-to-withdraw (var-get platform-fee-basis-points)) u10000))
      (net-amount (- amount-to-withdraw platform-fee))
    )
      
      ;; Transfer net amount to beneficiary
      (try! (as-contract (stx-transfer? net-amount tx-sender (get beneficiary-address campaign-info))))
      
      ;; Transfer platform fee
      (try! (as-contract (stx-transfer? platform-fee tx-sender platform-administrator)))
      
      ;; Update campaign withdrawal records
      (map-set fundraising-campaigns
        { campaign-id: campaign-id }
        (merge campaign-info {
          raised-amount: (- (get raised-amount campaign-info) amount-to-withdraw),
          withdrawal-count: (+ (get withdrawal-count campaign-info) u1)
        })
      )
      
      (ok net-amount)
    )
  )
)

;; Processes refund for failed or cancelled campaigns
(define-public (claim-refund (campaign-id uint))
  (let (
    (campaign-info (unwrap! (map-get? fundraising-campaigns { campaign-id: campaign-id }) 
                      ERR-CAMPAIGN-NOT-FOUND))
    (donation-record (unwrap! (map-get? contributor-ledger 
                          { campaign-id: campaign-id, backer-address: tx-sender })
                          ERR-NO-CONTRIBUTION-FOUND))
  )
    ;; Validate refund eligibility
    (asserts! (campaign-exists campaign-id) ERR-CAMPAIGN-NOT-FOUND)
    (asserts! (> (get donated-amount donation-record) u0) ERR-INVALID-AMOUNT)
    (asserts! (or (> block-height (get end-block campaign-info))
                  (is-eq (get status campaign-info) status-cancelled)
                  (is-eq (get verification-state campaign-info) verification-rejected))
              ERR-REFUND-NOT-AVAILABLE)
    (asserts! (< (get raised-amount campaign-info) (get target-amount campaign-info))
              ERR-REFUND-NOT-AVAILABLE)
    
    ;; Execute refund
    (let (
      (refund-amount (get donated-amount donation-record))
    )
      ;; Return funds to contributor
      (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
      
      ;; Remove contribution record
      (map-delete contributor-ledger { campaign-id: campaign-id, backer-address: tx-sender })
      
      ;; Update campaign totals
      (map-set fundraising-campaigns
        { campaign-id: campaign-id }
        (merge campaign-info {
          raised-amount: (- (get raised-amount campaign-info) refund-amount),
          backer-count: (- (get backer-count campaign-info) u1)
        })
      )
      
      (ok refund-amount)
    )
  )
)

;; Updates medical verification status (admin only)
(define-public (update-verification-status (campaign-id uint) (new-verification-state uint))
  (let (
    (campaign-info (unwrap! (map-get? fundraising-campaigns { campaign-id: campaign-id }) 
                      ERR-CAMPAIGN-NOT-FOUND))
  )
    ;; Validate admin authorization
    (asserts! (campaign-exists campaign-id) ERR-CAMPAIGN-NOT-FOUND)
    (asserts! (is-eq tx-sender platform-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (or (is-eq new-verification-state verification-pending)
                  (is-eq new-verification-state verification-approved)
                  (is-eq new-verification-state verification-rejected))
              ERR-INVALID-VERIFICATION-STATUS)
    
    ;; Apply verification update
    (map-set fundraising-campaigns
      { campaign-id: campaign-id }
      (merge campaign-info { verification-state: new-verification-state })
    )
    
    (ok new-verification-state)
  )
)

;; Cancels active campaign (admin or creator only)
(define-public (cancel-campaign (campaign-id uint))
  (let (
    (campaign-info (unwrap! (map-get? fundraising-campaigns { campaign-id: campaign-id }) 
                      ERR-CAMPAIGN-NOT-FOUND))
  )
    ;; Validate cancellation authorization
    (asserts! (campaign-exists campaign-id) ERR-CAMPAIGN-NOT-FOUND)
    (asserts! (or (is-eq tx-sender platform-administrator)
                  (is-eq tx-sender (get beneficiary-address campaign-info)))
              ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get status campaign-info) status-active) ERR-CAMPAIGN-NOT-ACTIVE)
    
    ;; Mark campaign as cancelled
    (map-set fundraising-campaigns
      { campaign-id: campaign-id }
      (merge campaign-info { status: status-cancelled })
    )
    
    (ok campaign-id)
  )
)

;; Retrieves complete campaign information
(define-read-only (get-campaign-info (campaign-id uint))
  (if (campaign-exists campaign-id)
    (map-get? fundraising-campaigns { campaign-id: campaign-id })
    none
  )
)

;; Retrieves contributor's donation details for specific campaign
(define-read-only (get-donation-info (campaign-id uint) (backer-address principal))
  (if (campaign-exists campaign-id)
    (map-get? contributor-ledger { campaign-id: campaign-id, backer-address: backer-address })
    none
  )
)

;; Retrieves all campaigns created by specific address
(define-read-only (get-creator-campaigns (creator-address principal))
  (map-get? creator-portfolio { creator-address: creator-address })
)

;; Retrieves contributor's aggregate platform statistics
(define-read-only (get-backer-stats (backer-address principal))
  (map-get? backer-metrics { backer-address: backer-address })
)

;; Retrieves platform-wide statistics
(define-read-only (get-platform-stats)
  {
    total-campaigns: (var-get total-campaigns-created),
    total-raised: (var-get total-platform-funds),
    fee-basis-points: (var-get platform-fee-basis-points),
    next-id: (var-get next-campaign-id)
  }
)

;; Checks if campaign is currently accepting donations
(define-read-only (is-campaign-active (campaign-id uint))
  (if (campaign-exists campaign-id)
    (match (map-get? fundraising-campaigns { campaign-id: campaign-id })
      campaign-info (and (is-eq (get status campaign-info) status-active)
                    (<= block-height (get end-block campaign-info))
                    (< (get raised-amount campaign-info) (get target-amount campaign-info)))
      false
    )
    false
  )
)

;; Calculates remaining blocks until campaign deadline
(define-read-only (get-blocks-remaining (campaign-id uint))
  (if (campaign-exists campaign-id)
    (match (map-get? fundraising-campaigns { campaign-id: campaign-id })
      campaign-info (if (> (get end-block campaign-info) block-height)
                 (some (- (get end-block campaign-info) block-height))
                 (some u0))
      none
    )
    none
  )
)

;; Calculates funding progress as basis points (10000 = 100%)
(define-read-only (get-funding-percentage (campaign-id uint))
  (if (campaign-exists campaign-id)
    (match (map-get? fundraising-campaigns { campaign-id: campaign-id })
      campaign-info (some (/ (* (get raised-amount campaign-info) u10000) (get target-amount campaign-info)))
      none
    )
    none
  )
)

;; Updates platform fee (admin only)
(define-public (set-platform-fee (new-fee-basis-points uint))
  (begin
    (asserts! (is-eq tx-sender platform-administrator) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-fee-basis-points u1000) ERR-INVALID-AMOUNT)
    (var-set platform-fee-basis-points new-fee-basis-points)
    (ok new-fee-basis-points)
  )
)