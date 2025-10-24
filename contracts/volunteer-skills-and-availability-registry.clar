;; Volunteer Skills and Availability Registry
;; Manages volunteer profiles, skills, availability, and verification status

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-verification-required (err u105))

;; Data Variables
(define-data-var volunteer-id-nonce uint u0)
(define-data-var skill-id-nonce uint u0)
(define-data-var background-check-fee uint u1000000)

;; Data Maps
(define-map volunteers
  { volunteer-id: uint }
  {
    wallet: principal,
    name: (string-ascii 100),
    bio: (string-utf8 500),
    created-at: uint,
    is-active: bool,
    background-check-status: (string-ascii 20),
    verification-level: uint,
    total-hours: uint,
    rating: uint
  }
)

(define-map volunteer-by-wallet
  { wallet: principal }
  { volunteer-id: uint }
)

(define-map volunteer-skills
  { volunteer-id: uint, skill-id: uint }
  {
    skill-name: (string-ascii 50),
    proficiency-level: uint,
    years-experience: uint,
    is-verified: bool,
    verified-by: (optional principal),
    verified-at: (optional uint)
  }
)

(define-map volunteer-availability
  { volunteer-id: uint, day-of-week: uint }
  {
    is-available: bool,
    start-hour: uint,
    end-hour: uint,
    max-hours-per-week: uint
  }
)

(define-map volunteer-languages
  { volunteer-id: uint, language: (string-ascii 30) }
  { proficiency: uint }
)

(define-map volunteer-accommodations
  { volunteer-id: uint }
  {
    needs-transportation: bool,
    needs-accessibility: bool,
    accommodation-notes: (string-utf8 300),
    preferred-location-radius: uint
  }
)

(define-map training-records
  { volunteer-id: uint, training-id: uint }
  {
    training-name: (string-ascii 100),
    completed-at: uint,
    expires-at: (optional uint),
    issuer: principal,
    certificate-hash: (optional (buff 32))
  }
)

(define-map volunteer-references
  { volunteer-id: uint, reference-id: uint }
  {
    reference-name: (string-ascii 100),
    organization: (string-ascii 100),
    contact-verified: bool,
    added-at: uint
  }
)

;; Read-only functions
(define-read-only (get-volunteer (volunteer-id uint))
  (map-get? volunteers { volunteer-id: volunteer-id })
)

(define-read-only (get-volunteer-by-wallet (wallet principal))
  (match (map-get? volunteer-by-wallet { wallet: wallet })
    volunteer-data (get-volunteer (get volunteer-id volunteer-data))
    none
  )
)

(define-read-only (get-volunteer-skill (volunteer-id uint) (skill-id uint))
  (map-get? volunteer-skills { volunteer-id: volunteer-id, skill-id: skill-id })
)

(define-read-only (get-volunteer-availability (volunteer-id uint) (day-of-week uint))
  (map-get? volunteer-availability { volunteer-id: volunteer-id, day-of-week: day-of-week })
)

(define-read-only (get-volunteer-language (volunteer-id uint) (language (string-ascii 30)))
  (map-get? volunteer-languages { volunteer-id: volunteer-id, language: language })
)

(define-read-only (get-volunteer-accommodations (volunteer-id uint))
  (map-get? volunteer-accommodations { volunteer-id: volunteer-id })
)

(define-read-only (get-training-record (volunteer-id uint) (training-id uint))
  (map-get? training-records { volunteer-id: volunteer-id, training-id: training-id })
)

(define-read-only (get-volunteer-reference (volunteer-id uint) (reference-id uint))
  (map-get? volunteer-references { volunteer-id: volunteer-id, reference-id: reference-id })
)

(define-read-only (get-background-check-fee)
  (ok (var-get background-check-fee))
)

;; Public functions
(define-public (register-volunteer (name (string-ascii 100)) (bio (string-utf8 500)))
  (let
    (
      (new-id (+ (var-get volunteer-id-nonce) u1))
      (existing (map-get? volunteer-by-wallet { wallet: tx-sender }))
    )
    (asserts! (is-none existing) err-already-exists)
    (asserts! (> (len name) u0) err-invalid-input)
    
    (map-set volunteers
      { volunteer-id: new-id }
      {
        wallet: tx-sender,
        name: name,
        bio: bio,
        created-at: stacks-block-height,
        is-active: true,
        background-check-status: "pending",
        verification-level: u0,
        total-hours: u0,
        rating: u0
      }
    )
    
    (map-set volunteer-by-wallet
      { wallet: tx-sender }
      { volunteer-id: new-id }
    )
    
    (var-set volunteer-id-nonce new-id)
    (ok new-id)
  )
)

(define-public (add-skill (volunteer-id uint) (skill-id uint) (skill-name (string-ascii 50)) 
                          (proficiency-level uint) (years-experience uint))
  (let
    (
      (volunteer (unwrap! (get-volunteer volunteer-id) err-not-found))
    )
    (asserts! (is-eq (get wallet volunteer) tx-sender) err-unauthorized)
    (asserts! (> (len skill-name) u0) err-invalid-input)
    (asserts! (<= proficiency-level u5) err-invalid-input)
    
    (ok (map-set volunteer-skills
      { volunteer-id: volunteer-id, skill-id: skill-id }
      {
        skill-name: skill-name,
        proficiency-level: proficiency-level,
        years-experience: years-experience,
        is-verified: false,
        verified-by: none,
        verified-at: none
      }
    ))
  )
)

