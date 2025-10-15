;; Skill Assessment Engine Contract
;; Conduct peer-to-peer skill assessments, validate practical demonstrations,
;; manage assessment criteria, track skill improvements, and maintain assessment integrity

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-assessment (err u103))
(define-constant err-already-assessed (err u104))
(define-constant err-insufficient-assessors (err u105))
(define-constant err-invalid-skill (err u106))
(define-constant err-assessment-closed (err u107))

;; Data structures
(define-map skill-assessments
  { assessment-id: (string-ascii 64) }
  {
    professional: principal,
    skill-category: (string-ascii 32),
    skill-name: (string-ascii 64),
    demonstration-url: (string-ascii 256),
    description: (string-ascii 512),
    difficulty-level: uint,
    required-assessors: uint,
    current-assessors: uint,
    total-score: uint,
    average-score: uint,
    status: (string-ascii 16),
    created-at: uint,
    completed-at: uint
  }
)

(define-map assessment-criteria
  { skill-category: (string-ascii 32) }
  {
    criteria: (list 5 (string-ascii 64)),
    weight-distribution: (list 5 uint),
    min-score: uint,
    max-score: uint,
    pass-threshold: uint,
    assessor-requirements: (string-ascii 128),
    last-updated: uint
  }
)

(define-map individual-assessments
  { assessment-id: (string-ascii 64), assessor: principal }
  {
    scores: (list 5 uint),
    overall-score: uint,
    feedback: (string-ascii 512),
    assessment-quality: uint,
    submitted-at: uint,
    is-verified: bool
  }
)

(define-map professional-profiles
  { professional: principal }
  {
    username: (string-ascii 32),
    bio: (string-ascii 256),
    expertise-areas: (list 5 (string-ascii 32)),
    total-assessments: uint,
    completed-assessments: uint,
    average-skill-score: uint,
    reputation-level: uint,
    joined-at: uint
  }
)

(define-map skill-progress
  { professional: principal, skill-name: (string-ascii 64) }
  {
    current-level: uint,
    historical-scores: (list 10 uint),
    improvement-rate: uint,
    last-assessment: uint,
    total-attempts: uint,
    best-score: uint,
    certifications: (list 3 (string-ascii 64))
  }
)

(define-map assessor-qualifications
  { assessor: principal }
  {
    qualified-skills: (list 10 (string-ascii 32)),
    assessment-quality-score: uint,
    total-assessments-given: uint,
    assessment-accuracy: uint,
    peer-ratings: uint,
    is-certified-assessor: bool,
    specializations: (list 3 (string-ascii 32))
  }
)

(define-map demonstration-metadata
  { assessment-id: (string-ascii 64) }
  {
    file-type: (string-ascii 16),
    file-size: uint,
    submission-hash: (string-ascii 64),
    verification-status: (string-ascii 16),
    plagiarism-check: bool,
    technical-requirements: (list 5 (string-ascii 64))
  }
)

;; Data variables
(define-data-var assessment-counter uint u0)
(define-data-var total-professionals uint u0)
(define-data-var total-skills-assessed uint u0)
(define-data-var platform-quality-score uint u85)

;; Private functions
(define-private (is-authorized-assessor (assessor principal) (skill-category (string-ascii 32)))
  (let (
    (assessor-info (map-get? assessor-qualifications { assessor: assessor }))
  )
    (match assessor-info
      qualifications
      (and 
        (>= (get assessment-quality-score qualifications) u70)
        (is-some (index-of (get qualified-skills qualifications) skill-category))
      )
      false
    )
  )
)

(define-private (generate-assessment-id (counter uint))
  (concat "ASSESS-" (int-to-ascii counter))
)

(define-private (calculate-average-score (total-score uint) (assessor-count uint))
  (if (> assessor-count u0)
    (/ total-score assessor-count)
    u0
  )
)

(define-private (calculate-skill-level (score uint))
  (if (>= score u90) u5
    (if (>= score u80) u4
      (if (>= score u70) u3
        (if (>= score u60) u2 u1)
      )
    )
  )
)

