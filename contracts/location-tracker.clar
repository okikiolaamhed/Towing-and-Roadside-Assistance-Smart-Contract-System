;; Location Tracker Contract
;; Manages real-time location updates and geofencing

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-INVALID-INPUT (err u301))
(define-constant ERR-LOCATION-NOT-FOUND (err u302))

;; Data Variables
(define-data-var tracking-enabled bool true)

;; Data Maps
(define-map current-locations
  { entity-id: uint, entity-type: (string-ascii 10) } ;; "provider" or "customer"
  {
    lat: int,
    lng: int,
    accuracy: uint,
    timestamp: uint,
    speed: (optional uint),
    heading: (optional uint)
  }
)

(define-map location-history
  { entity-id: uint, entity-type: (string-ascii 10), timestamp: uint }
  {
    lat: int,
    lng: int,
    accuracy: uint,
    speed: (optional uint),
    heading: (optional uint)
  }
)

(define-map geofences
  { fence-id: uint }
  {
    center-lat: int,
    center-lng: int,
    radius: uint,
    name: (string-ascii 50),
    created-by: principal,
    is-active: bool
  }
)

(define-map geofence-alerts
  { entity-id: uint, fence-id: uint }
  {
    alert-type: (string-ascii 10), ;; "enter" or "exit"
    timestamp: uint,
    location: { lat: int, lng: int }
  }
)

(define-data-var next-fence-id uint u1)

;; Public Functions

;; Update location for provider or customer
(define-public (update-location
  (entity-id uint)
  (entity-type (string-ascii 10))
  (lat int)
  (lng int)
  (accuracy uint)
  (speed (optional uint))
  (heading (optional uint)))
  (begin
    (asserts! (var-get tracking-enabled) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq entity-type "provider") (is-eq entity-type "customer")) ERR-INVALID-INPUT)
    (asserts! (> accuracy u0) ERR-INVALID-INPUT)

    ;; Update current location
    (map-set current-locations
      { entity-id: entity-id, entity-type: entity-type }
      {
        lat: lat,
        lng: lng,
        accuracy: accuracy,
        timestamp: block-height,
        speed: speed,
        heading: heading
      }
    )

    ;; Store in history
    (map-set location-history
      { entity-id: entity-id, entity-type: entity-type, timestamp: block-height }
      {
        lat: lat,
        lng: lng,
        accuracy: accuracy,
        speed: speed,
        heading: heading
      }
    )

    (ok true)
  )
)

;; Create a geofence
(define-public (create-geofence
  (center-lat int)
  (center-lng int)
  (radius uint)
  (name (string-ascii 50)))
  (let
    (
      (fence-id (var-get next-fence-id))
    )
    (asserts! (> radius u0) ERR-INVALID-INPUT)
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)

    (map-set geofences
      { fence-id: fence-id }
      {
        center-lat: center-lat,
        center-lng: center-lng,
        radius: radius,
        name: name,
        created-by: tx-sender,
        is-active: true
      }
    )

    (var-set next-fence-id (+ fence-id u1))
    (ok fence-id)
  )
)

;; Toggle geofence status
(define-public (toggle-geofence (fence-id uint))
  (let
    (
      (fence-data (unwrap! (map-get? geofences { fence-id: fence-id }) ERR-LOCATION-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get created-by fence-data)) ERR-NOT-AUTHORIZED)

    (map-set geofences
      { fence-id: fence-id }
      (merge fence-data { is-active: (not (get is-active fence-data)) })
    )

    (ok true)
  )
)

;; Record geofence alert
(define-public (record-geofence-alert
  (entity-id uint)
  (fence-id uint)
  (alert-type (string-ascii 10))
  (lat int)
  (lng int))
  (begin
    (asserts! (or (is-eq alert-type "enter") (is-eq alert-type "exit")) ERR-INVALID-INPUT)

    (map-set geofence-alerts
      { entity-id: entity-id, fence-id: fence-id }
      {
        alert-type: alert-type,
        timestamp: block-height,
        location: { lat: lat, lng: lng }
      }
    )

    (ok true)
  )
)

;; Admin function to toggle tracking
(define-public (toggle-tracking)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set tracking-enabled (not (var-get tracking-enabled)))
    (ok (var-get tracking-enabled))
  )
)

;; Read-only functions

(define-read-only (get-current-location (entity-id uint) (entity-type (string-ascii 10)))
  (map-get? current-locations { entity-id: entity-id, entity-type: entity-type })
)

(define-read-only (get-location-history (entity-id uint) (entity-type (string-ascii 10)) (timestamp uint))
  (map-get? location-history { entity-id: entity-id, entity-type: entity-type, timestamp: timestamp })
)

(define-read-only (get-geofence (fence-id uint))
  (map-get? geofences { fence-id: fence-id })
)

(define-read-only (get-geofence-alert (entity-id uint) (fence-id uint))
  (map-get? geofence-alerts { entity-id: entity-id, fence-id: fence-id })
)

(define-read-only (is-tracking-enabled)
  (var-get tracking-enabled)
)

;; Calculate distance between two points (simplified)
(define-read-only (calculate-distance (lat1 int) (lng1 int) (lat2 int) (lng2 int))
  (let
    (
      (lat-diff (if (> lat1 lat2) (- lat1 lat2) (- lat2 lat1)))
      (lng-diff (if (> lng1 lng2) (- lng1 lng2) (- lng2 lng1)))
    )
    ;; Simplified distance calculation (not accurate for real-world use)
    (+ lat-diff lng-diff)
  )
)

;; Check if point is within geofence
(define-read-only (is-within-geofence (lat int) (lng int) (fence-id uint))
  (match (map-get? geofences { fence-id: fence-id })
    fence-data
      (let
        (
          (distance (calculate-distance lat lng (get center-lat fence-data) (get center-lng fence-data)))
        )
        (<= distance (to-int (get radius fence-data)))
      )
    false
  )
)
