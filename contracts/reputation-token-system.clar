;; Reputation Token System Contract
;; Distribute reputation tokens for skill validation, calculate professional credibility scores,
;; manage peer endorsements, track career progression, and reward skill development

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-amount (err u202))
(define-constant err-insufficient-balance (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-already-endorsed (err u205))
(define-constant err-self-endorsement (err u206))
(define-constant err-invalid-score (err u207))

;; Reputation token
(define-fungible-token reputation-token)

;; Data structures
(define-map professional-credentials
  { professional: principal }
  {
    total-tokens: uint,
    credibility-score: uint,
    endorsement-count: uint,
    skill-validations: uint,
    career-level: (string-ascii 16),
    specializations: (list 5 (string-ascii 32)),
    achievements: (list 10 (string-ascii 64)),
    last-activity: uint,
    reputation-rank: uint
  }
)

(define-map peer-endorsements
  { endorser: principal, endorsed: principal }
  {
    skill-areas: (list 3 (string-ascii 32)),
    endorsement-strength: uint,
    endorsement-text: (string-ascii 256),
    timestamp: uint,
    verification-status: (string-ascii 16),
    mutual-endorsement: bool
  }
)

(define-map career-progression
  { professional: principal }
  {
    career-milestones: (list 10 (string-ascii 64)),
    skill-growth-rate: uint,
    learning-velocity: uint,
    mentorship-score: uint,
    contribution-points: uint,
    leadership-tokens: uint,
    innovation-rewards: uint,
    community-impact: uint
  }
)

(define-map token-distributions
  { distribution-id: (string-ascii 64) }
  {
    recipient: principal,
    token-amount: uint,
    distribution-type: (string-ascii 32),
    skill-category: (string-ascii 32),
    assessment-score: uint,
    bonus-multiplier: uint,
    distributor: principal,
    timestamp: uint,
    verification-hash: (string-ascii 64)
  }
)

(define-map skill-validation-rewards
  { professional: principal, skill-name: (string-ascii 64) }
  {
    base-reward: uint,
    difficulty-bonus: uint,
    quality-bonus: uint,
    peer-bonus: uint,
    total-earned: uint,
    validation-level: uint,
    next-tier-requirement: uint
  }
)

(define-map community-contributions
  { contributor: principal }
  {
    assessments-given: uint,
    feedback-quality: uint,
    mentorship-hours: uint,
    knowledge-shared: uint,
    platform-improvements: uint,
    dispute-resolutions: uint,
    governance-participation: uint
  }
)

(define-map reputation-tiers
  { tier-level: uint }
  {
    tier-name: (string-ascii 16),
    min-tokens: uint,
    min-endorsements: uint,
    min-validations: uint,
    benefits: (list 5 (string-ascii 64)),
    voting-weight: uint
  }
)

;; Data variables
(define-data-var total-token-supply uint u10000000) ;; 10M tokens
(define-data-var circulating-supply uint u0)
(define-data-var total-professionals uint u0)
(define-data-var distribution-counter uint u0)
(define-data-var platform-treasury uint u2000000) ;; 2M tokens for platform
(define-data-var community-pool uint u3000000) ;; 3M tokens for community

;; Private functions
(define-private (calculate-credibility-score 
    (tokens uint) 
    (endorsements uint) 
    (validations uint)
    (contributions uint)
  )
  (let (
    (token-score (/ (* tokens u100) u10000))
    (endorsement-score (* endorsements u15))
    (validation-score (* validations u20))
    (contribution-score (* contributions u10))
    (total-score (+ (+ token-score endorsement-score) (+ validation-score contribution-score)))
  )
    (if (> total-score u100) u100 total-score)
  )
)

(define-private (generate-distribution-id (counter uint))
  (concat "DIST-" (int-to-ascii counter))
)

(define-private (calculate-token-reward (base-amount uint) (score uint) (difficulty uint))
  (let (
    (score-multiplier (+ u100 (/ (* score u50) u100)))
    (difficulty-bonus (* difficulty u10))
    (total-multiplier (+ score-multiplier difficulty-bonus))
  )
    (/ (* base-amount total-multiplier) u100)
  )
)

(define-private (determine-career-level (tokens uint) (validations uint))
  (if (and (>= tokens u50000) (>= validations u50)) "expert"
    (if (and (>= tokens u20000) (>= validations u25)) "senior"
      (if (and (>= tokens u5000) (>= validations u10)) "intermediate"
        (if (and (>= tokens u1000) (>= validations u3)) "junior" "novice")
      )
    )
  )
)

(define-private (update-reputation-rank (professional principal))
  (let (
    (credentials (unwrap! (map-get? professional-credentials { professional: professional }) (err u0)))
    (total-tokens (get total-tokens credentials))
    (credibility (get credibility-score credentials))
    (combined-score (+ total-tokens credibility))
  )
    (map-set professional-credentials
      { professional: professional }
      (merge credentials {
        reputation-rank: (if (>= combined-score u1000) u5
          (if (>= combined-score u500) u4
            (if (>= combined-score u200) u3
              (if (>= combined-score u50) u2 u1)
            )
          )
        )
      })
    )
    (ok true)
  )
)

;; Public functions

;; Initialize professional in reputation system
(define-public (initialize-professional (specializations (list 5 (string-ascii 32))))
  (let (
    (current-count (+ (var-get total-professionals) u1))
  )
    (asserts! (is-none (map-get? professional-credentials { professional: tx-sender })) err-already-endorsed)
    (map-set professional-credentials
      { professional: tx-sender }
      {
        total-tokens: u0,
        credibility-score: u50,
        endorsement-count: u0,
        skill-validations: u0,
        career-level: "novice",
        specializations: specializations,
        achievements: (list),
        last-activity: block-height,
        reputation-rank: u1
      }
    )
    (map-set community-contributions
      { contributor: tx-sender }
      {
        assessments-given: u0,
        feedback-quality: u80,
        mentorship-hours: u0,
        knowledge-shared: u0,
        platform-improvements: u0,
        dispute-resolutions: u0,
        governance-participation: u0
      }
    )
    (var-set total-professionals current-count)
    (try! (ft-mint? reputation-token u100 tx-sender)) ;; Welcome bonus
    (ok true)
  )
)

;; Distribute tokens for skill validation
(define-public (distribute-tokens
    (recipient principal)
    (base-amount uint)
    (skill-category (string-ascii 32))
    (assessment-score uint)
    (difficulty-level uint)
  )
  (let (
    (counter (+ (var-get distribution-counter) u1))
    (distribution-id (generate-distribution-id counter))
    (reward-amount (calculate-token-reward base-amount assessment-score difficulty-level))
    (recipient-credentials (unwrap! (map-get? professional-credentials { professional: recipient }) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= (var-get community-pool) reward-amount) err-insufficient-balance)
    
    ;; Record distribution
    (map-set token-distributions
      { distribution-id: distribution-id }
      {
        recipient: recipient,
        token-amount: reward-amount,
        distribution-type: "skill-validation",
        skill-category: skill-category,
        assessment-score: assessment-score,
        bonus-multiplier: difficulty-level,
        distributor: tx-sender,
        timestamp: block-height,
        verification-hash: distribution-id
      }
    )
    
    ;; Update professional credentials
    (let (
      (new-total-tokens (+ (get total-tokens recipient-credentials) reward-amount))
      (new-validations (+ (get skill-validations recipient-credentials) u1))
      (new-credibility (calculate-credibility-score 
        new-total-tokens 
        (get endorsement-count recipient-credentials)
        new-validations
        u0
      ))
    )
      (map-set professional-credentials
        { professional: recipient }
        (merge recipient-credentials {
          total-tokens: new-total-tokens,
          skill-validations: new-validations,
          credibility-score: new-credibility,
          career-level: (determine-career-level new-total-tokens new-validations),
          last-activity: block-height
        })
      )
    )
    
    (var-set distribution-counter counter)
    (var-set community-pool (- (var-get community-pool) reward-amount))
    (var-set circulating-supply (+ (var-get circulating-supply) reward-amount))
    (try! (ft-mint? reputation-token reward-amount recipient))
    (try! (update-reputation-rank recipient))
    (ok reward-amount)
  )
)

;; Create peer endorsement
(define-public (endorse-peer
    (endorsed-professional principal)
    (skill-areas (list 3 (string-ascii 32)))
    (endorsement-strength uint)
    (endorsement-text (string-ascii 256))
  )
  (let (
    (endorser-credentials (unwrap! (map-get? professional-credentials { professional: tx-sender }) err-unauthorized))
    (endorsed-credentials (unwrap! (map-get? professional-credentials { professional: endorsed-professional }) err-not-found))
  )
    (asserts! (not (is-eq tx-sender endorsed-professional)) err-self-endorsement)
    (asserts! (and (>= endorsement-strength u1) (<= endorsement-strength u5)) err-invalid-score)
    (asserts! (is-none (map-get? peer-endorsements { endorser: tx-sender, endorsed: endorsed-professional })) err-already-endorsed)
    
    (map-set peer-endorsements
      { endorser: tx-sender, endorsed: endorsed-professional }
      {
        skill-areas: skill-areas,
        endorsement-strength: endorsement-strength,
        endorsement-text: endorsement-text,
        timestamp: block-height,
        verification-status: "verified",
        mutual-endorsement: false
      }
    )
    
    ;; Update endorsed professional's credentials
    (let (
      (new-endorsement-count (+ (get endorsement-count endorsed-credentials) u1))
      (new-credibility (calculate-credibility-score
        (get total-tokens endorsed-credentials)
        new-endorsement-count
        (get skill-validations endorsed-credentials)
        u0
      ))
    )
      (map-set professional-credentials
        { professional: endorsed-professional }
        (merge endorsed-credentials {
          endorsement-count: new-endorsement-count,
          credibility-score: new-credibility,
          last-activity: block-height
        })
      )
    )
    
    ;; Reward endorser with small token amount
    (try! (ft-mint? reputation-token u10 tx-sender))
    (try! (update-reputation-rank endorsed-professional))
    (ok true)
  )
)

;; Track career progression
(define-public (update-career-progression
    (professional principal)
    (milestone (string-ascii 64))
    (contribution-type (string-ascii 32))
    (impact-score uint)
  )
  (let (
    (current-progression (map-get? career-progression { professional: professional }))
    (prof-credentials (unwrap! (map-get? professional-credentials { professional: professional }) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match current-progression
      existing-progression
      (let (
        (current-milestones (get career-milestones existing-progression))
        (updated-milestones (unwrap! (as-max-len? (append current-milestones milestone) u10) err-invalid-amount))
        (new-contribution-points (+ (get contribution-points existing-progression) impact-score))
      )
        (map-set career-progression
          { professional: professional }
          (merge existing-progression {
            career-milestones: updated-milestones,
            contribution-points: new-contribution-points,
            community-impact: (+ (get community-impact existing-progression) impact-score)
          })
        )
      )
      ;; Create new progression record
      (map-set career-progression
        { professional: professional }
        {
          career-milestones: (list milestone),
          skill-growth-rate: u50,
          learning-velocity: u50,
          mentorship-score: u0,
          contribution-points: impact-score,
          leadership-tokens: u0,
          innovation-rewards: u0,
          community-impact: impact-score
        }
      )
    )
    
    ;; Reward progression with bonus tokens
    (let (
      (bonus-tokens (* impact-score u5))
    )
      (try! (ft-mint? reputation-token bonus-tokens professional))
      (ok bonus-tokens)
    )
  )
)

;; Reward community participation
(define-public (reward-participation
    (contributor principal)
    (activity-type (string-ascii 32))
    (quality-score uint)
    (hours-contributed uint)
  )
  (let (
    (contributions (unwrap! (map-get? community-contributions { contributor: contributor }) err-not-found))
    (reward-multiplier (if (is-eq activity-type "mentorship") u50
      (if (is-eq activity-type "assessment") u25
        (if (is-eq activity-type "governance") u75 u20)
      )
    ))
    (base-reward (* hours-contributed reward-multiplier))
    (quality-bonus (/ (* base-reward quality-score) u100))
    (total-reward (+ base-reward quality-bonus))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    ;; Update contribution record
    (map-set community-contributions
      { contributor: contributor }
      (merge contributions {
        assessments-given: (if (is-eq activity-type "assessment") 
          (+ (get assessments-given contributions) u1) 
          (get assessments-given contributions)
        ),
        mentorship-hours: (if (is-eq activity-type "mentorship")
          (+ (get mentorship-hours contributions) hours-contributed)
          (get mentorship-hours contributions)
        ),
        governance-participation: (if (is-eq activity-type "governance")
          (+ (get governance-participation contributions) u1)
          (get governance-participation contributions)
        )
      })
    )
    
    ;; Mint reward tokens
    (try! (ft-mint? reputation-token total-reward contributor))
    (ok total-reward)
  )
)

;; Initialize reputation tiers
(define-public (setup-reputation-tiers)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    ;; Novice tier
    (map-set reputation-tiers
      { tier-level: u1 }
      {
        tier-name: "Novice",
        min-tokens: u0,
        min-endorsements: u0,
        min-validations: u0,
        benefits: (list "Basic profile" "Skill assessments" "Community access" "Learning resources" "Peer networking"),
        voting-weight: u1
      }
    )
    
    ;; Junior tier
    (map-set reputation-tiers
      { tier-level: u2 }
      {
        tier-name: "Junior",
        min-tokens: u1000,
        min-endorsements: u3,
        min-validations: u5,
        benefits: (list "Enhanced profile" "Priority support" "Mentorship access" "Advanced assessments" "Project opportunities"),
        voting-weight: u2
      }
    )
    
    ;; Senior tier
    (map-set reputation-tiers
      { tier-level: u3 }
      {
        tier-name: "Senior",
        min-tokens: u5000,
        min-endorsements: u10,
        min-validations: u15,
        benefits: (list "Premium profile" "Assessment creation" "Mentorship rewards" "Industry recognition" "Leadership opportunities"),
        voting-weight: u5
      }
    )
    
    ;; Expert tier
    (map-set reputation-tiers
      { tier-level: u4 }
      {
        tier-name: "Expert",
        min-tokens: u20000,
        min-endorsements: u25,
        min-validations: u30,
        benefits: (list "Expert certification" "Platform governance" "Revenue sharing" "Speaking opportunities" "Advisory positions"),
        voting-weight: u10
      }
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get professional credentials
(define-read-only (get-professional-credentials (professional principal))
  (map-get? professional-credentials { professional: professional })
)

;; Get peer endorsement
(define-read-only (get-peer-endorsement (endorser principal) (endorsed principal))
  (map-get? peer-endorsements { endorser: endorser, endorsed: endorsed })
)

;; Get career progression
(define-read-only (get-career-progression (professional principal))
  (map-get? career-progression { professional: professional })
)

;; Get token distribution details
(define-read-only (get-token-distribution (distribution-id (string-ascii 64)))
  (map-get? token-distributions { distribution-id: distribution-id })
)

;; Get community contributions
(define-read-only (get-community-contributions (contributor principal))
  (map-get? community-contributions { contributor: contributor })
)

;; Get reputation tier information
(define-read-only (get-reputation-tier (tier-level uint))
  (map-get? reputation-tiers { tier-level: tier-level })
)

;; Get token balance
(define-read-only (get-token-balance (professional principal))
  (ft-get-balance reputation-token professional)
)

;; Get platform statistics
(define-read-only (get-platform-statistics)
  {
    total-supply: (var-get total-token-supply),
    circulating-supply: (var-get circulating-supply),
    total-professionals: (var-get total-professionals),
    total-distributions: (var-get distribution-counter),
    community-pool: (var-get community-pool),
    platform-treasury: (var-get platform-treasury)
  }
)

;; Calculate potential credibility score
(define-read-only (calculate-potential-credibility 
    (tokens uint) 
    (endorsements uint) 
    (validations uint)
    (contributions uint)
  )
  (calculate-credibility-score tokens endorsements validations contributions)
)


;; title: reputation-token-system
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

