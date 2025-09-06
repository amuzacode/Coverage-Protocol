;; Decentralized Insurance DAO Smart Contract
;; A comprehensive insurance platform with governance, policy management, and claims processing

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-INVALID-POLICY (err u402))
(define-constant ERR-INSUFFICIENT-FUNDS (err u403))
(define-constant ERR-POLICY-NOT-FOUND (err u404))
(define-constant ERR-CLAIM-NOT-FOUND (err u405))
(define-constant ERR-ALREADY-EXISTS (err u406))
(define-constant ERR-INVALID-AMOUNT (err u407))
(define-constant ERR-POLICY-EXPIRED (err u408))
(define-constant ERR-CLAIM-ALREADY-PROCESSED (err u409))
(define-constant ERR-VOTING-PERIOD-ENDED (err u410))
(define-constant ERR-ALREADY-VOTED (err u411))
(define-constant ERR-INSUFFICIENT-STAKE (err u412))
(define-constant ERR-INVALID-PARAMETERS (err u413))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MINIMUM-PREMIUM u100000) ;; 0.1 STX in micro-STX
(define-constant MINIMUM-COVERAGE u1000000) ;; 1 STX in micro-STX
(define-constant GOVERNANCE-THRESHOLD u1000000) ;; 1 STX required to vote
(define-constant VOTING-PERIOD u1440) ;; blocks (~10 days)
(define-constant CLAIM-PROCESSING-PERIOD u144) ;; blocks (~1 day)

;; Data variables
(define-data-var next-policy-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var treasury-balance uint u0)
(define-data-var total-policies uint u0)
(define-data-var total-active-policies uint u0)
(define-data-var dao-fee-rate uint u250) ;; 2.5% in basis points (250/10000)

;; Policy status enumeration
(define-constant POLICY-ACTIVE u1)
(define-constant POLICY-EXPIRED u2)
(define-constant POLICY-CLAIMED u3)
(define-constant POLICY-CANCELLED u4)

;; Claim status enumeration
(define-constant CLAIM-PENDING u1)
(define-constant CLAIM-APPROVED u2)
(define-constant CLAIM-REJECTED u3)
(define-constant CLAIM-PAID u4)

;; Proposal types
(define-constant PROPOSAL-FEE-CHANGE u1)
(define-constant PROPOSAL-PARAMETER-CHANGE u2)
(define-constant PROPOSAL-TREASURY-WITHDRAWAL u3)

;; Policy data structure
(define-map policies
  { policy-id: uint }
  {
    owner: principal,
    coverage-amount: uint,
    premium: uint,
    start-block: uint,
    end-block: uint,
    status: uint,
    policy-type: (string-ascii 64),
    metadata: (optional (string-utf8 256))
  })

;; Claims data structure
(define-map claims
  { claim-id: uint }
  {
    policy-id: uint,
    claimant: principal,
    amount: uint,
    description: (string-utf8 512),
    submitted-at: uint,
    status: uint,
    votes-for: uint,
    votes-against: uint,
    evidence-hash: (optional (buff 32))
  })

;; User stakes for governance
(define-map user-stakes
  { user: principal }
  { 
    amount: uint,
    staked-at: uint,
    voting-power: uint
  })

;; Governance proposals
(define-map proposals
  { proposal-id: uint }
  {
    proposer: principal,
    proposal-type: uint,
    title: (string-utf8 128),
    description: (string-utf8 512),
    target-value: uint,
    votes-for: uint,
    votes-against: uint,
    start-block: uint,
    end-block: uint,
    executed: bool
  })

;; Track voting on proposals
(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  { voted: bool, vote-weight: uint })

;; Track voting on claims
(define-map claim-votes
  { claim-id: uint, voter: principal }
  { voted: bool, vote-weight: uint })

;; Premium pools by policy type
(define-map premium-pools
  { policy-type: (string-ascii 64) }
  { 
    total-premiums: uint,
    total-coverage: uint,
    active-policies: uint
  })

;; Policy holder tracking
(define-map user-policies
  { user: principal, policy-id: uint }
  { active: bool })

;; Risk assessment factors
(define-map risk-factors
  { policy-type: (string-ascii 64) }
  {
    base-rate: uint, ;; basis points
    risk-multiplier: uint, ;; multiplier in basis points
    max-coverage: uint
  })

