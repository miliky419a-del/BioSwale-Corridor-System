;; Biodiversity Metrics Contract
;; Track pollinator activity and wildlife movement through corridors

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-unauthorized (err u302))
(define-constant err-invalid-data (err u303))

;; Data Variables
(define-data-var observation-id-nonce uint u0)
(define-data-var total-observations uint u0)
(define-data-var total-species-recorded uint u0)

;; Data Maps
(define-map pollinator-observations
  { observation-id: uint }
  {
    segment-id: uint,
    observer: principal,
    observation-date: uint,
    species-type: (string-ascii 50),
    individual-count: uint,
    activity-type: (string-ascii 30),
    weather-condition: (string-ascii 20),
    temperature-celsius: int,
    verified: bool
  }
)

(define-map wildlife-movements
  { movement-id: uint }
  {
    from-segment: uint,
    to-segment: uint,
    species-name: (string-ascii 50),
    animal-type: (string-ascii 30),
    movement-date: uint,
    observed-by: principal,
    movement-type: (string-ascii 30),
    verified: bool
  }
)

(define-map species-diversity
  { segment-id: uint, period-start: uint }
  {
    period-end: uint,
    total-species-observed: uint,
    pollinator-species: uint,
    bird-species: uint,
    mammal-species: uint,
    diversity-index: uint,
    habitat-quality-score: uint
  }
)

(define-map segment-species-list
  { segment-id: uint, species-name: (string-ascii 50) }
  {
    first-observed: uint,
    last-observed: uint,
    total-sightings: uint,
    peak-abundance: uint,
    conservation-status: (string-ascii 20)
  }
)

(define-map authorized-observers
  { observer: principal }
  { 
    certification-level: (string-ascii 20),
    segments-authorized: (list 100 uint),
    total-observations: uint,
    active: bool 
  }
)

(define-map habitat-assessments
  { segment-id: uint, assessment-date: uint }
  {
    assessor: principal,
    vegetation-cover-percent: uint,
    native-plant-percent: uint,
    invasive-presence: bool,
    water-availability: (string-ascii 20),
    connectivity-score: uint,
    overall-quality: uint
  }
)

;; Read-only functions
(define-read-only (get-pollinator-observation (observation-id uint))
  (map-get? pollinator-observations { observation-id: observation-id })
)

(define-read-only (get-wildlife-movement (movement-id uint))
  (map-get? wildlife-movements { movement-id: movement-id })
)

(define-read-only (get-species-diversity (segment-id uint) (period-start uint))
  (map-get? species-diversity { segment-id: segment-id, period-start: period-start })
)

(define-read-only (get-segment-species (segment-id uint) (species-name (string-ascii 50)))
  (map-get? segment-species-list { segment-id: segment-id, species-name: species-name })
)

(define-read-only (get-observer-info (observer principal))
  (map-get? authorized-observers { observer: observer })
)

(define-read-only (get-habitat-assessment (segment-id uint) (assessment-date uint))
  (map-get? habitat-assessments { segment-id: segment-id, assessment-date: assessment-date })
)

(define-read-only (get-total-observations)
  (ok (var-get total-observations))
)

(define-read-only (get-total-species)
  (ok (var-get total-species-recorded))
)

;; Private functions
(define-private (is-authorized-observer (observer principal))
  (match (map-get? authorized-observers { observer: observer })
    observer-data (get active observer-data)
    false
  )
)

(define-private (calculate-diversity-index 
    (total-species uint) 
    (pollinator-count uint) 
    (bird-count uint) 
    (mammal-count uint)
  )
  (let
    (
      (weighted-score (+ 
        (* pollinator-count u3)
        (* bird-count u2)
        (* mammal-count u2)
      ))
    )
    (if (> total-species u0)
      (/ (* weighted-score u100) total-species)
      u0
    )
  )
)

;; Public functions
(define-public (record-pollinator-observation
    (segment-id uint)
    (species-type (string-ascii 50))
    (individual-count uint)
    (activity-type (string-ascii 30))
    (weather-condition (string-ascii 20))
    (temperature-celsius int)
  )
  (let
    (
      (observation-id (var-get observation-id-nonce))
    )
    (asserts! (is-authorized-observer tx-sender) err-unauthorized)
    (asserts! (> individual-count u0) err-invalid-data)
    
    (map-set pollinator-observations
      { observation-id: observation-id }
      {
        segment-id: segment-id,
        observer: tx-sender,
        observation-date: stacks-block-height,
        species-type: species-type,
        individual-count: individual-count,
        activity-type: activity-type,
        weather-condition: weather-condition,
        temperature-celsius: temperature-celsius,
        verified: false
      }
    )
    
    ;; Update species tracking
    (match (map-get? segment-species-list { segment-id: segment-id, species-name: species-type })
      species-data (map-set segment-species-list
        { segment-id: segment-id, species-name: species-type }
        {
          first-observed: (get first-observed species-data),
          last-observed: stacks-block-height,
          total-sightings: (+ (get total-sightings species-data) u1),
          peak-abundance: (if (> individual-count (get peak-abundance species-data))
            individual-count
            (get peak-abundance species-data)
          ),
          conservation-status: (get conservation-status species-data)
        }
      )
      (map-set segment-species-list
        { segment-id: segment-id, species-name: species-type }
        {
          first-observed: stacks-block-height,
          last-observed: stacks-block-height,
          total-sightings: u1,
          peak-abundance: individual-count,
          conservation-status: "unknown"
        }
      )
    )
    
    (var-set observation-id-nonce (+ observation-id u1))
    (var-set total-observations (+ (var-get total-observations) u1))
    
    (ok observation-id)
  )
)

