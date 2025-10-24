;; Nonprofit Project Matching System
;; Manages project creation, volunteer matching, and impact tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-input (err u204))
(define-constant err-project-full (err u205))
(define-constant err-already-matched (err u206))
(define-constant err-project-closed (err u207))

;; Data Variables
(define-data-var project-id-nonce uint u0)
(define-data-var match-id-nonce uint u0)
(define-data-var completion-certificate-nonce uint u0)

;; Data Maps
(define-map nonprofits
  { nonprofit-id: principal }
  {
    name: (string-ascii 100),
    mission: (string-utf8 500),
    registered-at: uint,
    is-verified: bool,
    total-projects: uint,
    total-volunteers-engaged: uint
  }
)

(define-map projects
  { project-id: uint }
  {
    nonprofit: principal,
    title: (string-ascii 150),
    description: (string-utf8 1000),
    required-skills: (list 10 (string-ascii 50)),
    min-time-commitment: uint,
    max-time-commitment: uint,
    volunteer-slots: uint,
    filled-slots: uint,
    created-at: uint,
    start-date: uint,
    end-date: uint,
    status: (string-ascii 20),
    location-required: bool,
    is-remote: bool
  }
)

(define-map project-matches
  { match-id: uint }
  {
    project-id: uint,
    volunteer-id: uint,
    volunteer-wallet: principal,
    matched-at: uint,
    match-score: uint,
    status: (string-ascii 20),
    hours-committed: uint,
    hours-completed: uint,
    is-manual-override: bool
  }
)

(define-map volunteer-project-match
  { volunteer-id: uint, project-id: uint }
  { match-id: uint }
)

(define-map project-skill-requirements
  { project-id: uint, skill-index: uint }
  {
    skill-name: (string-ascii 50),
    required-proficiency: uint,
    is-mandatory: bool
  }
)

(define-map project-timeline
  { project-id: uint, milestone-id: uint }
  {
    milestone-name: (string-ascii 100),
    target-date: uint,
    is-completed: bool,
    completed-at: (optional uint)
  }
)

(define-map volunteer-impact
  { volunteer-id: uint, project-id: uint }
  {
    impact-score: uint,
    feedback-received: bool,
    feedback-text: (optional (string-utf8 500)),
    rating: uint,
    rated-by: (optional principal),
    rated-at: (optional uint)
  }
)

(define-map completion-certificates
  { certificate-id: uint }
  {
    volunteer-id: uint,
    project-id: uint,
    issued-at: uint,
    issued-by: principal,
    certificate-hash: (buff 32),
    hours-verified: uint
  }
)

(define-map volunteer-recognition
  { volunteer-id: uint }
  {
    total-projects-completed: uint,
    total-impact-score: uint,
    badges-earned: (list 20 (string-ascii 30)),
    last-updated: uint
  }
)

(define-map project-recommendations
  { volunteer-id: uint, recommendation-index: uint }
  {
    project-id: uint,
    match-score: uint,
    recommended-at: uint,
    reasoning: (string-utf8 300)
  }
)

;; Read-only functions
(define-read-only (get-nonprofit (nonprofit-id principal))
  (map-get? nonprofits { nonprofit-id: nonprofit-id })
)

(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-match (match-id uint))
  (map-get? project-matches { match-id: match-id })
)

(define-read-only (get-volunteer-project-match (volunteer-id uint) (project-id uint))
  (match (map-get? volunteer-project-match { volunteer-id: volunteer-id, project-id: project-id })
    match-data (get-match (get match-id match-data))
    none
  )
)

(define-read-only (get-project-skill-requirement (project-id uint) (skill-index uint))
  (map-get? project-skill-requirements { project-id: project-id, skill-index: skill-index })
)

(define-read-only (get-project-milestone (project-id uint) (milestone-id uint))
  (map-get? project-timeline { project-id: project-id, milestone-id: milestone-id })
)

(define-read-only (get-volunteer-impact (volunteer-id uint) (project-id uint))
  (map-get? volunteer-impact { volunteer-id: volunteer-id, project-id: project-id })
)

(define-read-only (get-completion-certificate (certificate-id uint))
  (map-get? completion-certificates { certificate-id: certificate-id })
)

(define-read-only (get-volunteer-recognition (volunteer-id uint))
  (map-get? volunteer-recognition { volunteer-id: volunteer-id })
)

(define-read-only (get-project-recommendation (volunteer-id uint) (recommendation-index uint))
  (map-get? project-recommendations { volunteer-id: volunteer-id, recommendation-index: recommendation-index })
)