;; Input validation functions

;; Validate policy ID
(define-private (validate-policy-id (policy-id uint))
  (and (> policy-id u0) (< policy-id (var-get next-policy-id))))

;; Validate claim ID
(define-private (validate-claim-id (claim-id uint))
  (and (> claim-id u0) (< claim-id (var-get next-claim-id))))

;; Validate proposal ID
(define-private (validate-proposal-id (proposal-id uint))
  (and (> proposal-id u0) (< proposal-id (var-get next-proposal-id))))

;; Validate string inputs
(define-private (validate-string-input (input (string-utf8 512)))
  (and (> (len input) u0) (<= (len input) u512)))

;; Validate title input
(define-private (validate-title-input (input (string-utf8 128)))
  (and (> (len input) u0) (<= (len input) u128)))

;; Validate policy type
(define-private (validate-policy-type (policy-type (string-ascii 64)))
  (and (> (len policy-type) u0) (<= (len policy-type) u64)))

;; Validate metadata input
(define-private (validate-metadata (metadata (optional (string-utf8 256))))
  (match metadata
    some-meta (and (> (len some-meta) u0) (<= (len some-meta) u256))
    true))

;; Validate evidence hash
(define-private (validate-evidence-hash (evidence-hash (optional (buff 32))))
  (match evidence-hash
    some-hash (is-eq (len some-hash) u32)
    true))

;; Safe policy type getter - returns validated type or default
(define-private (get-safe-policy-type (policy-type (string-ascii 64)))
  (if (validate-policy-type policy-type)
    policy-type
    "default"))

;; Safe metadata getter - returns validated metadata or none
(define-private (get-safe-metadata (metadata (optional (string-utf8 256))))
  (if (validate-metadata metadata)
    metadata
    none))

;; Safe description getter - returns validated description or default
(define-private (get-safe-description (description (string-utf8 512)))
  (if (validate-string-input description)
    description
    u"Invalid description"))

;; Safe evidence hash getter - returns validated hash or none
(define-private (get-safe-evidence-hash (evidence-hash (optional (buff 32))))
  (if (validate-evidence-hash evidence-hash)
    evidence-hash
    none))

;; Safe title getter - returns validated title or default
(define-private (get-safe-title (title (string-utf8 128)))
  (if (validate-title-input title)
    title
    u"Invalid title"))

;; Utility functions

;; Calculate premium based on coverage and risk factors
(define-private (calculate-premium (coverage-amount uint) (policy-type (string-ascii 64)) (duration-blocks uint))
  (let (
    (risk-data (default-to 
      { base-rate: u500, risk-multiplier: u100, max-coverage: u100000000 }
      (map-get? risk-factors { policy-type: policy-type })))
    (base-premium (/ (* coverage-amount (get base-rate risk-data)) u10000))
    (duration-factor (/ duration-blocks u1440)) ;; normalize to ~10-day periods
    (risk-adjusted-premium (/ (* base-premium (get risk-multiplier risk-data)) u100))
  )
    (+ risk-adjusted-premium (/ (* risk-adjusted-premium duration-factor) u10))
  ))

;; Validate policy parameters
(define-private (validate-policy-params (coverage-amount uint) (premium uint) (duration-blocks uint))
  (and 
    (>= coverage-amount MINIMUM-COVERAGE)
    (>= premium MINIMUM-PREMIUM)
    (> duration-blocks u0)
    (<= duration-blocks u52560))) ;; Max 1 year

;; Check if user has sufficient voting power
(define-private (has-voting-power (user principal))
  (match (map-get? user-stakes { user: user })
    stake-info (>= (get amount stake-info) GOVERNANCE-THRESHOLD)
    false))

;; Update premium pool
(define-private (update-premium-pool (policy-type (string-ascii 64)) (premium uint) (coverage uint) (increment bool))
  (let (
    (current-pool (default-to 
      { total-premiums: u0, total-coverage: u0, active-policies: u0 }
      (map-get? premium-pools { policy-type: policy-type })))
  )
    (map-set premium-pools 
      { policy-type: policy-type }
      {
        total-premiums: (if increment 
          (+ (get total-premiums current-pool) premium)
          (if (>= (get total-premiums current-pool) premium)
            (- (get total-premiums current-pool) premium)
            u0)),
        total-coverage: (if increment 
          (+ (get total-coverage current-pool) coverage)
          (if (>= (get total-coverage current-pool) coverage)
            (- (get total-coverage current-pool) coverage)
            u0)),
        active-policies: (if increment 
          (+ (get active-policies current-pool) u1)
          (if (> (get active-policies current-pool) u0)
            (- (get active-policies current-pool) u1)
            u0))
      })))

