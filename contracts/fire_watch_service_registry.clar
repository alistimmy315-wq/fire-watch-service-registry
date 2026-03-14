;; title: fire_watch_service_registry
;; version: 1.0.0
;; summary: Smart contract for Fire Watch Service Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-ALREADY-REGISTERED u409)
(define-constant ERR-INVALID-PRICE u400)
(define-constant CONTRACT-OWNER tx-sender)

(define-map services
  { service-id: uint }
  {
    provider: principal,
    service-name: (string-ascii 100),
    hourly-rate: uint,
    coverage-area: (string-ascii 200),
    available: bool,
    created-at: uint,
    total-hours-served: uint
  }
)

(define-map provider-registrations
  { provider: principal }
  {
    service-ids: (list 10 uint),
    registration-date: uint,
    reputation-score: uint
  }
)

(define-map service-assignments
  { assignment-id: uint }
  {
    service-id: uint,
    client: principal,
    hours-assigned: uint,
    status: (string-ascii 20),
    assigned-at: uint
  }
)

(define-data-var service-counter uint u0)
(define-data-var assignment-counter uint u0)

(define-public (register-service (name (string-ascii 100)) (rate uint) (area (string-ascii 200)))
  (begin
    (asserts! (> rate u0) (err ERR-INVALID-PRICE))
    (let ((service-id (var-get service-counter)))
      (map-set services
        { service-id: service-id }
        {
          provider: tx-sender,
          service-name: name,
          hourly-rate: rate,
          coverage-area: area,
          available: true,
          created-at: burn-block-height,
          total-hours-served: u0
        }
      )
      (var-set service-counter (+ service-id u1))
      (ok service-id)
    )
  )
)

(define-public (update-availability (service-id uint) (available bool))
  (let ((service (map-get? services { service-id: service-id })))
    (match service
      service-data (if (is-eq (get provider service-data) tx-sender)
        (begin
          (map-set services
            { service-id: service-id }
            (merge service-data { available: available })
          )
          (ok true)
        )
        (err ERR-UNAUTHORIZED)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (assign-service (service-id uint) (hours uint) (client principal))
  (let ((service (map-get? services { service-id: service-id })))
    (match service
      service-data (if (get available service-data)
        (begin
          (let ((assignment-id (var-get assignment-counter)))
            (map-set service-assignments
              { assignment-id: assignment-id }
              {
                service-id: service-id,
                client: client,
                hours-assigned: hours,
                status: "active",
                assigned-at: burn-block-height
              }
            )
            (map-set services
              { service-id: service-id }
              (merge service-data { total-hours-served: (+ (get total-hours-served service-data) hours) })
            )
            (var-set assignment-counter (+ assignment-id u1))
            (ok assignment-id)
          )
        )
        (err ERR-UNAUTHORIZED)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (close-assignment (assignment-id uint))
  (let ((assignment (map-get? service-assignments { assignment-id: assignment-id })))
    (match assignment
      assign-data (begin
        (map-set service-assignments
          { assignment-id: assignment-id }
          (merge assign-data { status: "closed" })
        )
        (ok true)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-read-only (get-service (service-id uint))
  (map-get? services { service-id: service-id })
)

(define-read-only (get-assignment (assignment-id uint))
  (map-get? service-assignments { assignment-id: assignment-id })
)

(define-read-only (get-service-count)
  (ok (var-get service-counter))
)
