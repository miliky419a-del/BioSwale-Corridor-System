;; Habitat Stewardship Contract
;; Reward volunteers for native planting and invasive removal

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u500))
(define-constant err-not-found (err u501))
(define-constant err-unauthorized (err u502))
(define-constant err-invalid-data (err u503))
(define-constant err-already-claimed (err u504))

;; Point values for activities
(define-constant points-per-native-plant u10)
(define-constant points-per-invasive-removed u15)
(define-constant points-per-volunteer-hour u50)
(define-constant points-per-education-session u100)

;; Data Variables
(define-data-var activity-id-nonce uint u0)
(define-data-var total-volunteer-hours uint u0)
(define-data-var total-natives-planted uint u0)
(define-data-var total-invasives-removed uint u0)
(define-data-var reward-pool uint u1000000)

;; Data Maps
(define-map volunteer-profiles
  { volunteer: principal }
  {
    total-points: uint,
    volunteer-hours: uint,
    plants-installed: uint,
    invasives-removed: uint,
    education-sessions: uint,
    registered-date: uint,
    certification-level: (string-ascii 20),
    active: bool
  }
)

(define-map stewardship-activities
  { activity-id: uint }
  {
    segment-id: uint,
    volunteer: principal,
    activity-type: (string-ascii 30),
    activity-date: uint,
    duration-hours: uint,
    native-species-planted: uint,
    invasive-species-removed: uint,
    area-covered-sqm: uint,
    verified: bool,
    points-awarded: uint
  }
)

(define-map planting-records
  { activity-id: uint }
  {
    species-list: (string-ascii 200),
    plant-count: uint,
    survival-rate-check-date: uint,
    survival-rate-percent: uint,
    care-instructions-followed: bool
  }
)

(define-map invasive-removal-records
  { activity-id: uint }
  {
    invasive-species: (string-ascii 100),
    removal-method: (string-ascii 50),
    biomass-removed-kg: uint,
    disposal-method: (string-ascii 50),
    follow-up-needed: bool
  }
)

(define-map education-programs
  { program-id: uint }
  {
    educator: principal,
    program-date: uint,
    topic: (string-ascii 100),
    participants-count: uint,
    segment-id: uint,
    duration-hours: uint,
    materials-provided: bool
  }
)

(define-map reward-claims
  { volunteer: principal, claim-period: uint }
  {
    points-claimed: uint,
    reward-amount: uint,
    claim-date: uint,
    status: (string-ascii 20)
  }
)

(define-map segment-stewardship
  { segment-id: uint }
  {
    lead-steward: principal,
    volunteer-count: uint,
    total-activities: uint,
    last-activity-date: uint,
    stewardship-score: uint
  }
)

(define-map authorized-verifiers
  { verifier: principal }
  { active: bool, verifications-count: uint }
)

;; Read-only functions
(define-read-only (get-volunteer-profile (volunteer principal))
  (map-get? volunteer-profiles { volunteer: volunteer })
)

(define-read-only (get-activity (activity-id uint))
  (map-get? stewardship-activities { activity-id: activity-id })
)

(define-read-only (get-planting-record (activity-id uint))
  (map-get? planting-records { activity-id: activity-id })
)

(define-read-only (get-removal-record (activity-id uint))
  (map-get? invasive-removal-records { activity-id: activity-id })
)

(define-read-only (get-education-program (program-id uint))
  (map-get? education-programs { program-id: program-id })
)

(define-read-only (get-reward-claim (volunteer principal) (claim-period uint))
  (map-get? reward-claims { volunteer: volunteer, claim-period: claim-period })
)

(define-read-only (get-segment-stewardship (segment-id uint))
  (map-get? segment-stewardship { segment-id: segment-id })
)

(define-read-only (get-total-volunteer-hours)
  (ok (var-get total-volunteer-hours))
)

(define-read-only (get-reward-pool-balance)
  (ok (var-get reward-pool))
)

(define-read-only (is-verifier (verifier principal))
  (match (map-get? authorized-verifiers { verifier: verifier })
    verifier-data (get active verifier-data)
    false
  )
)

;; Private functions
(define-private (calculate-activity-points
    (activity-type (string-ascii 30))
    (duration-hours uint)
    (natives-planted uint)
    (invasives-removed uint)
  )
  (let
    (
      (base-points (* duration-hours points-per-volunteer-hour))
      (planting-points (* natives-planted points-per-native-plant))
      (removal-points (* invasives-removed points-per-invasive-removed))
    )
    (+ base-points (+ planting-points removal-points))
  )
)

