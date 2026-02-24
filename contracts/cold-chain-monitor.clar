;; ChillNet - Cold Chain Verification Smart Contract
;; Monitors perishable goods via sensor data with temperature compliance tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-temperature (err u105))
(define-constant err-invalid-humidity (err u106))
(define-constant err-shipment-completed (err u107))
(define-constant err-invalid-input (err u108))

;; Shipment status codes
(define-constant status-pending u0)
(define-constant status-in-transit u1)
(define-constant status-delivered u2)
(define-constant status-violated u3)
(define-constant status-cancelled u4)

;; Data Variables
(define-data-var shipment-counter uint u0)
(define-data-var total-violations uint u0)
(define-data-var total-deliveries uint u0)

;; Data Maps

;; Main shipment registry
(define-map shipments
  { shipment-id: uint }
  {
    owner: principal,
    origin: (string-ascii 100),
    destination: (string-ascii 100),
    product-name: (string-ascii 100),
    product-quantity: uint,
    min-temp: int,  ;; Temperature in Celsius * 100 (e.g., 200 = 2.00C)
    max-temp: int,
    status: uint,
    created-at: uint,
    delivered-at: (optional uint),
    violation-count: uint,
    total-readings: uint
  }
)

;; Sensor readings for each shipment
(define-map sensor-readings
  { shipment-id: uint, reading-index: uint }
  {
    timestamp: uint,
    temperature: int,  ;; Celsius * 100
    humidity: uint,    ;; Percentage (0-100)
    latitude: int,     ;; Degrees * 1000000
    longitude: int,    ;; Degrees * 1000000
    is-compliant: bool,
    recorded-by: principal
  }
)

;; Authorized verifiers who can add sensor readings
(define-map authorized-verifiers
  { verifier: principal }
  { authorized: bool, authorized-at: uint }
)

;; Shipment ownership verification
(define-map shipment-owners
  { shipment-id: uint }
  { owner: principal }
)

;; Violation records for detailed tracking
(define-map violations
  { shipment-id: uint, violation-index: uint }
  {
    timestamp: uint,
    temperature: int,
    violation-type: (string-ascii 50),
    severity: uint  ;; 1=minor, 2=moderate, 3=severe
  }
)

;; Read-only functions

;; Get shipment details
(define-read-only (get-shipment (shipment-id uint))
  (map-get? shipments { shipment-id: shipment-id })
)

;; Get sensor reading
(define-read-only (get-sensor-reading (shipment-id uint) (reading-index uint))
  (map-get? sensor-readings { shipment-id: shipment-id, reading-index: reading-index })
)

;; Check if verifier is authorized
(define-read-only (is-authorized-verifier (verifier principal))
  (default-to false
    (get authorized (map-get? authorized-verifiers { verifier: verifier }))
  )
)

;; Get total shipments
(define-read-only (get-total-shipments)
  (ok (var-get shipment-counter))
)

;; Get total violations across all shipments
(define-read-only (get-total-violations)
  (ok (var-get total-violations))
)

;; Get total successful deliveries
(define-read-only (get-total-deliveries)
  (ok (var-get total-deliveries))
)

;; Check if shipment exists
(define-read-only (shipment-exists (shipment-id uint))
  (is-some (map-get? shipments { shipment-id: shipment-id }))
)

;; Get shipment status
(define-read-only (get-shipment-status (shipment-id uint))
  (match (map-get? shipments { shipment-id: shipment-id })
    shipment (ok (get status shipment))
    err-not-found
  )
)

;; Get violation details
(define-read-only (get-violation (shipment-id uint) (violation-index uint))
  (map-get? violations { shipment-id: shipment-id, violation-index: violation-index })
)

;; Check shipment compliance status
(define-read-only (is-shipment-compliant (shipment-id uint))
  (match (map-get? shipments { shipment-id: shipment-id })
    shipment (ok (is-eq (get violation-count shipment) u0))
    err-not-found
  )
)

;; Get shipment owner
(define-read-only (get-shipment-owner (shipment-id uint))
  (match (map-get? shipment-owners { shipment-id: shipment-id })
    owner-record (ok (get owner owner-record))
    err-not-found
  )
)

;; Public functions

;; Create new shipment
(define-public (create-shipment
    (origin (string-ascii 100))
    (destination (string-ascii 100))
    (product-name (string-ascii 100))
    (product-quantity uint)
    (min-temp int)
    (max-temp int)
  )
  (let
    (
      (new-shipment-id (+ (var-get shipment-counter) u1))
      (current-time stacks-block-height)
    )
    ;; Validate input
    (asserts! (> product-quantity u0) err-invalid-input)
    (asserts! (< min-temp max-temp) err-invalid-temperature)
    
    ;; Create shipment
    (map-set shipments
      { shipment-id: new-shipment-id }
      {
        owner: tx-sender,
        origin: origin,
        destination: destination,
        product-name: product-name,
        product-quantity: product-quantity,
        min-temp: min-temp,
        max-temp: max-temp,
        status: status-pending,
        created-at: current-time,
        delivered-at: none,
        violation-count: u0,
        total-readings: u0
      }
    )
    
    ;; Set owner mapping
    (map-set shipment-owners
      { shipment-id: new-shipment-id }
      { owner: tx-sender }
    )
    
    ;; Increment counter
    (var-set shipment-counter new-shipment-id)
    
    (ok new-shipment-id)
  )
)