(define-private (update-professional-stats (professional principal) (new-score uint))
  (let (
    (profile (unwrap! (map-get? professional-profiles { professional: professional }) (err u0)))
    (current-total (get total-assessments profile))
    (current-completed (get completed-assessments profile))
    (current-average (get average-skill-score profile))
    (new-completed (+ current-completed u1))
    (new-average (/ (+ (* current-average current-completed) new-score) new-completed))
  )
    (map-set professional-profiles
      { professional: professional }
      (merge profile {
        completed-assessments: new-completed,
        average-skill-score: new-average,
        reputation-level: (calculate-skill-level new-average)
      })
    )
    (ok true)
  )
)

;; Public functions

;; Register as a professional on the platform
(define-public (register-professional 
    (username (string-ascii 32))
    (bio (string-ascii 256))
    (expertise-areas (list 5 (string-ascii 32)))
  )
  (let (
    (current-count (+ (var-get total-professionals) u1))
  )
    (asserts! (is-none (map-get? professional-profiles { professional: tx-sender })) err-already-assessed)
    (map-set professional-profiles
      { professional: tx-sender }
      {
        username: username,
        bio: bio,
        expertise-areas: expertise-areas,
        total-assessments: u0,
        completed-assessments: u0,
        average-skill-score: u0,
        reputation-level: u1,
        joined-at: block-height
      }
    )
    (var-set total-professionals current-count)
    (ok true)
  )
)

;; Create a new skill assessment
(define-public (create-assessment
    (skill-category (string-ascii 32))
    (skill-name (string-ascii 64))
    (demonstration-url (string-ascii 256))
    (description (string-ascii 512))
    (difficulty-level uint)
  )
  (let (
    (counter (+ (var-get assessment-counter) u1))
    (assessment-id (generate-assessment-id counter))
    (required-assessors (if (>= difficulty-level u4) u5 u3))
  )
    (asserts! (is-some (map-get? professional-profiles { professional: tx-sender })) err-unauthorized)
    (asserts! (and (>= difficulty-level u1) (<= difficulty-level u5)) err-invalid-assessment)
    (map-set skill-assessments
      { assessment-id: assessment-id }
      {
        professional: tx-sender,
        skill-category: skill-category,
        skill-name: skill-name,
        demonstration-url: demonstration-url,
        description: description,
        difficulty-level: difficulty-level,
        required-assessors: required-assessors,
        current-assessors: u0,
        total-score: u0,
        average-score: u0,
        status: "pending",
        created-at: block-height,
        completed-at: u0
      }
    )
    (var-set assessment-counter counter)
    (ok assessment-id)
  )
)

;; Conduct peer assessment
(define-public (conduct-assessment
    (assessment-id (string-ascii 64))
    (scores (list 5 uint))
    (feedback (string-ascii 512))
  )
  (let (
    (assessment (unwrap! (map-get? skill-assessments { assessment-id: assessment-id }) err-not-found))
    (skill-category (get skill-category assessment))
    (professional (get professional assessment))
    (overall-score (fold + scores u0))
    (current-assessors (get current-assessors assessment))
    (new-assessor-count (+ current-assessors u1))
    (new-total-score (+ (get total-score assessment) overall-score))
    (new-average (calculate-average-score new-total-score new-assessor-count))
  )
    (asserts! (not (is-eq tx-sender professional)) err-unauthorized)
    (asserts! (is-eq (get status assessment) "pending") err-assessment-closed)
    (asserts! (is-authorized-assessor tx-sender skill-category) err-unauthorized)
    (asserts! (is-none (map-get? individual-assessments { assessment-id: assessment-id, assessor: tx-sender })) err-already-assessed)
    
    ;; Record individual assessment
    (map-set individual-assessments
      { assessment-id: assessment-id, assessor: tx-sender }
      {
        scores: scores,
        overall-score: overall-score,
        feedback: feedback,
        assessment-quality: u85,
        submitted-at: block-height,
        is-verified: true
      }
    )
    
    ;; Update main assessment record
    (map-set skill-assessments
      { assessment-id: assessment-id }
      (merge assessment {
        current-assessors: new-assessor-count,
        total-score: new-total-score,
        average-score: new-average,
        status: (if (>= new-assessor-count (get required-assessors assessment)) "completed" "pending")
      })
    )
    
    ;; Update professional stats if assessment is complete
    (if (>= new-assessor-count (get required-assessors assessment))
      (begin
        (try! (update-professional-stats professional new-average))
        (map-set skill-assessments
          { assessment-id: assessment-id }
          (merge assessment {
            current-assessors: new-assessor-count,
            total-score: new-total-score,
            average-score: new-average,
            status: "completed",
            completed-at: block-height
          })
        )
        (var-set total-skills-assessed (+ (var-get total-skills-assessed) u1))
        (ok "assessment-completed")
      )
      (ok "assessment-recorded")
    )
  )
)

