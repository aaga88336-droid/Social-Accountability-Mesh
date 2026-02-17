;; progress-visibility-control.clar
;; Manages visibility and sharing permissions for user progress and achievements

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-PROGRESS-NOT-FOUND (err u201))
(define-constant ERR-INVALID-VISIBILITY (err u202))
(define-constant ERR-ACHIEVEMENT-NOT-FOUND (err u203))
(define-constant ERR-INVALID-CATEGORY (err u204))
(define-constant ERR-ALREADY-SHARED (err u205))
(define-constant ERR-NOT-AUTHORIZED-VIEWER (err u206))

;; Visibility levels
(define-constant VISIBILITY-PUBLIC "public")
(define-constant VISIBILITY-PARTNERS "partners")
(define-constant VISIBILITY-PRIVATE "private")

;; Categories
(define-constant CATEGORY-FITNESS "fitness")
(define-constant CATEGORY-CAREER "career")
(define-constant CATEGORY-CREATIVE "creative")
(define-constant CATEGORY-EDUCATION "education")
(define-constant CATEGORY-HABIT "habit")
(define-constant CATEGORY-OTHER "other")

;; Data Variables
(define-data-var progress-nonce uint u0)
(define-data-var achievement-nonce uint u0)

;; Data Maps

;; Progress entries
(define-map progress-entries
  { progress-id: uint }
  {
    owner: principal,
    title: (string-utf8 100),
    description: (string-utf8 500),
    category: (string-ascii 20),
    visibility: (string-ascii 10),
    created-at: uint,
    updated-at: uint,
    is-achievement: bool,
    celebration-count: uint
  }
)

;; User progress index
(define-map user-progress-index
  { owner: principal, progress-index: uint }
  { progress-id: uint }
)

;; User progress counts
(define-map user-progress-counts
  { owner: principal }
  { total-entries: uint }
)

;; Progress shares: tracks who can view specific progress
(define-map progress-shares
  { progress-id: uint, viewer: principal }
  { can-view: bool }
)

;; Achievements: special progress entries marked as wins
(define-map achievements
  { achievement-id: uint }
  {
    progress-id: uint,
    milestone: (string-utf8 100),
    celebrated-at: uint,
    public-shares: uint
  }
)

;; User achievement tracking
(define-map user-achievements
  { owner: principal }
  {
    total-achievements: uint,
    public-achievements: uint,
    private-achievements: uint
  }
)

;; Celebration reactions
(define-map celebrations
  { progress-id: uint, celebrator: principal }
  { celebrated: bool, timestamp: uint }
)

;; User visibility preferences by category
(define-map user-visibility-preferences
  { owner: principal, category: (string-ascii 20) }
  { default-visibility: (string-ascii 10) }
)

;; Read-only functions

;; Get progress entry details
(define-read-only (get-progress (progress-id uint))
  (map-get? progress-entries { progress-id: progress-id })
)

;; Get achievement details
(define-read-only (get-achievement (achievement-id uint))
  (map-get? achievements { achievement-id: achievement-id })
)

;; Get user's progress count
(define-read-only (get-user-progress-count (owner principal))
  (default-to { total-entries: u0 }
    (map-get? user-progress-counts { owner: owner })
  )
)

;; Get user's progress by index
(define-read-only (get-user-progress-by-index (owner principal) (progress-index uint))
  (match (map-get? user-progress-index { owner: owner, progress-index: progress-index })
    record (get-progress (get progress-id record))
    none
  )
)

;; Get user achievement stats
(define-read-only (get-user-achievement-stats (owner principal))
  (default-to 
    { total-achievements: u0, public-achievements: u0, private-achievements: u0 }
    (map-get? user-achievements { owner: owner })
  )
)

;; Check if user can view progress
(define-read-only (can-view-progress (progress-id uint) (viewer principal))
  (match (map-get? progress-entries { progress-id: progress-id })
    entry
      (let
        (
          (visibility (get visibility entry))
          (owner (get owner entry))
        )
        (or
          ;; Owner can always view
          (is-eq viewer owner)
          ;; Public is visible to all
          (is-eq visibility VISIBILITY-PUBLIC)
          ;; Check explicit shares
          (default-to false (get can-view (map-get? progress-shares { progress-id: progress-id, viewer: viewer })))
        )
      )
    false
  )
)

