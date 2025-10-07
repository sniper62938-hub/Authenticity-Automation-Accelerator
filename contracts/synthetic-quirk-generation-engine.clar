;; title: synthetic-quirk-generation-engine
;; version: 1.0.0
;; summary: Creates personalized 'random' habits and endearing flaws to enhance relatability scores
;; description: This contract generates synthetic personality quirks and manages relatability scoring for authentic digital interactions

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u1001))
(define-constant ERR-INVALID-QUIRK-TYPE (err u1002))
(define-constant ERR-QUIRK-NOT-FOUND (err u1003))
(define-constant ERR-USER-NOT-FOUND (err u1004))
(define-constant ERR-INVALID-SCORE (err u1005))
(define-constant ERR-QUIRK-ALREADY-EXISTS (err u1006))

(define-constant MAX-QUIRK-INTENSITY u100)
(define-constant MIN-QUIRK-INTENSITY u1)
(define-constant MAX-RELATABILITY-SCORE u1000)
(define-constant QUIRK-TYPE-HABIT u1)
(define-constant QUIRK-TYPE-FLAW u2)
(define-constant QUIRK-TYPE-MANNERISM u3)
(define-constant QUIRK-TYPE-PREFERENCE u4)

;; data vars
(define-data-var quirk-id-counter uint u0)
(define-data-var total-users uint u0)
(define-data-var contract-active bool true)

;; data maps
(define-map user-profiles
  principal
  {
    relatability-score: uint,
    quirk-count: uint,
    last-updated: uint,
    active: bool
  }
)

(define-map quirk-registry
  uint
  {
    owner: principal,
    quirk-type: uint,
    trait-name: (string-ascii 64),
    description: (string-ascii 256),
    intensity-level: uint,
    authenticity-score: uint,
    created-at: uint,
    active: bool
  }
)

(define-map user-quirks
  {user: principal, quirk-id: uint}
  {
    assigned-at: uint,
    effectiveness-rating: uint,
    times-used: uint
  }
)

(define-map quirk-templates
  {quirk-type: uint, template-id: uint}
  {
    name: (string-ascii 64),
    base-description: (string-ascii 256),
    default-intensity: uint,
    popularity-score: uint
  }
)

;; public functions

;; Initialize a new user profile
(define-public (create-user-profile)
  (let
    (
      (user tx-sender)
      (current-block-height burn-block-height)
    )
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? user-profiles user)) ERR-QUIRK-ALREADY-EXISTS)
    (map-set user-profiles
      user
      {
        relatability-score: u500,
        quirk-count: u0,
        last-updated: current-block-height,
        active: true
      }
    )
    (var-set total-users (+ (var-get total-users) u1))
    (ok user)
  )
)

;; Generate a new quirk for a user
(define-public (generate-quirk (quirk-type uint) (trait-name (string-ascii 64)) (description (string-ascii 256)) (intensity-level uint))
  (let
    (
      (user tx-sender)
      (quirk-id (+ (var-get quirk-id-counter) u1))
      (current-block-height burn-block-height)
      (user-profile (unwrap! (map-get? user-profiles user) ERR-USER-NOT-FOUND))
    )
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (get active user-profile) ERR-USER-NOT-FOUND)
    (asserts! (and (>= quirk-type u1) (<= quirk-type u4)) ERR-INVALID-QUIRK-TYPE)
    (asserts! (and (>= intensity-level MIN-QUIRK-INTENSITY) (<= intensity-level MAX-QUIRK-INTENSITY)) ERR-INVALID-SCORE)
    
    ;; Create the quirk
    (map-set quirk-registry
      quirk-id
      {
        owner: user,
        quirk-type: quirk-type,
        trait-name: trait-name,
        description: description,
        intensity-level: intensity-level,
        authenticity-score: (calculate-authenticity-score intensity-level quirk-type),
        created-at: current-block-height,
        active: true
      }
    )
    
    ;; Assign quirk to user
    (map-set user-quirks
      {user: user, quirk-id: quirk-id}
      {
        assigned-at: current-block-height,
        effectiveness-rating: u50,
        times-used: u0
      }
    )
    
    ;; Update user profile
    (map-set user-profiles
      user
      (merge user-profile {
        quirk-count: (+ (get quirk-count user-profile) u1),
        last-updated: current-block-height,
        relatability-score: (update-relatability-score user)
      })
    )
    
    (var-set quirk-id-counter quirk-id)
    (ok quirk-id)
  )
)

