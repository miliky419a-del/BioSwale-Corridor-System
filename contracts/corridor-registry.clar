;; Corridor Registry Contract
;; Maps bioswale segments, vegetation types, and connectivity zones

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-data (err u103))
(define-constant err-unauthorized (err u104))

;; Data Variables
(define-data-var segment-id-nonce uint u0)
(define-data-var total-segments uint u0)
(define-data-var total-area uint u0)

;; Data Maps
(define-map segments
  { segment-id: uint }
  {
    name: (string-ascii 100),
    latitude: int,
    longitude: int,
    area-sqm: uint,
    vegetation-type: (string-ascii 50),
    native-species-count: uint,
    connectivity-zone: (string-ascii 50),
    owner: principal,
    steward: principal,
    registered-at: uint,
    last-updated: uint,
    active: bool
  }
)

(define-map segment-connections
  { from-segment: uint, to-segment: uint }
  { connection-type: (string-ascii 30), verified: bool }
)

(define-map vegetation-inventory
  { segment-id: uint, species-name: (string-ascii 50) }
  { plant-count: uint, health-score: uint, planted-date: uint }
)

(define-map owner-segments
  { owner: principal }
  { segment-ids: (list 100 uint) }
)

(define-map zone-segments
  { zone-name: (string-ascii 50) }
  { segment-count: uint, total-zone-area: uint }
)

;; Read-only functions
(define-read-only (get-segment (segment-id uint))
  (map-get? segments { segment-id: segment-id })
)

(define-read-only (get-connection (from-segment uint) (to-segment uint))
  (map-get? segment-connections { from-segment: from-segment, to-segment: to-segment })
)

(define-read-only (get-vegetation (segment-id uint) (species-name (string-ascii 50)))
  (map-get? vegetation-inventory { segment-id: segment-id, species-name: species-name })
)

(define-read-only (get-owner-segments (owner principal))
  (default-to { segment-ids: (list ) } (map-get? owner-segments { owner: owner }))
)

(define-read-only (get-zone-info (zone-name (string-ascii 50)))
  (map-get? zone-segments { zone-name: zone-name })
)

(define-read-only (get-total-segments)
  (ok (var-get total-segments))
)

(define-read-only (get-total-area)
  (ok (var-get total-area))
)

(define-read-only (get-next-segment-id)
  (ok (var-get segment-id-nonce))
)

;; Private functions
(define-private (is-segment-owner (segment-id uint) (caller principal))
  (match (map-get? segments { segment-id: segment-id })
    segment (is-eq (get owner segment) caller)
    false
  )
)

(define-private (is-segment-steward (segment-id uint) (caller principal))
  (match (map-get? segments { segment-id: segment-id })
    segment (or (is-eq (get owner segment) caller) (is-eq (get steward segment) caller))
    false
  )
)

;; Public functions
(define-public (register-segment 
    (name (string-ascii 100))
    (latitude int)
    (longitude int)
    (area-sqm uint)
    (vegetation-type (string-ascii 50))
    (connectivity-zone (string-ascii 50))
    (steward principal)
  )
  (let
    (
      (new-id (var-get segment-id-nonce))
      (current-block stacks-block-height)
    )
    (asserts! (> area-sqm u0) err-invalid-data)
    (asserts! (> (len name) u0) err-invalid-data)
    
    (map-set segments
      { segment-id: new-id }
      {
        name: name,
        latitude: latitude,
        longitude: longitude,
        area-sqm: area-sqm,
        vegetation-type: vegetation-type,
        native-species-count: u0,
        connectivity-zone: connectivity-zone,
        owner: tx-sender,
        steward: steward,
        registered-at: current-block,
        last-updated: current-block,
        active: true
      }
    )
    
    ;; Update zone statistics
    (match (map-get? zone-segments { zone-name: connectivity-zone })
      zone-info (map-set zone-segments
        { zone-name: connectivity-zone }
        {
          segment-count: (+ (get segment-count zone-info) u1),
          total-zone-area: (+ (get total-zone-area zone-info) area-sqm)
        }
      )
      (map-set zone-segments
        { zone-name: connectivity-zone }
        { segment-count: u1, total-zone-area: area-sqm }
      )
    )
    
    ;; Update owner segments list
    (match (map-get? owner-segments { owner: tx-sender })
      owner-data (map-set owner-segments
        { owner: tx-sender }
        { segment-ids: (unwrap-panic (as-max-len? (append (get segment-ids owner-data) new-id) u100)) }
      )
      (map-set owner-segments
        { owner: tx-sender }
        { segment-ids: (list new-id) }
      )
    )
    
    (var-set segment-id-nonce (+ new-id u1))
    (var-set total-segments (+ (var-get total-segments) u1))
    (var-set total-area (+ (var-get total-area) area-sqm))
    
    (ok new-id)
  )
)