;; Get visibility preference for category
(define-read-only (get-visibility-preference (owner principal) (category (string-ascii 20)))
  (default-to { default-visibility: VISIBILITY-PRIVATE }
    (map-get? user-visibility-preferences { owner: owner, category: category })
  )
)

;; Check if user celebrated progress
(define-read-only (has-celebrated (progress-id uint) (celebrator principal))
  (default-to false
    (get celebrated (map-get? celebrations { progress-id: progress-id, celebrator: celebrator }))
  )
)

;; Public functions

;; Add new progress entry
(define-public (add-progress 
    (title (string-utf8 100))
    (description (string-utf8 500))
    (category (string-ascii 20))
    (visibility (string-ascii 10))
  )
  (let
    (
      (progress-id (var-get progress-nonce))
      (caller tx-sender)
      (user-count (get total-entries (get-user-progress-count caller)))
    )
    ;; Validate visibility level
    (asserts! (is-valid-visibility visibility) ERR-INVALID-VISIBILITY)
    
    ;; Validate category
    (asserts! (is-valid-category category) ERR-INVALID-CATEGORY)
    
    ;; Create progress entry
    (map-set progress-entries
      { progress-id: progress-id }
      {
        owner: caller,
        title: title,
        description: description,
        category: category,
        visibility: visibility,
        created-at: stacks-block-height,
        updated-at: stacks-block-height,
        is-achievement: false,
        celebration-count: u0
      }
    )
    
    ;; Index progress for user
    (map-set user-progress-index
      { owner: caller, progress-index: user-count }
      { progress-id: progress-id }
    )
    
    ;; Update user count
    (map-set user-progress-counts
      { owner: caller }
      { total-entries: (+ user-count u1) }
    )
    
    ;; Increment nonce
    (var-set progress-nonce (+ progress-id u1))
    
    (ok progress-id)
  )
)

;; Update progress visibility
(define-public (update-visibility (progress-id uint) (new-visibility (string-ascii 10)))
  (let
    (
      (caller tx-sender)
    )
    ;; Validate visibility
    (asserts! (is-valid-visibility new-visibility) ERR-INVALID-VISIBILITY)
    
    ;; Get and validate ownership
    (match (map-get? progress-entries { progress-id: progress-id })
      entry
        (begin
          (asserts! (is-eq (get owner entry) caller) ERR-UNAUTHORIZED)
          
          ;; Update entry
          (map-set progress-entries
            { progress-id: progress-id }
            (merge entry { 
              visibility: new-visibility,
              updated-at: stacks-block-height
            })
          )
          
          (ok true)
        )
      ERR-PROGRESS-NOT-FOUND
    )
  )
)

;; Mark progress as achievement
(define-public (mark-as-achievement (progress-id uint) (milestone (string-utf8 100)))
  (let
    (
      (achievement-id (var-get achievement-nonce))
      (caller tx-sender)
    )
    ;; Get and validate progress
    (match (map-get? progress-entries { progress-id: progress-id })
      entry
        (begin
          (asserts! (is-eq (get owner entry) caller) ERR-UNAUTHORIZED)
          
          ;; Update progress entry
          (map-set progress-entries
            { progress-id: progress-id }
            (merge entry { 
              is-achievement: true,
              updated-at: stacks-block-height
            })
          )
          
          ;; Create achievement record
          (map-set achievements
            { achievement-id: achievement-id }
            {
              progress-id: progress-id,
              milestone: milestone,
              celebrated-at: stacks-block-height,
              public-shares: u0
            }
          )
          
          ;; Update user achievement stats
          (update-achievement-stats caller (get visibility entry))
          
          ;; Increment nonce
          (var-set achievement-nonce (+ achievement-id u1))
          
          (ok achievement-id)
        )
      ERR-PROGRESS-NOT-FOUND
    )
  )
)