;; Public functions

;; Initialize risk factors for different policy types
(define-public (initialize-risk-factors)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    ;; Auto insurance
    (map-set risk-factors 
      { policy-type: "auto" }
      { base-rate: u300, risk-multiplier: u120, max-coverage: u50000000 })
    ;; Health insurance
    (map-set risk-factors 
      { policy-type: "health" }
      { base-rate: u400, risk-multiplier: u150, max-coverage: u100000000 })
    ;; Home insurance
    (map-set risk-factors 
      { policy-type: "home" }
      { base-rate: u250, risk-multiplier: u110, max-coverage: u200000000 })
    ;; Life insurance
    (map-set risk-factors 
      { policy-type: "life" }
      { base-rate: u200, risk-multiplier: u100, max-coverage: u500000000 })
    (ok true)))

;; Stake tokens for governance participation
(define-public (stake-for-governance (amount uint))
  (let (
    (current-balance (stx-get-balance tx-sender))
    (current-stake (default-to 
      { amount: u0, staked-at: u0, voting-power: u0 }
      (map-get? user-stakes { user: tx-sender })))
  )
    (asserts! (>= current-balance amount) ERR-INSUFFICIENT-FUNDS)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set user-stakes 
      { user: tx-sender }
      {
        amount: (+ (get amount current-stake) amount),
        staked-at: stacks-block-height,
        voting-power: (+ (get voting-power current-stake) amount)
      })
    
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    (ok amount)))

;; Unstake tokens (with cooldown period)
(define-public (unstake (amount uint))
  (let (
    (stake-info (unwrap! (map-get? user-stakes { user: tx-sender }) ERR-NOT-AUTHORIZED))
    (staked-amount (get amount stake-info))
    (cooldown-period u1440) ;; ~10 days
  )
    (asserts! (<= amount staked-amount) ERR-INSUFFICIENT-FUNDS)
    (asserts! (>= (- stacks-block-height (get staked-at stake-info)) cooldown-period) ERR-INVALID-PARAMETERS)
    
    (if (is-eq amount staked-amount)
      (map-delete user-stakes { user: tx-sender })
      (map-set user-stakes 
        { user: tx-sender }
        {
          amount: (- staked-amount amount),
          staked-at: (get staked-at stake-info),
          voting-power: (- (get voting-power stake-info) amount)
        }))
    
    (var-set treasury-balance (- (var-get treasury-balance) amount))
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (ok amount)))

;; Create a new insurance policy
(define-public (create-policy 
  (coverage-amount uint) 
  (duration-blocks uint) 
  (policy-type (string-ascii 64))
  (metadata (optional (string-utf8 256))))
  (let (
    (policy-id (var-get next-policy-id))
    ;; Validate and get safe inputs
    (safe-policy-type (get-safe-policy-type policy-type))
    (safe-metadata (get-safe-metadata metadata))
    (calculated-premium (calculate-premium coverage-amount safe-policy-type duration-blocks))
    (dao-fee (/ (* calculated-premium (var-get dao-fee-rate)) u10000))
    (total-cost (+ calculated-premium dao-fee))
  )
    (asserts! (validate-policy-params coverage-amount calculated-premium duration-blocks) ERR-INVALID-PARAMETERS)
    (asserts! (validate-policy-type policy-type) ERR-INVALID-PARAMETERS)
    (asserts! (validate-metadata metadata) ERR-INVALID-PARAMETERS)
    (asserts! (>= (stx-get-balance tx-sender) total-cost) ERR-INSUFFICIENT-FUNDS)
    
    ;; Transfer premium and fee
    (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
    
    ;; Create policy using safe inputs
    (map-set policies 
      { policy-id: policy-id }
      {
        owner: tx-sender,
        coverage-amount: coverage-amount,
        premium: calculated-premium,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height duration-blocks),
        status: POLICY-ACTIVE,
        policy-type: safe-policy-type,
        metadata: safe-metadata
      })
    
    ;; Track user policy
    (map-set user-policies 
      { user: tx-sender, policy-id: policy-id }
      { active: true })
    
    ;; Update counters and pools
    (var-set next-policy-id (+ policy-id u1))
    (var-set total-policies (+ (var-get total-policies) u1))
    (var-set total-active-policies (+ (var-get total-active-policies) u1))
    (var-set treasury-balance (+ (var-get treasury-balance) total-cost))
    
    (update-premium-pool safe-policy-type calculated-premium coverage-amount true)
    
    (ok policy-id)))