;; Public functions
(define-public (register-nonprofit (name (string-ascii 100)) (mission (string-utf8 500)))
  (let
    (
      (existing (map-get? nonprofits { nonprofit-id: tx-sender }))
    )
    (asserts! (is-none existing) err-already-exists)
    (asserts! (> (len name) u0) err-invalid-input)
    
    (ok (map-set nonprofits
      { nonprofit-id: tx-sender }
      {
        name: name,
        mission: mission,
        registered-at: stacks-block-height,
        is-verified: false,
        total-projects: u0,
        total-volunteers-engaged: u0
      }
    ))
  )
)

(define-public (create-project (title (string-ascii 150)) (description (string-utf8 1000))
                               (required-skills (list 10 (string-ascii 50)))
                               (min-time-commitment uint) (max-time-commitment uint)
                               (volunteer-slots uint) (start-date uint) (end-date uint)
                               (location-required bool) (is-remote bool))
  (let
    (
      (new-id (+ (var-get project-id-nonce) u1))
      (nonprofit (unwrap! (get-nonprofit tx-sender) err-not-found))
    )
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> volunteer-slots u0) err-invalid-input)
    (asserts! (< start-date end-date) err-invalid-input)
    
    (map-set projects
      { project-id: new-id }
      {
        nonprofit: tx-sender,
        title: title,
        description: description,
        required-skills: required-skills,
        min-time-commitment: min-time-commitment,
        max-time-commitment: max-time-commitment,
        volunteer-slots: volunteer-slots,
        filled-slots: u0,
        created-at: stacks-block-height,
        start-date: start-date,
        end-date: end-date,
        status: "open",
        location-required: location-required,
        is-remote: is-remote
      }
    )
    
    (map-set nonprofits
      { nonprofit-id: tx-sender }
      (merge nonprofit { total-projects: (+ (get total-projects nonprofit) u1) })
    )
    
    (var-set project-id-nonce new-id)
    (ok new-id)
  )
)

(define-public (add-project-skill-requirement (project-id uint) (skill-index uint)
                                               (skill-name (string-ascii 50))
                                               (required-proficiency uint) (is-mandatory bool))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
    )
    (asserts! (is-eq (get nonprofit project) tx-sender) err-unauthorized)
    (asserts! (> (len skill-name) u0) err-invalid-input)
    (asserts! (<= required-proficiency u5) err-invalid-input)
    
    (ok (map-set project-skill-requirements
      { project-id: project-id, skill-index: skill-index }
      {
        skill-name: skill-name,
        required-proficiency: required-proficiency,
        is-mandatory: is-mandatory
      }
    ))
  )
)

(define-public (create-match (project-id uint) (volunteer-id uint) (volunteer-wallet principal)
                             (match-score uint) (hours-committed uint) (is-manual-override bool))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
      (new-match-id (+ (var-get match-id-nonce) u1))
      (existing-match (map-get? volunteer-project-match { volunteer-id: volunteer-id, project-id: project-id }))
    )
    (asserts! (is-none existing-match) err-already-matched)
    (asserts! (is-eq (get status project) "open") err-project-closed)
    (asserts! (< (get filled-slots project) (get volunteer-slots project)) err-project-full)
    (asserts! (<= match-score u100) err-invalid-input)
    
    (map-set project-matches
      { match-id: new-match-id }
      {
        project-id: project-id,
        volunteer-id: volunteer-id,
        volunteer-wallet: volunteer-wallet,
        matched-at: stacks-block-height,
        match-score: match-score,
        status: "active",
        hours-committed: hours-committed,
        hours-completed: u0,
        is-manual-override: is-manual-override
      }
    )
    
    (map-set volunteer-project-match
      { volunteer-id: volunteer-id, project-id: project-id }
      { match-id: new-match-id }
    )
    
    (map-set projects
      { project-id: project-id }
      (merge project { filled-slots: (+ (get filled-slots project) u1) })
    )
    
    (var-set match-id-nonce new-match-id)
    (ok new-match-id)
  )
)

(define-public (update-match-status (match-id uint) (new-status (string-ascii 20)))
  (let
    (
      (match (unwrap! (get-match match-id) err-not-found))
      (project (unwrap! (get-project (get project-id match)) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get nonprofit project)) 
                  (is-eq tx-sender (get volunteer-wallet match))) err-unauthorized)
    
    (ok (map-set project-matches
      { match-id: match-id }
      (merge match { status: new-status })
    ))
  )
)