(define-public (set-availability (volunteer-id uint) (day-of-week uint) (is-available bool)
                                  (start-hour uint) (end-hour uint) (max-hours-per-week uint))
  (let
    (
      (volunteer (unwrap! (get-volunteer volunteer-id) err-not-found))
    )
    (asserts! (is-eq (get wallet volunteer) tx-sender) err-unauthorized)
    (asserts! (< day-of-week u7) err-invalid-input)
    (asserts! (< start-hour u24) err-invalid-input)
    (asserts! (<= end-hour u24) err-invalid-input)
    (asserts! (< start-hour end-hour) err-invalid-input)
    
    (ok (map-set volunteer-availability
      { volunteer-id: volunteer-id, day-of-week: day-of-week }
      {
        is-available: is-available,
        start-hour: start-hour,
        end-hour: end-hour,
        max-hours-per-week: max-hours-per-week
      }
    ))
  )
)

(define-public (add-language (volunteer-id uint) (language (string-ascii 30)) (proficiency uint))
  (let
    (
      (volunteer (unwrap! (get-volunteer volunteer-id) err-not-found))
    )
    (asserts! (is-eq (get wallet volunteer) tx-sender) err-unauthorized)
    (asserts! (> (len language) u0) err-invalid-input)
    (asserts! (<= proficiency u5) err-invalid-input)
    
    (ok (map-set volunteer-languages
      { volunteer-id: volunteer-id, language: language }
      { proficiency: proficiency }
    ))
  )
)

(define-public (set-accommodations (volunteer-id uint) (needs-transportation bool) 
                                   (needs-accessibility bool) (accommodation-notes (string-utf8 300))
                                   (preferred-location-radius uint))
  (let
    (
      (volunteer (unwrap! (get-volunteer volunteer-id) err-not-found))
    )
    (asserts! (is-eq (get wallet volunteer) tx-sender) err-unauthorized)
    
    (ok (map-set volunteer-accommodations
      { volunteer-id: volunteer-id }
      {
        needs-transportation: needs-transportation,
        needs-accessibility: needs-accessibility,
        accommodation-notes: accommodation-notes,
        preferred-location-radius: preferred-location-radius
      }
    ))
  )
)

(define-public (add-training-record (volunteer-id uint) (training-id uint) 
                                    (training-name (string-ascii 100)) 
                                    (expires-at (optional uint))
                                    (certificate-hash (optional (buff 32))))
  (let
    (
      (volunteer (unwrap! (get-volunteer volunteer-id) err-not-found))
    )
    (asserts! (is-eq (get wallet volunteer) tx-sender) err-unauthorized)
    (asserts! (> (len training-name) u0) err-invalid-input)
    
    (ok (map-set training-records
      { volunteer-id: volunteer-id, training-id: training-id }
      {
        training-name: training-name,
        completed-at: stacks-block-height,
        expires-at: expires-at,
        issuer: tx-sender,
        certificate-hash: certificate-hash
      }
    ))
  )
)

(define-public (add-reference (volunteer-id uint) (reference-id uint) 
                               (reference-name (string-ascii 100))
                               (organization (string-ascii 100)))
  (let
    (
      (volunteer (unwrap! (get-volunteer volunteer-id) err-not-found))
    )
    (asserts! (is-eq (get wallet volunteer) tx-sender) err-unauthorized)
    (asserts! (> (len reference-name) u0) err-invalid-input)
    
    (ok (map-set volunteer-references
      { volunteer-id: volunteer-id, reference-id: reference-id }
      {
        reference-name: reference-name,
        organization: organization,
        contact-verified: false,
        added-at: stacks-block-height
      }
    ))
  )
)

(define-public (verify-skill (volunteer-id uint) (skill-id uint))
  (let
    (
      (skill (unwrap! (get-volunteer-skill volunteer-id skill-id) err-not-found))
    )
    (ok (map-set volunteer-skills
      { volunteer-id: volunteer-id, skill-id: skill-id }
      (merge skill {
        is-verified: true,
        verified-by: (some tx-sender),
        verified-at: (some stacks-block-height)
      })
    ))
  )
)

(define-public (update-background-check-status (volunteer-id uint) (status (string-ascii 20)))
  (let
    (
      (volunteer (unwrap! (get-volunteer volunteer-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (ok (map-set volunteers
      { volunteer-id: volunteer-id }
      (merge volunteer { background-check-status: status })
    ))
  )
)

(define-public (update-volunteer-hours (volunteer-id uint) (hours uint))
  (let
    (
      (volunteer (unwrap! (get-volunteer volunteer-id) err-not-found))
      (new-total (+ (get total-hours volunteer) hours))
    )
    (ok (map-set volunteers
      { volunteer-id: volunteer-id }
      (merge volunteer { total-hours: new-total })
    ))
  )
)

(define-public (update-volunteer-rating (volunteer-id uint) (rating uint))
  (let
    (
      (volunteer (unwrap! (get-volunteer volunteer-id) err-not-found))
    )
    (asserts! (<= rating u5) err-invalid-input)
    
    (ok (map-set volunteers
      { volunteer-id: volunteer-id }
      (merge volunteer { rating: rating })
    ))
  )
)

(define-public (set-volunteer-active-status (volunteer-id uint) (is-active bool))
  (let
    (
      (volunteer (unwrap! (get-volunteer volunteer-id) err-not-found))
    )
    (asserts! (is-eq (get wallet volunteer) tx-sender) err-unauthorized)
    
    (ok (map-set volunteers
      { volunteer-id: volunteer-id }
      (merge volunteer { is-active: is-active })
    ))
  )
)

(define-public (update-background-check-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set background-check-fee new-fee)
    (ok true)
  )
)

;; title: volunteer-skills-and-availability-registry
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