;; Update assessment criteria for a skill category
(define-public (update-criteria
    (skill-category (string-ascii 32))
    (criteria (list 5 (string-ascii 64)))
    (weight-distribution (list 5 uint))
    (pass-threshold uint)
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set assessment-criteria
      { skill-category: skill-category }
      {
        criteria: criteria,
        weight-distribution: weight-distribution,
        min-score: u0,
        max-score: u100,
        pass-threshold: pass-threshold,
        assessor-requirements: "Minimum 70 quality score required",
        last-updated: block-height
      }
    )
    (ok true)
  )
)

;; Qualify an assessor for specific skills
(define-public (qualify-assessor
    (assessor principal)
    (qualified-skills (list 10 (string-ascii 32)))
    (specializations (list 3 (string-ascii 32)))
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set assessor-qualifications
      { assessor: assessor }
      {
        qualified-skills: qualified-skills,
        assessment-quality-score: u85,
        total-assessments-given: u0,
        assessment-accuracy: u80,
        peer-ratings: u85,
        is-certified-assessor: true,
        specializations: specializations
      }
    )
    (ok true)
  )
)

;; Track skill progress for a professional
(define-public (track-progress
    (professional principal)
    (skill-name (string-ascii 64))
    (new-score uint)
  )
  (let (
    (existing-progress (map-get? skill-progress { professional: professional, skill-name: skill-name }))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match existing-progress
      current-progress
      (let (
        (current-scores (get historical-scores current-progress))
        (updated-scores (unwrap! (as-max-len? (append current-scores new-score) u10) err-invalid-assessment))
        (new-attempts (+ (get total-attempts current-progress) u1))
        (new-best (if (> new-score (get best-score current-progress)) new-score (get best-score current-progress)))
      )
        (map-set skill-progress
          { professional: professional, skill-name: skill-name }
          (merge current-progress {
            current-level: (calculate-skill-level new-score),
            historical-scores: updated-scores,
            last-assessment: block-height,
            total-attempts: new-attempts,
            best-score: new-best
          })
        )
      )
      ;; Create new progress record
      (map-set skill-progress
        { professional: professional, skill-name: skill-name }
        {
          current-level: (calculate-skill-level new-score),
          historical-scores: (list new-score),
          improvement-rate: u0,
          last-assessment: block-height,
          total-attempts: u1,
          best-score: new-score,
          certifications: (list)
        }
      )
    )
    (ok true)
  )
)

;; Read-only functions

;; Get assessment details
(define-read-only (get-assessment-info (assessment-id (string-ascii 64)))
  (map-get? skill-assessments { assessment-id: assessment-id })
)

;; Get professional profile
(define-read-only (get-professional-profile (professional principal))
  (map-get? professional-profiles { professional: professional })
)

;; Get individual assessment details
(define-read-only (get-individual-assessment (assessment-id (string-ascii 64)) (assessor principal))
  (map-get? individual-assessments { assessment-id: assessment-id, assessor: assessor })
)

;; Get skill progress
(define-read-only (get-skill-progress (professional principal) (skill-name (string-ascii 64)))
  (map-get? skill-progress { professional: professional, skill-name: skill-name })
)

;; Get assessor qualifications
(define-read-only (get-assessor-qualifications (assessor principal))
  (map-get? assessor-qualifications { assessor: assessor })
)

;; Get assessment criteria
(define-read-only (get-assessment-criteria (skill-category (string-ascii 32)))
  (map-get? assessment-criteria { skill-category: skill-category })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-assessments: (var-get assessment-counter),
    total-professionals: (var-get total-professionals),
    completed-skills: (var-get total-skills-assessed),
    platform-quality: (var-get platform-quality-score)
  }
)

;; Check if assessment is complete
(define-read-only (is-assessment-complete (assessment-id (string-ascii 64)))
  (match (map-get? skill-assessments { assessment-id: assessment-id })
    assessment
    (is-eq (get status assessment) "completed")
    false
  )
)


;; title: skill-assessment-engine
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