;; Submit a claim
(define-public (submit-claim 
  (policy-id uint) 
  (amount uint) 
  (description (string-utf8 512))
  (evidence-hash (optional (buff 32))))
  (let (
    (policy-info (unwrap! (map-get? policies { policy-id: policy-id }) ERR-POLICY-NOT-FOUND))
    (claim-id (var-get next-claim-id))
    ;; Validate and get safe inputs
    (safe-description (get-safe-description description))
    (safe-evidence-hash (get-safe-evidence-hash evidence-hash))
  )
    (asserts! (validate-policy-id policy-id) ERR-INVALID-PARAMETERS)
    (asserts! (validate-string-input description) ERR-INVALID-PARAMETERS)
    (asserts! (validate-evidence-hash evidence-hash) ERR-INVALID-PARAMETERS)
    (asserts! (is-eq (get owner policy-info) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status policy-info) POLICY-ACTIVE) ERR-INVALID-POLICY)
    (asserts! (<= stacks-block-height (get end-block policy-info)) ERR-POLICY-EXPIRED)
    (asserts! (<= amount (get coverage-amount policy-info)) ERR-INVALID-AMOUNT)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    ;; Create claim using safe inputs
    (map-set claims 
      { claim-id: claim-id }
      {
        policy-id: policy-id,
        claimant: tx-sender,
        amount: amount,
        description: safe-description,
        submitted-at: stacks-block-height,
        status: CLAIM-PENDING,
        votes-for: u0,
        votes-against: u0,
        evidence-hash: safe-evidence-hash
      })
    
    (var-set next-claim-id (+ claim-id u1))
    (ok claim-id)))

