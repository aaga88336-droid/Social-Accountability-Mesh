;; check-in-scheduler.clar
;; Coordinates weekly accountability calls and tracks partnership progress

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-PARTNERSHIP-EXISTS (err u101))
(define-constant ERR-PARTNERSHIP-NOT-FOUND (err u102))
(define-constant ERR-INVALID-PARTNER (err u103))
(define-constant ERR-CHECKIN-EXISTS (err u104))
(define-constant ERR-CHECKIN-NOT-FOUND (err u105))
(define-constant ERR-ALREADY-COMPLETED (err u106))
(define-constant ERR-INVALID-TIMESTAMP (err u107))
(define-constant ERR-STREAK-NOT-FOUND (err u108))
(define-constant WEEK-IN-SECONDS u604800)

;; Data Variables
(define-data-var partnership-nonce uint u0)
(define-data-var checkin-nonce uint u0)

;; Data Maps

;; Partnership structure: tracks accountability pairs
(define-map partnerships
  { partnership-id: uint }
  {
    partner-a: principal,
    partner-b: principal,
    created-at: uint,
    active: bool,
    total-checkins: uint
  }
)

;; User partnerships: allows lookup of user's partnerships
(define-map user-partnerships
  { user: principal, partnership-id: uint }
  { exists: bool }
)

;; Check-in sessions
(define-map checkins
  { checkin-id: uint }
  {
    partnership-id: uint,
    scheduled-time: uint,
    completed: bool,
    completed-at: uint,
    completed-by: principal,
    notes: (string-ascii 280)
  }
)

;; Partnership check-ins: tracks check-ins per partnership
(define-map partnership-checkins
  { partnership-id: uint, checkin-index: uint }
  { checkin-id: uint }
)

;; Streak tracking for users
(define-map user-streaks
  { user: principal }
  {
    current-streak: uint,
    longest-streak: uint,
    last-checkin: uint,
    total-completed: uint
  }
)

;; User statistics
(define-map user-stats
  { user: principal }
  {
    partnerships-created: uint,
    checkins-scheduled: uint,
    checkins-completed: uint,
    checkins-missed: uint
  }
)

;; Read-only functions

;; Get partnership details
(define-read-only (get-partnership (partnership-id uint))
  (map-get? partnerships { partnership-id: partnership-id })
)

;; Get check-in details
(define-read-only (get-checkin (checkin-id uint))
  (map-get? checkins { checkin-id: checkin-id })
)

;; Get user streak information
(define-read-only (get-user-streak (user principal))
  (map-get? user-streaks { user: user })
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (map-get? user-stats { user: user })
)

;; Check if users are partners
(define-read-only (are-partners (partnership-id uint) (user-a principal) (user-b principal))
  (match (map-get? partnerships { partnership-id: partnership-id })
    partnership
      (or
        (and (is-eq (get partner-a partnership) user-a) (is-eq (get partner-b partnership) user-b))
        (and (is-eq (get partner-a partnership) user-b) (is-eq (get partner-b partnership) user-a))
      )
    false
  )
)

;; Check if user is part of partnership
(define-read-only (is-partner (partnership-id uint) (user principal))
  (match (map-get? partnerships { partnership-id: partnership-id })
    partnership
      (or (is-eq (get partner-a partnership) user) (is-eq (get partner-b partnership) user))
    false
  )
)

;; Get partnership check-in by index
(define-read-only (get-partnership-checkin (partnership-id uint) (checkin-index uint))
  (match (map-get? partnership-checkins { partnership-id: partnership-id, checkin-index: checkin-index })
    record (get-checkin (get checkin-id record))
    none
  )
)

;; Public functions

;; Create a new accountability partnership
(define-public (create-partnership (partner principal))
  (let
    (
      (partnership-id (var-get partnership-nonce))
      (creator tx-sender)
    )
    ;; Validate partner is not creator
    (asserts! (not (is-eq creator partner)) ERR-INVALID-PARTNER)
    
    ;; Create partnership
    (map-set partnerships
      { partnership-id: partnership-id }
      {
        partner-a: creator,
        partner-b: partner,
        created-at: stacks-block-height,
        active: true,
        total-checkins: u0
      }
    )
    
    ;; Register partnership for both users
    (map-set user-partnerships { user: creator, partnership-id: partnership-id } { exists: true })
    (map-set user-partnerships { user: partner, partnership-id: partnership-id } { exists: true })
    
    ;; Initialize stats if needed
    (initialize-user-stats creator)
    (initialize-user-stats partner)
    (update-user-partnerships creator)
    
    ;; Increment nonce
    (var-set partnership-nonce (+ partnership-id u1))
    
    (ok partnership-id)
  )
)

