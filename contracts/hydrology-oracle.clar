;; Hydrology Oracle Contract
;; Flow sensors and water quality testing for treatment effectiveness

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-data (err u203))
(define-constant err-sensor-offline (err u204))

;; Data Variables
(define-data-var measurement-id-nonce uint u0)
(define-data-var total-measurements uint u0)
(define-data-var total-volume-treated uint u0)
(define-data-var oracle-authorized bool true)

;; Data Maps
(define-map sensors
  { sensor-id: uint }
  {
    segment-id: uint,
    sensor-type: (string-ascii 30),
    location-description: (string-ascii 100),
    installed-date: uint,
    last-calibrated: uint,
    status: (string-ascii 20),
    authorized-operator: principal
  }
)

(define-map flow-measurements
  { measurement-id: uint }
  {
    sensor-id: uint,
    timestamp: uint,
    flow-rate-lpm: uint,
    total-volume-liters: uint,
    rainfall-event-id: uint,
    temperature-celsius: int,
    verified: bool
  }
)

(define-map water-quality-tests
  { test-id: uint }
  {
    sensor-id: uint,
    segment-id: uint,
    sample-date: uint,
    nitrogen-ppm: uint,
    phosphorus-ppm: uint,
    sediment-mgl: uint,
    ph-level: uint,
    turbidity-ntu: uint,
    dissolved-oxygen-mgl: uint,
    inlet-outlet: (string-ascii 10),
    lab-verified: bool
  }
)

(define-map treatment-effectiveness
  { segment-id: uint, period-start: uint }
  {
    period-end: uint,
    total-inflow-liters: uint,
    nitrogen-removed-kg: uint,
    phosphorus-removed-kg: uint,
    sediment-captured-kg: uint,
    removal-efficiency-percent: uint,
    performance-score: uint
  }
)

(define-map rainfall-events
  { event-id: uint }
  {
    start-time: uint,
    end-time: uint,
    rainfall-mm: uint,
    intensity-mm-hr: uint,
    affected-segments: (list 50 uint)
  }
)

(define-map authorized-operators
  { operator: principal }
  { segments: (list 100 uint), active: bool }
)

;; Read-only functions
(define-read-only (get-sensor (sensor-id uint))
  (map-get? sensors { sensor-id: sensor-id })
)

(define-read-only (get-flow-measurement (measurement-id uint))
  (map-get? flow-measurements { measurement-id: measurement-id })
)

(define-read-only (get-water-quality-test (test-id uint))
  (map-get? water-quality-tests { test-id: test-id })
)

(define-read-only (get-treatment-effectiveness (segment-id uint) (period-start uint))
  (map-get? treatment-effectiveness { segment-id: segment-id, period-start: period-start })
)

(define-read-only (get-rainfall-event (event-id uint))
  (map-get? rainfall-events { event-id: event-id })
)

(define-read-only (get-operator-authorization (operator principal))
  (map-get? authorized-operators { operator: operator })
)

(define-read-only (get-total-measurements)
  (ok (var-get total-measurements))
)

(define-read-only (get-total-volume-treated)
  (ok (var-get total-volume-treated))
)

;; Private functions
(define-private (is-authorized-operator (operator principal))
  (match (map-get? authorized-operators { operator: operator })
    auth-data (get active auth-data)
    false
  )
)

(define-private (can-operate-sensor (sensor-id uint) (operator principal))
  (match (map-get? sensors { sensor-id: sensor-id })
    sensor (or 
      (is-eq (get authorized-operator sensor) operator)
      (is-eq operator contract-owner)
    )
    false
  )
)

(define-private (calculate-removal-kg (inlet-ppm uint) (outlet-ppm uint) (volume-liters uint))
  (let
    (
      (concentration-diff (if (> inlet-ppm outlet-ppm) (- inlet-ppm outlet-ppm) u0))
      (grams-removed (/ (* concentration-diff volume-liters) u1000))
    )
    (/ grams-removed u1000)
  )
)