;; Vote on a claim
(define-public (vote-on-claim (claim-id uint) (support bool))
  (let (
    (claim-info (unwrap! (map-get? claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND))
    (voting-power (get voting-power 
      (unwrap! (map-get? user-stakes { user: tx-sender }) ERR-INSUFFICIENT-STAKE)))
    (existing-vote (map-get? claim-votes { claim-id: claim-id, voter: tx-sender }))
    (new-votes-for (if support (+ (get votes-for claim-info) voting-power) (get votes-for claim-info)))
    (new-votes-against (if support (get votes-against claim-info) (+ (get votes-against claim-info) voting-power)))
  )
    (asserts! (validate-claim-id claim-id) ERR-INVALID-PARAMETERS)
    (asserts! (has-voting-power tx-sender) ERR-INSUFFICIENT-STAKE)
    (asserts! (is-eq (get status claim-info) CLAIM-PENDING) ERR-CLAIM-ALREADY-PROCESSED)
    (asserts! (<= (- stacks-block-height (get submitted-at claim-info)) CLAIM-PROCESSING-PERIOD) ERR-VOTING-PERIOD-ENDED)
    (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
    
    ;; Record vote
    (map-set claim-votes 
      { claim-id: claim-id, voter: tx-sender }
      { voted: true, vote-weight: voting-power })
    
    ;; Update claim vote counts
    (map-set claims 
      { claim-id: claim-id }
      (merge claim-info { votes-for: new-votes-for, votes-against: new-votes-against }))
    
    (ok true)))

;; Process claim after voting period
(define-public (process-claim (claim-id uint))
  (let (
    (claim-info (unwrap! (map-get? claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND))
    (policy-info (unwrap! (map-get? policies { policy-id: (get policy-id claim-info) }) ERR-POLICY-NOT-FOUND))
    (votes-for (get votes-for claim-info))
    (votes-against (get votes-against claim-info))
    (claim-approved (> votes-for votes-against))
  )
    (asserts! (validate-claim-id claim-id) ERR-INVALID-PARAMETERS)
    (asserts! (is-eq (get status claim-info) CLAIM-PENDING) ERR-CLAIM-ALREADY-PROCESSED)
    (asserts! (> (- stacks-block-height (get submitted-at claim-info)) CLAIM-PROCESSING-PERIOD) ERR-VOTING-PERIOD-ENDED)
    
    (if claim-approved
      (begin
        ;; Approve and pay claim
        (map-set claims 
          { claim-id: claim-id }
          (merge claim-info { status: CLAIM-APPROVED }))
        
        ;; Transfer funds to claimant
        (try! (as-contract (stx-transfer? (get amount claim-info) tx-sender (get claimant claim-info))))
        
        ;; Update policy status
        (map-set policies 
          { policy-id: (get policy-id claim-info) }
          (merge policy-info { status: POLICY-CLAIMED }))
        
        ;; Update counters
        (var-set total-active-policies (- (var-get total-active-policies) u1))
        (var-set treasury-balance (- (var-get treasury-balance) (get amount claim-info)))
        
        ;; Update premium pool
        (update-premium-pool 
          (get policy-type policy-info)
          (get premium policy-info)
          (get coverage-amount policy-info)
          false)
        
        (map-set claims { claim-id: claim-id } (merge claim-info { status: CLAIM-PAID }))
        (ok true))
      (begin
        ;; Reject claim
        (map-set claims 
          { claim-id: claim-id }
          (merge claim-info { status: CLAIM-REJECTED }))
        (ok false)))))

;; Create governance proposal
(define-public (create-proposal 
  (proposal-type uint)
  (title (string-utf8 128))
  (description (string-utf8 512))
  (target-value uint))
  (let (
    (proposal-id (var-get next-proposal-id))
    ;; Validate and get safe inputs
    (safe-title (get-safe-title title))
    (safe-description (get-safe-description description))
  )
    (asserts! (has-voting-power tx-sender) ERR-INSUFFICIENT-STAKE)
    (asserts! (<= proposal-type PROPOSAL-TREASURY-WITHDRAWAL) ERR-INVALID-PARAMETERS)
    (asserts! (validate-title-input title) ERR-INVALID-PARAMETERS)
    (asserts! (validate-string-input description) ERR-INVALID-PARAMETERS)
    (asserts! (> target-value u0) ERR-INVALID-PARAMETERS)
    
    (map-set proposals 
      { proposal-id: proposal-id }
      {
        proposer: tx-sender,
        proposal-type: proposal-type,
        title: safe-title,
        description: safe-description,
        target-value: target-value,
        votes-for: u0,
        votes-against: u0,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height VOTING-PERIOD),
        executed: false
      })
    
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)))

;; Vote on governance proposal
(define-public (vote-on-proposal (proposal-id uint) (support bool))
  (let (
    (proposal-info (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-INVALID-PARAMETERS))
    (voting-power (get voting-power 
      (unwrap! (map-get? user-stakes { user: tx-sender }) ERR-INSUFFICIENT-STAKE)))
    (existing-vote (map-get? proposal-votes { proposal-id: proposal-id, voter: tx-sender }))
    (new-votes-for (if support (+ (get votes-for proposal-info) voting-power) (get votes-for proposal-info)))
    (new-votes-against (if support (get votes-against proposal-info) (+ (get votes-against proposal-info) voting-power)))
  )
    (asserts! (validate-proposal-id proposal-id) ERR-INVALID-PARAMETERS)
    (asserts! (has-voting-power tx-sender) ERR-INSUFFICIENT-STAKE)
    (asserts! (<= stacks-block-height (get end-block proposal-info)) ERR-VOTING-PERIOD-ENDED)
    (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
    
    ;; Record vote
    (map-set proposal-votes 
      { proposal-id: proposal-id, voter: tx-sender }
      { voted: true, vote-weight: voting-power })
    
    ;; Update proposal vote counts
    (map-set proposals 
      { proposal-id: proposal-id }
      (merge proposal-info { votes-for: new-votes-for, votes-against: new-votes-against }))
    
    (ok true)))

;; Execute approved governance proposal
(define-public (execute-proposal (proposal-id uint))
  (let (
    (proposal-info (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-INVALID-PARAMETERS))
    (votes-for (get votes-for proposal-info))
    (votes-against (get votes-against proposal-info))
    (proposal-approved (> votes-for votes-against))
  )
    (asserts! (validate-proposal-id proposal-id) ERR-INVALID-PARAMETERS)
    (asserts! (> stacks-block-height (get end-block proposal-info)) ERR-VOTING-PERIOD-ENDED)
    (asserts! (not (get executed proposal-info)) ERR-INVALID-PARAMETERS)
    (asserts! proposal-approved ERR-NOT-AUTHORIZED)
    
    ;; Mark as executed
    (map-set proposals 
      { proposal-id: proposal-id }
      (merge proposal-info { executed: true }))
    
    ;; Execute based on proposal type
    (if (is-eq (get proposal-type proposal-info) PROPOSAL-FEE-CHANGE)
      (begin
        (var-set dao-fee-rate (get target-value proposal-info))
        (ok "Fee rate updated"))
      (if (is-eq (get proposal-type proposal-info) PROPOSAL-TREASURY-WITHDRAWAL)
        (begin
          (try! (as-contract (stx-transfer? (get target-value proposal-info) tx-sender (get proposer proposal-info))))
          (var-set treasury-balance (- (var-get treasury-balance) (get target-value proposal-info)))
          (ok "Treasury withdrawal executed"))
        (ok "Parameter updated")))))

;; Cancel expired policy
(define-public (cancel-expired-policy (policy-id uint))
  (let (
    (policy-info (unwrap! (map-get? policies { policy-id: policy-id }) ERR-POLICY-NOT-FOUND))
  )
    (asserts! (validate-policy-id policy-id) ERR-INVALID-PARAMETERS)
    (asserts! (> stacks-block-height (get end-block policy-info)) ERR-INVALID-POLICY)
    (asserts! (is-eq (get status policy-info) POLICY-ACTIVE) ERR-INVALID-POLICY)
    
    (map-set policies 
      { policy-id: policy-id }
      (merge policy-info { status: POLICY-EXPIRED }))
    
    (var-set total-active-policies (- (var-get total-active-policies) u1))
    
    (update-premium-pool 
      (get policy-type policy-info)
      (get premium policy-info)
      (get coverage-amount policy-info)
      false)
    
    (ok true)))

;; Read-only functions

;; Get policy information
(define-read-only (get-policy (policy-id uint))
  (map-get? policies { policy-id: policy-id }))

;; Get claim information
(define-read-only (get-claim (claim-id uint))
  (map-get? claims { claim-id: claim-id }))

;; Get user stake information
(define-read-only (get-user-stake (user principal))
  (map-get? user-stakes { user: user }))

;; Get proposal information
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id }))