(define-private (update-volunteer-stats
    (volunteer principal)
    (points uint)
    (hours uint)
    (plants uint)
    (invasives uint)
  )
  (let
    (
      (profile (default-to 
        {
          total-points: u0,
          volunteer-hours: u0,
          plants-installed: u0,
          invasives-removed: u0,
          education-sessions: u0,
          registered-date: stacks-block-height,
          certification-level: "beginner",
          active: true
        }
        (map-get? volunteer-profiles { volunteer: volunteer })
      ))
    )
    (map-set volunteer-profiles
      { volunteer: volunteer }
      {
        total-points: (+ (get total-points profile) points),
        volunteer-hours: (+ (get volunteer-hours profile) hours),
        plants-installed: (+ (get plants-installed profile) plants),
        invasives-removed: (+ (get invasives-removed profile) invasives),
        education-sessions: (get education-sessions profile),
        registered-date: (get registered-date profile),
        certification-level: (get certification-level profile),
        active: true
      }
    )
  )
)

;; Public functions
(define-public (register-volunteer (volunteer principal))
  (begin
    (asserts! (is-none (map-get? volunteer-profiles { volunteer: volunteer })) err-invalid-data)
    
    (map-set volunteer-profiles
      { volunteer: volunteer }
      {
        total-points: u0,
        volunteer-hours: u0,
        plants-installed: u0,
        invasives-removed: u0,
        education-sessions: u0,
        registered-date: stacks-block-height,
        certification-level: "beginner",
        active: true
      }
    )
    
    (ok true)
  )
)

(define-public (record-planting-activity
    (segment-id uint)
    (duration-hours uint)
    (species-list (string-ascii 200))
    (plant-count uint)
    (area-covered-sqm uint)
  )
  (let
    (
      (activity-id (var-get activity-id-nonce))
      (points (calculate-activity-points "planting" duration-hours plant-count u0))
    )
    (asserts! (> plant-count u0) err-invalid-data)
    (asserts! (> duration-hours u0) err-invalid-data)
    
    (map-set stewardship-activities
      { activity-id: activity-id }
      {
        segment-id: segment-id,
        volunteer: tx-sender,
        activity-type: "planting",
        activity-date: stacks-block-height,
        duration-hours: duration-hours,
        native-species-planted: plant-count,
        invasive-species-removed: u0,
        area-covered-sqm: area-covered-sqm,
        verified: false,
        points-awarded: points
      }
    )
    
    (map-set planting-records
      { activity-id: activity-id }
      {
        species-list: species-list,
        plant-count: plant-count,
        survival-rate-check-date: u0,
        survival-rate-percent: u0,
        care-instructions-followed: true
      }
    )
    
    (update-volunteer-stats tx-sender points duration-hours plant-count u0)
    (var-set activity-id-nonce (+ activity-id u1))
    (var-set total-volunteer-hours (+ (var-get total-volunteer-hours) duration-hours))
    (var-set total-natives-planted (+ (var-get total-natives-planted) plant-count))
    
    (ok activity-id)
  )
)

(define-public (record-invasive-removal
    (segment-id uint)
    (duration-hours uint)
    (invasive-species (string-ascii 100))
    (removal-method (string-ascii 50))
    (biomass-removed-kg uint)
    (area-covered-sqm uint)
    (disposal-method (string-ascii 50))
  )
  (let
    (
      (activity-id (var-get activity-id-nonce))
      (points (calculate-activity-points "removal" duration-hours u0 biomass-removed-kg))
    )
    (asserts! (> biomass-removed-kg u0) err-invalid-data)
    (asserts! (> duration-hours u0) err-invalid-data)
    
    (map-set stewardship-activities
      { activity-id: activity-id }
      {
        segment-id: segment-id,
        volunteer: tx-sender,
        activity-type: "invasive-removal",
        activity-date: stacks-block-height,
        duration-hours: duration-hours,
        native-species-planted: u0,
        invasive-species-removed: biomass-removed-kg,
        area-covered-sqm: area-covered-sqm,
        verified: false,
        points-awarded: points
      }
    )
    
    (map-set invasive-removal-records
      { activity-id: activity-id }
      {
        invasive-species: invasive-species,
        removal-method: removal-method,
        biomass-removed-kg: biomass-removed-kg,
        disposal-method: disposal-method,
        follow-up-needed: true
      }
    )
    
    (update-volunteer-stats tx-sender points duration-hours u0 biomass-removed-kg)
    (var-set activity-id-nonce (+ activity-id u1))
    (var-set total-volunteer-hours (+ (var-get total-volunteer-hours) duration-hours))
    (var-set total-invasives-removed (+ (var-get total-invasives-removed) biomass-removed-kg))
    
    (ok activity-id)
  )
)