;; Schedule a check-in session
(define-public (schedule-checkin (partnership-id uint) (scheduled-time uint))
  (let
    (
      (checkin-id (var-get checkin-nonce))
      (caller tx-sender)
    )
    ;; Validate partnership exists and caller is a partner
    (asserts! (is-partner partnership-id caller) ERR-UNAUTHORIZED)
    
    ;; Validate timestamp is in the future
    (asserts! (> scheduled-time stacks-block-height) ERR-INVALID-TIMESTAMP)
    
    ;; Get partnership data
    (match (map-get? partnerships { partnership-id: partnership-id })
      partnership
        (let
          (
            (checkin-index (get total-checkins partnership))
          )
          ;; Create check-in
          (map-set checkins
            { checkin-id: checkin-id }
            {
              partnership-id: partnership-id,
              scheduled-time: scheduled-time,
              completed: false,
              completed-at: u0,
              completed-by: caller,
              notes: ""
            }
          )
          
          ;; Link check-in to partnership
          (map-set partnership-checkins
            { partnership-id: partnership-id, checkin-index: checkin-index }
            { checkin-id: checkin-id }
          )
          
          ;; Update partnership
          (map-set partnerships
            { partnership-id: partnership-id }
            (merge partnership { total-checkins: (+ checkin-index u1) })
          )
          
          ;; Update caller stats
          (update-checkins-scheduled caller)
          
          ;; Increment nonce
          (var-set checkin-nonce (+ checkin-id u1))
          
          (ok checkin-id)
        )
      ERR-PARTNERSHIP-NOT-FOUND
    )
  )
)

;; Complete a check-in session
(define-public (complete-checkin (checkin-id uint) (notes (string-ascii 280)))
  (let
    (
      (caller tx-sender)
    )
    ;; Get check-in data
    (match (map-get? checkins { checkin-id: checkin-id })
      checkin
        (begin
          ;; Validate not already completed
          (asserts! (not (get completed checkin)) ERR-ALREADY-COMPLETED)
          
          ;; Validate caller is part of partnership
          (asserts! (is-partner (get partnership-id checkin) caller) ERR-UNAUTHORIZED)
          
          ;; Update check-in
          (map-set checkins
            { checkin-id: checkin-id }
            (merge checkin {
              completed: true,
              completed-at: stacks-block-height,
              completed-by: caller,
              notes: notes
            })
          )
          
          ;; Update streak
          (update-streak caller)
          
          ;; Update stats
          (update-checkins-completed caller)
          
          (ok true)
        )
      ERR-CHECKIN-NOT-FOUND
    )
  )
)

;; Deactivate a partnership
(define-public (deactivate-partnership (partnership-id uint))
  (let
    (
      (caller tx-sender)
    )
    ;; Validate caller is part of partnership
    (asserts! (is-partner partnership-id caller) ERR-UNAUTHORIZED)
    
    ;; Get and update partnership
    (match (map-get? partnerships { partnership-id: partnership-id })
      partnership
        (begin
          (map-set partnerships
            { partnership-id: partnership-id }
            (merge partnership { active: false })
          )
          (ok true)
        )
      ERR-PARTNERSHIP-NOT-FOUND
    )
  )
)

;; Private functions

;; Initialize user statistics
(define-private (initialize-user-stats (user principal))
  (match (map-get? user-stats { user: user })
    stats true
    (map-set user-stats
      { user: user }
      {
        partnerships-created: u0,
        checkins-scheduled: u0,
        checkins-completed: u0,
        checkins-missed: u0
      }
    )
  )
)

;; Update user partnerships count
(define-private (update-user-partnerships (user principal))
  (match (map-get? user-stats { user: user })
    stats
      (map-set user-stats
        { user: user }
        (merge stats { partnerships-created: (+ (get partnerships-created stats) u1) })
      )
    false
  )
)

;; Update scheduled check-ins count
(define-private (update-checkins-scheduled (user principal))
  (match (map-get? user-stats { user: user })
    stats
      (map-set user-stats
        { user: user }
        (merge stats { checkins-scheduled: (+ (get checkins-scheduled stats) u1) })
      )
    false
  )
)

;; Update completed check-ins count
(define-private (update-checkins-completed (user principal))
  (match (map-get? user-stats { user: user })
    stats
      (map-set user-stats
        { user: user }
        (merge stats { checkins-completed: (+ (get checkins-completed stats) u1) })
      )
    false
  )
)

;; Update user streak
(define-private (update-streak (user principal))
  (match (map-get? user-streaks { user: user })
    streak
      (let
        (
          (last-checkin (get last-checkin streak))
          (current-streak (get current-streak streak))
          (time-diff (- stacks-block-height last-checkin))
          ;; Streak continues if within 2 weeks
          (new-streak (if (<= time-diff (* WEEK-IN-SECONDS u2))
                         (+ current-streak u1)
                         u1))
          (new-longest (if (> new-streak (get longest-streak streak))
                          new-streak
                          (get longest-streak streak)))
        )
        (map-set user-streaks
          { user: user }
          {
            current-streak: new-streak,
            longest-streak: new-longest,
            last-checkin: stacks-block-height,
            total-completed: (+ (get total-completed streak) u1)
          }
        )
      )
    ;; Initialize streak if doesn't exist
    (map-set user-streaks
      { user: user }
      {
        current-streak: u1,
        longest-streak: u1,
        last-checkin: stacks-block-height,
        total-completed: u1
      }
    )
  )
)

;; title: check-in-scheduler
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