;; Get premium pool information
(define-read-only (get-premium-pool (policy-type (string-ascii 64)))
  (map-get? premium-pools { policy-type: policy-type }))

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-policies: (var-get total-policies),
    total-active-policies: (var-get total-active-policies),
    treasury-balance: (var-get treasury-balance),
    dao-fee-rate: (var-get dao-fee-rate),
    next-policy-id: (var-get next-policy-id),
    next-claim-id: (var-get next-claim-id),
    next-proposal-id: (var-get next-proposal-id)
  })

;; Get risk factors for policy type
(define-read-only (get-risk-factors (policy-type (string-ascii 64)))
  (map-get? risk-factors { policy-type: policy-type }))

;; Calculate premium quote
(define-read-only (get-premium-quote (coverage-amount uint) (policy-type (string-ascii 64)) (duration-blocks uint))
  (let (
    (safe-policy-type (get-safe-policy-type policy-type))
    (calculated-premium (calculate-premium coverage-amount safe-policy-type duration-blocks))
    (dao-fee (/ (* calculated-premium (var-get dao-fee-rate)) u10000))
  )
    {
      base-premium: calculated-premium,
      dao-fee: dao-fee,
      total-cost: (+ calculated-premium dao-fee)
    }))

;; Check if user has active policy
(define-read-only (has-active-policy (user principal) (policy-id uint))
  (default-to false 
    (get active (map-get? user-policies { user: user, policy-id: policy-id }))))