(define-public (update-segment-info
    (segment-id uint)
    (vegetation-type (string-ascii 50))
    (native-species-count uint)
  )
  (let
    (
      (segment (unwrap! (map-get? segments { segment-id: segment-id }) err-not-found))
    )
    (asserts! (is-segment-steward segment-id tx-sender) err-unauthorized)
    
    (map-set segments
      { segment-id: segment-id }
      (merge segment {
        vegetation-type: vegetation-type,
        native-species-count: native-species-count,
        last-updated: stacks-block-height
      })
    )
    
    (ok true)
  )
)

(define-public (add-segment-connection
    (from-segment uint)
    (to-segment uint)
    (connection-type (string-ascii 30))
  )
  (begin
    (asserts! (is-some (map-get? segments { segment-id: from-segment })) err-not-found)
    (asserts! (is-some (map-get? segments { segment-id: to-segment })) err-not-found)
    (asserts! (is-segment-owner from-segment tx-sender) err-unauthorized)
    (asserts! (not (is-eq from-segment to-segment)) err-invalid-data)
    
    (map-set segment-connections
      { from-segment: from-segment, to-segment: to-segment }
      { connection-type: connection-type, verified: false }
    )
    
    (ok true)
  )
)

(define-public (verify-connection
    (from-segment uint)
    (to-segment uint)
  )
  (let
    (
      (connection (unwrap! (map-get? segment-connections 
        { from-segment: from-segment, to-segment: to-segment }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set segment-connections
      { from-segment: from-segment, to-segment: to-segment }
      (merge connection { verified: true })
    )
    
    (ok true)
  )
)

(define-public (add-vegetation-species
    (segment-id uint)
    (species-name (string-ascii 50))
    (plant-count uint)
    (health-score uint)
  )
  (begin
    (asserts! (is-some (map-get? segments { segment-id: segment-id })) err-not-found)
    (asserts! (is-segment-steward segment-id tx-sender) err-unauthorized)
    (asserts! (<= health-score u100) err-invalid-data)
    
    (map-set vegetation-inventory
      { segment-id: segment-id, species-name: species-name }
      { plant-count: plant-count, health-score: health-score, planted-date: stacks-block-height }
    )
    
    (ok true)
  )
)

(define-public (update-vegetation-health
    (segment-id uint)
    (species-name (string-ascii 50))
    (new-health-score uint)
  )
  (let
    (
      (vegetation (unwrap! (map-get? vegetation-inventory 
        { segment-id: segment-id, species-name: species-name }) err-not-found))
    )
    (asserts! (is-segment-steward segment-id tx-sender) err-unauthorized)
    (asserts! (<= new-health-score u100) err-invalid-data)
    
    (map-set vegetation-inventory
      { segment-id: segment-id, species-name: species-name }
      (merge vegetation { health-score: new-health-score })
    )
    
    (ok true)
  )
)

(define-public (transfer-segment-ownership
    (segment-id uint)
    (new-owner principal)
  )
  (let
    (
      (segment (unwrap! (map-get? segments { segment-id: segment-id }) err-not-found))
    )
    (asserts! (is-segment-owner segment-id tx-sender) err-unauthorized)
    
    (map-set segments
      { segment-id: segment-id }
      (merge segment { owner: new-owner, last-updated: stacks-block-height })
    )
    
    (ok true)
  )
)

(define-public (update-steward
    (segment-id uint)
    (new-steward principal)
  )
  (let
    (
      (segment (unwrap! (map-get? segments { segment-id: segment-id }) err-not-found))
    )
    (asserts! (is-segment-owner segment-id tx-sender) err-unauthorized)
    
    (map-set segments
      { segment-id: segment-id }
      (merge segment { steward: new-steward, last-updated: stacks-block-height })
    )
    
    (ok true)
  )
)

(define-public (deactivate-segment (segment-id uint))
  (let
    (
      (segment (unwrap! (map-get? segments { segment-id: segment-id }) err-not-found))
    )
    (asserts! (is-segment-owner segment-id tx-sender) err-unauthorized)
    (asserts! (get active segment) err-invalid-data)
    
    (map-set segments
      { segment-id: segment-id }
      (merge segment { active: false, last-updated: stacks-block-height })
    )
    
    (ok true)
  )
)

;; title: corridor-registry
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