(define-public (update-hours-completed (match-id uint) (hours uint))
  (let
    (
      (match (unwrap! (get-match match-id) err-not-found))
      (new-total (+ (get hours-completed match) hours))
    )
    (ok (map-set project-matches
      { match-id: match-id }
      (merge match { hours-completed: new-total })
    ))
  )
)

(define-public (add-project-milestone (project-id uint) (milestone-id uint)
                                       (milestone-name (string-ascii 100)) (target-date uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
    )
    (asserts! (is-eq (get nonprofit project) tx-sender) err-unauthorized)
    (asserts! (> (len milestone-name) u0) err-invalid-input)
    
    (ok (map-set project-timeline
      { project-id: project-id, milestone-id: milestone-id }
      {
        milestone-name: milestone-name,
        target-date: target-date,
        is-completed: false,
        completed-at: none
      }
    ))
  )
)

(define-public (complete-milestone (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
      (milestone (unwrap! (get-project-milestone project-id milestone-id) err-not-found))
    )
    (asserts! (is-eq (get nonprofit project) tx-sender) err-unauthorized)
    
    (ok (map-set project-timeline
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone {
        is-completed: true,
        completed-at: (some stacks-block-height)
      })
    ))
  )
)

(define-public (record-volunteer-impact (volunteer-id uint) (project-id uint) (impact-score uint)
                                        (feedback-text (optional (string-utf8 500))) (rating uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
    )
    (asserts! (is-eq (get nonprofit project) tx-sender) err-unauthorized)
    (asserts! (<= impact-score u100) err-invalid-input)
    (asserts! (<= rating u5) err-invalid-input)
    
    (ok (map-set volunteer-impact
      { volunteer-id: volunteer-id, project-id: project-id }
      {
        impact-score: impact-score,
        feedback-received: true,
        feedback-text: feedback-text,
        rating: rating,
        rated-by: (some tx-sender),
        rated-at: (some stacks-block-height)
      }
    ))
  )
)

(define-public (issue-completion-certificate (volunteer-id uint) (project-id uint)
                                             (certificate-hash (buff 32)) (hours-verified uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
      (new-cert-id (+ (var-get completion-certificate-nonce) u1))
    )
    (asserts! (is-eq (get nonprofit project) tx-sender) err-unauthorized)
    
    (map-set completion-certificates
      { certificate-id: new-cert-id }
      {
        volunteer-id: volunteer-id,
        project-id: project-id,
        issued-at: stacks-block-height,
        issued-by: tx-sender,
        certificate-hash: certificate-hash,
        hours-verified: hours-verified
      }
    )
    
    (var-set completion-certificate-nonce new-cert-id)
    (ok new-cert-id)
  )
)

(define-public (update-volunteer-recognition (volunteer-id uint) (badges (list 20 (string-ascii 30))))
  (let
    (
      (existing (map-get? volunteer-recognition { volunteer-id: volunteer-id }))
    )
    (match existing
      current-recognition
        (ok (map-set volunteer-recognition
          { volunteer-id: volunteer-id }
          (merge current-recognition {
            badges-earned: badges,
            last-updated: stacks-block-height
          })
        ))
      (ok (map-set volunteer-recognition
        { volunteer-id: volunteer-id }
        {
          total-projects-completed: u0,
          total-impact-score: u0,
          badges-earned: badges,
          last-updated: stacks-block-height
        }
      ))
    )
  )
)

(define-public (add-project-recommendation (volunteer-id uint) (recommendation-index uint)
                                           (project-id uint) (match-score uint)
                                           (reasoning (string-utf8 300)))
  (begin
    (asserts! (<= match-score u100) err-invalid-input)
    
    (ok (map-set project-recommendations
      { volunteer-id: volunteer-id, recommendation-index: recommendation-index }
      {
        project-id: project-id,
        match-score: match-score,
        recommended-at: stacks-block-height,
        reasoning: reasoning
      }
    ))
  )
)

(define-public (update-project-status (project-id uint) (new-status (string-ascii 20)))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
    )
    (asserts! (is-eq (get nonprofit project) tx-sender) err-unauthorized)
    
    (ok (map-set projects
      { project-id: project-id }
      (merge project { status: new-status })
    ))
  )
)

(define-public (verify-nonprofit (nonprofit-id principal))
  (let
    (
      (nonprofit (unwrap! (get-nonprofit nonprofit-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (ok (map-set nonprofits
      { nonprofit-id: nonprofit-id }
      (merge nonprofit { is-verified: true })
    ))
  )
)

;; title: nonprofit-project-matching-system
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