;; Public functions
(define-public (register-sensor
    (segment-id uint)
    (sensor-type (string-ascii 30))
    (location-description (string-ascii 100))
    (authorized-operator principal)
  )
  (let
    (
      (sensor-id (var-get measurement-id-nonce))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-operator tx-sender)) err-unauthorized)
    
    (map-set sensors
      { sensor-id: sensor-id }
      {
        segment-id: segment-id,
        sensor-type: sensor-type,
        location-description: location-description,
        installed-date: stacks-block-height,
        last-calibrated: stacks-block-height,
        status: "active",
        authorized-operator: authorized-operator
      }
    )
    
    (var-set measurement-id-nonce (+ sensor-id u1))
    (ok sensor-id)
  )
)

(define-public (record-flow-measurement
    (sensor-id uint)
    (flow-rate-lpm uint)
    (total-volume-liters uint)
    (rainfall-event-id uint)
    (temperature-celsius int)
  )
  (let
    (
      (measurement-id (var-get total-measurements))
      (sensor (unwrap! (map-get? sensors { sensor-id: sensor-id }) err-not-found))
    )
    (asserts! (can-operate-sensor sensor-id tx-sender) err-unauthorized)
    (asserts! (is-eq (get status sensor) "active") err-sensor-offline)
    
    (map-set flow-measurements
      { measurement-id: measurement-id }
      {
        sensor-id: sensor-id,
        timestamp: stacks-block-height,
        flow-rate-lpm: flow-rate-lpm,
        total-volume-liters: total-volume-liters,
        rainfall-event-id: rainfall-event-id,
        temperature-celsius: temperature-celsius,
        verified: false
      }
    )
    
    (var-set total-measurements (+ measurement-id u1))
    (var-set total-volume-treated (+ (var-get total-volume-treated) total-volume-liters))
    
    (ok measurement-id)
  )
)

(define-public (record-water-quality
    (sensor-id uint)
    (segment-id uint)
    (nitrogen-ppm uint)
    (phosphorus-ppm uint)
    (sediment-mgl uint)
    (ph-level uint)
    (turbidity-ntu uint)
    (dissolved-oxygen-mgl uint)
    (inlet-outlet (string-ascii 10))
  )
  (let
    (
      (test-id (var-get total-measurements))
    )
    (asserts! (can-operate-sensor sensor-id tx-sender) err-unauthorized)
    (asserts! (<= ph-level u140) err-invalid-data)
    (asserts! (or (is-eq inlet-outlet "inlet") (is-eq inlet-outlet "outlet")) err-invalid-data)
    
    (map-set water-quality-tests
      { test-id: test-id }
      {
        sensor-id: sensor-id,
        segment-id: segment-id,
        sample-date: stacks-block-height,
        nitrogen-ppm: nitrogen-ppm,
        phosphorus-ppm: phosphorus-ppm,
        sediment-mgl: sediment-mgl,
        ph-level: ph-level,
        turbidity-ntu: turbidity-ntu,
        dissolved-oxygen-mgl: dissolved-oxygen-mgl,
        inlet-outlet: inlet-outlet,
        lab-verified: false
      }
    )
    
    (var-set total-measurements (+ test-id u1))
    (ok test-id)
  )
)