;; Start shipment (change status to in-transit)
(define-public (start-shipment (shipment-id uint))
  (let
    (
      (shipment (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-not-found))
    )
    ;; Verify owner
    (asserts! (is-eq tx-sender (get owner shipment)) err-unauthorized)
    
    ;; Verify status is pending
    (asserts! (is-eq (get status shipment) status-pending) err-invalid-status)
    
    ;; Update status
    (map-set shipments
      { shipment-id: shipment-id }
      (merge shipment { status: status-in-transit })
    )
    
    (ok true)
  )
)

;; Add sensor reading
(define-public (add-sensor-reading
    (shipment-id uint)
    (temperature int)
    (humidity uint)
    (latitude int)
    (longitude int)
  )
  (let
    (
      (shipment (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-not-found))
      (current-reading-index (get total-readings shipment))
      (is-temp-compliant (and 
        (>= temperature (get min-temp shipment))
        (<= temperature (get max-temp shipment))
      ))
      (current-time stacks-block-height)
    )
    ;; Verify authorized or owner
    (asserts! (or 
      (is-authorized-verifier tx-sender)
      (is-eq tx-sender (get owner shipment))
    ) err-unauthorized)
    
    ;; Verify shipment is active
    (asserts! (or
      (is-eq (get status shipment) status-pending)
      (is-eq (get status shipment) status-in-transit)
    ) err-shipment-completed)
    
    ;; Validate humidity range
    (asserts! (<= humidity u100) err-invalid-humidity)
    
    ;; Record sensor reading
    (map-set sensor-readings
      { shipment-id: shipment-id, reading-index: current-reading-index }
      {
        timestamp: current-time,
        temperature: temperature,
        humidity: humidity,
        latitude: latitude,
        longitude: longitude,
        is-compliant: is-temp-compliant,
        recorded-by: tx-sender
      }
    )
    
    ;; Update shipment
    (if is-temp-compliant
      ;; Compliant reading - just increment counter
      (map-set shipments
        { shipment-id: shipment-id }
        (merge shipment { total-readings: (+ current-reading-index u1) })
      )
      ;; Non-compliant reading - increment violations
      (begin
        (map-set shipments
          { shipment-id: shipment-id }
          (merge shipment {
            total-readings: (+ current-reading-index u1),
            violation-count: (+ (get violation-count shipment) u1),
            status: status-violated
          })
        )
        
        ;; Record violation details
        (map-set violations
          { shipment-id: shipment-id, violation-index: (get violation-count shipment) }
          {
            timestamp: current-time,
            temperature: temperature,
            violation-type: (if (< temperature (get min-temp shipment))
              "BELOW_MINIMUM"
              "ABOVE_MAXIMUM"
            ),
            severity: (calculate-severity temperature (get min-temp shipment) (get max-temp shipment))
          }
        )
        
        ;; Increment global violation counter
        (var-set total-violations (+ (var-get total-violations) u1))
      )
    )
    
    (ok current-reading-index)
  )
)

;; Complete delivery
(define-public (complete-delivery (shipment-id uint))
  (let
    (
      (shipment (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-not-found))
      (current-time stacks-block-height)
    )
    ;; Verify owner
    (asserts! (is-eq tx-sender (get owner shipment)) err-unauthorized)
    
    ;; Verify shipment is in transit or violated (can still deliver with violations)
    (asserts! (or
      (is-eq (get status shipment) status-in-transit)
      (is-eq (get status shipment) status-violated)
    ) err-invalid-status)
    
    ;; Update status to delivered
    (map-set shipments
      { shipment-id: shipment-id }
      (merge shipment {
        status: status-delivered,
        delivered-at: (some current-time)
      })
    )
    
    ;; Increment delivery counter
    (var-set total-deliveries (+ (var-get total-deliveries) u1))
    
    (ok true)
  )
)

;; Cancel shipment
(define-public (cancel-shipment (shipment-id uint))
  (let
    (
      (shipment (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-not-found))
    )
    ;; Verify owner
    (asserts! (is-eq tx-sender (get owner shipment)) err-unauthorized)
    
    ;; Cannot cancel delivered shipments
    (asserts! (not (is-eq (get status shipment) status-delivered)) err-invalid-status)
    
    ;; Update status
    (map-set shipments
      { shipment-id: shipment-id }
      (merge shipment { status: status-cancelled })
    )
    
    (ok true)
  )
)

;; Authorize verifier (contract owner only)
(define-public (authorize-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-verifiers
      { verifier: verifier }
      { authorized: true, authorized-at: stacks-block-height }
    )
    
    (ok true)
  )
)

;; Revoke verifier authorization (contract owner only)
(define-public (revoke-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-verifiers
      { verifier: verifier }
      { authorized: false, authorized-at: stacks-block-height }
    )
    
    (ok true)
  )
)

;; Private functions

;; Calculate violation severity based on temperature deviation
(define-private (calculate-severity (temp int) (min-temp int) (max-temp int))
  (let
    (
      (deviation (if (< temp min-temp)
        (- min-temp temp)
        (- temp max-temp)
      ))
    )
    (if (<= deviation 500)  ;; Within 5 degrees
      u1  ;; Minor
      (if (<= deviation 1000)  ;; Within 10 degrees
        u2  ;; Moderate
        u3  ;; Severe
      )
    )
  )
)

;; Initialize contract
(begin
  (var-set shipment-counter u0)
  (var-set total-violations u0)
  (var-set total-deliveries u0)
)

;; title: cold-chain-monitor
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