(define-public (record-education-program
    (segment-id uint)
    (topic (string-ascii 100))
    (participants-count uint)
    (duration-hours uint)
    (materials-provided bool)
  )
  (let
    (
      (program-id (var-get activity-id-nonce))
      (points (* duration-hours points-per-education-session))
      (profile (unwrap! (map-get? volunteer-profiles { volunteer: tx-sender }) err-not-found))
    )
    (asserts! (> participants-count u0) err-invalid-data)
    (asserts! (> duration-hours u0) err-invalid-data)
    
    (map-set education-programs
      { program-id: program-id }
      {
        educator: tx-sender,
        program-date: stacks-block-height,
        topic: topic,
        participants-count: participants-count,
        segment-id: segment-id,
        duration-hours: duration-hours,
        materials-provided: materials-provided
      }
    )
    
    (map-set volunteer-profiles
      { volunteer: tx-sender }
      (merge profile {
        total-points: (+ (get total-points profile) points),
        volunteer-hours: (+ (get volunteer-hours profile) duration-hours),
        education-sessions: (+ (get education-sessions profile) u1)
      })
    )
    
    (var-set activity-id-nonce (+ program-id u1))
    (var-set total-volunteer-hours (+ (var-get total-volunteer-hours) duration-hours))
    
    (ok program-id)
  )
)

(define-public (verify-activity (activity-id uint))
  (let
    (
      (activity (unwrap! (map-get? stewardship-activities { activity-id: activity-id }) err-not-found))
    )
    (asserts! (is-verifier tx-sender) err-unauthorized)
    
    (map-set stewardship-activities
      { activity-id: activity-id }
      (merge activity { verified: true })
    )
    
    ;; Update segment stewardship
    (let
      (
        (segment-id (get segment-id activity))
        (segment-data (default-to
          {
            lead-steward: (get volunteer activity),
            volunteer-count: u0,
            total-activities: u0,
            last-activity-date: stacks-block-height,
            stewardship-score: u0
          }
          (map-get? segment-stewardship { segment-id: segment-id })
        ))
      )
      (map-set segment-stewardship
        { segment-id: segment-id }
        {
          lead-steward: (get lead-steward segment-data),
          volunteer-count: (get volunteer-count segment-data),
          total-activities: (+ (get total-activities segment-data) u1),
          last-activity-date: stacks-block-height,
          stewardship-score: (+ (get stewardship-score segment-data) (get points-awarded activity))
        }
      )
    )
    
    (ok true)
  )
)

(define-public (claim-rewards (claim-period uint))
  (let
    (
      (profile (unwrap! (map-get? volunteer-profiles { volunteer: tx-sender }) err-not-found))
      (points (get total-points profile))
      (reward-amount (/ (* points (var-get reward-pool)) u1000))
    )
    (asserts! (is-none (map-get? reward-claims 
      { volunteer: tx-sender, claim-period: claim-period })) err-already-claimed)
    (asserts! (> points u0) err-invalid-data)
    
    (map-set reward-claims
      { volunteer: tx-sender, claim-period: claim-period }
      {
        points-claimed: points,
        reward-amount: reward-amount,
        claim-date: stacks-block-height,
        status: "pending"
      }
    )
    
    (ok reward-amount)
  )
)

(define-public (update-certification
    (volunteer principal)
    (new-level (string-ascii 20))
  )
  (let
    (
      (profile (unwrap! (map-get? volunteer-profiles { volunteer: volunteer }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set volunteer-profiles
      { volunteer: volunteer }
      (merge profile { certification-level: new-level })
    )
    
    (ok true)
  )
)

(define-public (authorize-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-verifiers
      { verifier: verifier }
      { active: true, verifications-count: u0 }
    )
    
    (ok true)
  )
)

(define-public (deauthorize-verifier (verifier principal))
  (let
    (
      (verifier-data (unwrap! (map-get? authorized-verifiers { verifier: verifier }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-verifiers
      { verifier: verifier }
      (merge verifier-data { active: false })
    )
    
    (ok true)
  )
)

(define-public (update-survival-rate
    (activity-id uint)
    (survival-rate-percent uint)
  )
  (let
    (
      (record (unwrap! (map-get? planting-records { activity-id: activity-id }) err-not-found))
    )
    (asserts! (is-verifier tx-sender) err-unauthorized)
    (asserts! (<= survival-rate-percent u100) err-invalid-data)
    
    (map-set planting-records
      { activity-id: activity-id }
      (merge record { 
        survival-rate-check-date: stacks-block-height,
        survival-rate-percent: survival-rate-percent 
      })
    )
    
    (ok true)
  )
)

;; title: habitat-stewardship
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