;; Update quirk effectiveness based on usage
(define-public (update-quirk-effectiveness (quirk-id uint) (effectiveness-rating uint))
  (let
    (
      (user tx-sender)
      (quirk-data (unwrap! (map-get? user-quirks {user: user, quirk-id: quirk-id}) ERR-QUIRK-NOT-FOUND))
    )
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= effectiveness-rating u1) (<= effectiveness-rating u100)) ERR-INVALID-SCORE)
    
    (map-set user-quirks
      {user: user, quirk-id: quirk-id}
      (merge quirk-data {
        effectiveness-rating: effectiveness-rating,
        times-used: (+ (get times-used quirk-data) u1)
      })
    )
    
    ;; Recalculate user's relatability score
    (map-set user-profiles
      user
      (merge (unwrap! (map-get? user-profiles user) ERR-USER-NOT-FOUND) {
        relatability-score: (update-relatability-score user),
        last-updated: burn-block-height
      })
    )
    
    (ok true)
  )
)

;; Deactivate a quirk
(define-public (deactivate-quirk (quirk-id uint))
  (let
    (
      (user tx-sender)
      (quirk (unwrap! (map-get? quirk-registry quirk-id) ERR-QUIRK-NOT-FOUND))
    )
    (asserts! (is-eq (get owner quirk) user) ERR-NOT-AUTHORIZED)
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    
    (map-set quirk-registry
      quirk-id
      (merge quirk {active: false})
    )
    
    (ok true)
  )
)

;; read only functions

;; Get user profile information
(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles user)
)

;; Get quirk details
(define-read-only (get-quirk-details (quirk-id uint))
  (map-get? quirk-registry quirk-id)
)

;; Get user's quirk assignment details
(define-read-only (get-user-quirk-details (user principal) (quirk-id uint))
  (map-get? user-quirks {user: user, quirk-id: quirk-id})
)

;; Get total number of users
(define-read-only (get-total-users)
  (var-get total-users)
)

;; Get current quirk ID counter
(define-read-only (get-quirk-counter)
  (var-get quirk-id-counter)
)

;; Check if contract is active
(define-read-only (is-contract-active)
  (var-get contract-active)
)

;; Calculate relatability score for a user
(define-read-only (calculate-user-relatability (user principal))
  (match (map-get? user-profiles user)
    user-data (ok (get relatability-score user-data))
    ERR-USER-NOT-FOUND
  )
)

;; private functions

;; Calculate authenticity score based on intensity and type
(define-private (calculate-authenticity-score (intensity uint) (quirk-type uint))
  (let
    (
      (type-modifier (if (is-eq quirk-type QUIRK-TYPE-FLAW) u120 u100))
      (intensity-factor (/ (* intensity u10) u10))
    )
    (min (+ intensity-factor type-modifier) u1000)
  )
)

;; Update user's relatability score based on their quirks
(define-private (update-relatability-score (user principal))
  (let
    (
      (user-data (unwrap-panic (map-get? user-profiles user)))
      (base-score u500)
      (quirk-bonus (* (get quirk-count user-data) u50))
      (max-bonus u500)
    )
    (min (+ base-score (min quirk-bonus max-bonus)) MAX-RELATABILITY-SCORE)
  )
)

;; Get minimum value between two uints
(define-private (min (a uint) (b uint))
  (if (<= a b) a b)
)

;; Get maximum value between two uints  
(define-private (max (a uint) (b uint))
  (if (>= a b) a b)
)