(define-public (calculate-treatment-performance
    (segment-id uint)
    (period-start uint)
    (period-end uint)
    (total-inflow-liters uint)
    (inlet-nitrogen-ppm uint)
    (outlet-nitrogen-ppm uint)
    (inlet-phosphorus-ppm uint)
    (outlet-phosphorus-ppm uint)
    (inlet-sediment-mgl uint)
    (outlet-sediment-mgl uint)
  )
  (let
    (
      (n-removed (calculate-removal-kg inlet-nitrogen-ppm outlet-nitrogen-ppm total-inflow-liters))
      (p-removed (calculate-removal-kg inlet-phosphorus-ppm outlet-phosphorus-ppm total-inflow-liters))
      (sed-removed (calculate-removal-kg inlet-sediment-mgl outlet-sediment-mgl total-inflow-liters))
      (n-efficiency (if (> inlet-nitrogen-ppm u0) 
        (/ (* (- inlet-nitrogen-ppm outlet-nitrogen-ppm) u100) inlet-nitrogen-ppm) u0))
      (performance-score (/ (+ n-efficiency 
        (if (> inlet-phosphorus-ppm u0) 
          (/ (* (- inlet-phosphorus-ppm outlet-phosphorus-ppm) u100) inlet-phosphorus-ppm) u0)
      ) u2))
    )
    (asserts! (is-authorized-operator tx-sender) err-unauthorized)
    (asserts! (< period-start period-end) err-invalid-data)
    
    (map-set treatment-effectiveness
      { segment-id: segment-id, period-start: period-start }
      {
        period-end: period-end,
        total-inflow-liters: total-inflow-liters,
        nitrogen-removed-kg: n-removed,
        phosphorus-removed-kg: p-removed,
        sediment-captured-kg: sed-removed,
        removal-efficiency-percent: n-efficiency,
        performance-score: performance-score
      }
    )
    
    (ok performance-score)
  )
)

(define-public (record-rainfall-event
    (event-id uint)
    (start-time uint)
    (end-time uint)
    (rainfall-mm uint)
    (intensity-mm-hr uint)
    (affected-segments (list 50 uint))
  )
  (begin
    (asserts! (is-authorized-operator tx-sender) err-unauthorized)
    (asserts! (< start-time end-time) err-invalid-data)
    
    (map-set rainfall-events
      { event-id: event-id }
      {
        start-time: start-time,
        end-time: end-time,
        rainfall-mm: rainfall-mm,
        intensity-mm-hr: intensity-mm-hr,
        affected-segments: affected-segments
      }
    )
    
    (ok true)
  )
)

(define-public (verify-measurement (measurement-id uint))
  (let
    (
      (measurement (unwrap! (map-get? flow-measurements { measurement-id: measurement-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set flow-measurements
      { measurement-id: measurement-id }
      (merge measurement { verified: true })
    )
    
    (ok true)
  )
)

(define-public (verify-quality-test (test-id uint))
  (let
    (
      (test (unwrap! (map-get? water-quality-tests { test-id: test-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set water-quality-tests
      { test-id: test-id }
      (merge test { lab-verified: true })
    )
    
    (ok true)
  )
)

(define-public (calibrate-sensor (sensor-id uint))
  (let
    (
      (sensor (unwrap! (map-get? sensors { sensor-id: sensor-id }) err-not-found))
    )
    (asserts! (can-operate-sensor sensor-id tx-sender) err-unauthorized)
    
    (map-set sensors
      { sensor-id: sensor-id }
      (merge sensor { last-calibrated: stacks-block-height })
    )
    
    (ok true)
  )
)

(define-public (update-sensor-status 
    (sensor-id uint)
    (new-status (string-ascii 20))
  )
  (let
    (
      (sensor (unwrap! (map-get? sensors { sensor-id: sensor-id }) err-not-found))
    )
    (asserts! (can-operate-sensor sensor-id tx-sender) err-unauthorized)
    
    (map-set sensors
      { sensor-id: sensor-id }
      (merge sensor { status: new-status })
    )
    
    (ok true)
  )
)

(define-public (authorize-operator
    (operator principal)
    (segments (list 100 uint))
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-operators
      { operator: operator }
      { segments: segments, active: true }
    )
    
    (ok true)
  )
)

(define-public (deauthorize-operator (operator principal))
  (let
    (
      (auth-data (unwrap! (map-get? authorized-operators { operator: operator }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-operators
      { operator: operator }
      (merge auth-data { active: false })
    )
    
    (ok true)
  )
)

;; title: hydrology-oracle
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