;; Share progress with specific user
(define-public (share-with-user (progress-id uint) (viewer principal))
  (let
    (
      (caller tx-sender)
    )
    ;; Validate ownership
    (match (map-get? progress-entries { progress-id: progress-id })
      entry
        (begin
          (asserts! (is-eq (get owner entry) caller) ERR-UNAUTHORIZED)
          
          ;; Grant view access
          (map-set progress-shares
            { progress-id: progress-id, viewer: viewer }
            { can-view: true }
          )
          
          (ok true)
        )
      ERR-PROGRESS-NOT-FOUND
    )
  )
)

;; Celebrate/react to progress
(define-public (celebrate-progress (progress-id uint))
  (let
    (
      (caller tx-sender)
    )
    ;; Check if can view progress
    (asserts! (can-view-progress progress-id caller) ERR-NOT-AUTHORIZED-VIEWER)
    
    ;; Check not already celebrated
    (asserts! (not (has-celebrated progress-id caller)) ERR-ALREADY-SHARED)
    
    ;; Record celebration
    (map-set celebrations
      { progress-id: progress-id, celebrator: caller }
      { celebrated: true, timestamp: stacks-block-height }
    )
    
    ;; Increment celebration count
    (match (map-get? progress-entries { progress-id: progress-id })
      entry
        (begin
          (map-set progress-entries
            { progress-id: progress-id }
            (merge entry { celebration-count: (+ (get celebration-count entry) u1) })
          )
          (ok true)
        )
      ERR-PROGRESS-NOT-FOUND
    )
  )
)

;; Set visibility preference for category
(define-public (set-visibility-preference 
    (category (string-ascii 20)) 
    (default-visibility (string-ascii 10))
  )
  (let
    (
      (caller tx-sender)
    )
    ;; Validate inputs
    (asserts! (is-valid-category category) ERR-INVALID-CATEGORY)
    (asserts! (is-valid-visibility default-visibility) ERR-INVALID-VISIBILITY)
    
    ;; Set preference
    (map-set user-visibility-preferences
      { owner: caller, category: category }
      { default-visibility: default-visibility }
    )
    
    (ok true)
  )
)

;; Update progress entry
(define-public (update-progress 
    (progress-id uint)
    (title (string-utf8 100))
    (description (string-utf8 500))
  )
  (let
    (
      (caller tx-sender)
    )
    ;; Get and validate ownership
    (match (map-get? progress-entries { progress-id: progress-id })
      entry
        (begin
          (asserts! (is-eq (get owner entry) caller) ERR-UNAUTHORIZED)
          
          ;; Update entry
          (map-set progress-entries
            { progress-id: progress-id }
            (merge entry { 
              title: title,
              description: description,
              updated-at: stacks-block-height
            })
          )
          
          (ok true)
        )
      ERR-PROGRESS-NOT-FOUND
    )
  )
)

;; Private functions

;; Validate visibility level
(define-private (is-valid-visibility (visibility (string-ascii 10)))
  (or
    (is-eq visibility VISIBILITY-PUBLIC)
    (is-eq visibility VISIBILITY-PARTNERS)
    (is-eq visibility VISIBILITY-PRIVATE)
  )
)

;; Validate category
(define-private (is-valid-category (category (string-ascii 20)))
  (or
    (is-eq category CATEGORY-FITNESS)
    (is-eq category CATEGORY-CAREER)
    (is-eq category CATEGORY-CREATIVE)
    (is-eq category CATEGORY-EDUCATION)
    (is-eq category CATEGORY-HABIT)
    (is-eq category CATEGORY-OTHER)
  )
)

;; Update achievement statistics
(define-private (update-achievement-stats (owner principal) (visibility (string-ascii 10)))
  (let
    (
      (current-stats (get-user-achievement-stats owner))
      (is-public (is-eq visibility VISIBILITY-PUBLIC))
    )
    (map-set user-achievements
      { owner: owner }
      {
        total-achievements: (+ (get total-achievements current-stats) u1),
        public-achievements: (if is-public 
                                (+ (get public-achievements current-stats) u1)
                                (get public-achievements current-stats)),
        private-achievements: (if (not is-public)
                                 (+ (get private-achievements current-stats) u1)
                                 (get private-achievements current-stats))
      }
    )
  )
)

;; title: progress-visibility-control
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