(define-public (record-wildlife-movement
    (from-segment uint)
    (to-segment uint)
    (species-name (string-ascii 50))
    (animal-type (string-ascii 30))
    (movement-type (string-ascii 30))
  )
  (let
    (
      (movement-id (var-get observation-id-nonce))
    )
    (asserts! (is-authorized-observer tx-sender) err-unauthorized)
    (asserts! (not (is-eq from-segment to-segment)) err-invalid-data)
    
    (map-set wildlife-movements
      { movement-id: movement-id }
      {
        from-segment: from-segment,
        to-segment: to-segment,
        species-name: species-name,
        animal-type: animal-type,
        movement-date: stacks-block-height,
        observed-by: tx-sender,
        movement-type: movement-type,
        verified: false
      }
    )
    
    (var-set observation-id-nonce (+ movement-id u1))
    (var-set total-observations (+ (var-get total-observations) u1))
    
    (ok movement-id)
  )
)

(define-public (calculate-species-diversity
    (segment-id uint)
    (period-start uint)
    (period-end uint)
    (total-species-observed uint)
    (pollinator-species uint)
    (bird-species uint)
    (mammal-species uint)
  )
  (let
    (
      (diversity-score (calculate-diversity-index 
        total-species-observed pollinator-species bird-species mammal-species))
      (habitat-score (/ (+ (* pollinator-species u40) (* bird-species u30) (* mammal-species u30)) 
        (if (> total-species-observed u0) total-species-observed u1)))
    )
    (asserts! (is-authorized-observer tx-sender) err-unauthorized)
    (asserts! (< period-start period-end) err-invalid-data)
    
    (map-set species-diversity
      { segment-id: segment-id, period-start: period-start }
      {
        period-end: period-end,
        total-species-observed: total-species-observed,
        pollinator-species: pollinator-species,
        bird-species: bird-species,
        mammal-species: mammal-species,
        diversity-index: diversity-score,
        habitat-quality-score: habitat-score
      }
    )
    
    (ok diversity-score)
  )
)

(define-public (conduct-habitat-assessment
    (segment-id uint)
    (vegetation-cover-percent uint)
    (native-plant-percent uint)
    (invasive-presence bool)
    (water-availability (string-ascii 20))
    (connectivity-score uint)
  )
  (let
    (
      (assessment-date stacks-block-height)
      (overall-quality (/ (+ vegetation-cover-percent native-plant-percent connectivity-score) u3))
    )
    (asserts! (is-authorized-observer tx-sender) err-unauthorized)
    (asserts! (<= vegetation-cover-percent u100) err-invalid-data)
    (asserts! (<= native-plant-percent u100) err-invalid-data)
    (asserts! (<= connectivity-score u100) err-invalid-data)
    
    (map-set habitat-assessments
      { segment-id: segment-id, assessment-date: assessment-date }
      {
        assessor: tx-sender,
        vegetation-cover-percent: vegetation-cover-percent,
        native-plant-percent: native-plant-percent,
        invasive-presence: invasive-presence,
        water-availability: water-availability,
        connectivity-score: connectivity-score,
        overall-quality: overall-quality
      }
    )
    
    (ok overall-quality)
  )
)

(define-public (update-species-conservation-status
    (segment-id uint)
    (species-name (string-ascii 50))
    (conservation-status (string-ascii 20))
  )
  (let
    (
      (species-data (unwrap! (map-get? segment-species-list 
        { segment-id: segment-id, species-name: species-name }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set segment-species-list
      { segment-id: segment-id, species-name: species-name }
      (merge species-data { conservation-status: conservation-status })
    )
    
    (ok true)
  )
)

(define-public (verify-observation (observation-id uint))
  (let
    (
      (observation (unwrap! (map-get? pollinator-observations 
        { observation-id: observation-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set pollinator-observations
      { observation-id: observation-id }
      (merge observation { verified: true })
    )
    
    (ok true)
  )
)

(define-public (verify-movement (movement-id uint))
  (let
    (
      (movement (unwrap! (map-get? wildlife-movements { movement-id: movement-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set wildlife-movements
      { movement-id: movement-id }
      (merge movement { verified: true })
    )
    
    (ok true)
  )
)

(define-public (authorize-observer
    (observer principal)
    (certification-level (string-ascii 20))
    (segments-authorized (list 100 uint))
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-observers
      { observer: observer }
      {
        certification-level: certification-level,
        segments-authorized: segments-authorized,
        total-observations: u0,
        active: true
      }
    )
    
    (ok true)
  )
)

(define-public (deauthorize-observer (observer principal))
  (let
    (
      (observer-data (unwrap! (map-get? authorized-observers { observer: observer }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-observers
      { observer: observer }
      (merge observer-data { active: false })
    )
    
    (ok true)
  )
)

(define-public (increment-observer-count (observer principal))
  (let
    (
      (observer-data (unwrap! (map-get? authorized-observers { observer: observer }) err-not-found))
    )
    (asserts! (is-authorized-observer observer) err-unauthorized)
    
    (map-set authorized-observers
      { observer: observer }
      (merge observer-data { 
        total-observations: (+ (get total-observations observer-data) u1) 
      })
    )
    
    (ok true)
  )
)

;; title: biodiversity-metrics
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

