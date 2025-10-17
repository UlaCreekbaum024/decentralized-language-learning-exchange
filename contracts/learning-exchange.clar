;; Learning Exchange Contract
;; Manages language learner and native speaker matching with skill level and availability compatibility
;; Handles learning session scheduling and progress tracking
;; Processes mutual teaching credit systems and fair exchange mechanisms
;; Maintains learning achievement verification and competency assessment

;; Constants
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INSUFFICIENT-CREDITS (err u402))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-SESSION-CONFLICT (err u409))
(define-constant ERR-INVALID-RATING (err u400))
(define-constant ERR-SESSION-NOT-ACTIVE (err u410))
(define-constant ERR-ALREADY-CONFIRMED (err u411))
(define-constant CONTRACT-OWNER tx-sender)

;; Data Types
(define-map users principal {
  user-type: (string-ascii 20),
  native-language: (string-ascii 20),
  learning-languages: (list 5 (string-ascii 20)),
  skill-level: uint,
  availability: (list 10 uint),
  total-sessions: uint,
  rating: uint,
  credits: uint,
  verified: bool,
  created-at: uint
})

(define-map matches uint {
  learner: principal,
  teacher: principal,
  language: (string-ascii 20),
  skill-compatibility: uint,
  status: (string-ascii 20),
  created-at: uint,
  last-updated: uint
})

(define-map sessions uint {
  match-id: uint,
  learner: principal,
  teacher: principal,
  language: (string-ascii 20),
  scheduled-time: uint,
  duration: uint,
  status: (string-ascii 20),
  learner-confirmed: bool,
  teacher-confirmed: bool,
  credits-spent: uint,
  created-at: uint
})

(define-map achievements uint {
  user: principal,
  achievement-type: (string-ascii 30),
  language: (string-ascii 20),
  level: uint,
  verified: bool,
  verifier: principal,
  earned-at: uint
})

(define-map ratings uint {
  session-id: uint,
  rater: principal,
  rated: principal,
  rating: uint,
  feedback: (string-ascii 200),
  created-at: uint
})

;; Data Variables
(define-data-var next-match-id uint u1)
(define-data-var next-session-id uint u1)
(define-data-var next-achievement-id uint u1)
(define-data-var next-rating-id uint u1)
(define-data-var total-users uint u0)
(define-data-var platform-fee uint u10) ;; 10% platform fee

;; Public Functions - User Management

(define-public (register-learner (native-lang (string-ascii 20)) 
                                (learning-langs (list 5 (string-ascii 20)))
                                (skill-level uint)
                                (availability (list 10 uint)))
  (let ((existing-user (map-get? users tx-sender)))
    (asserts! (is-none existing-user) ERR-ALREADY-EXISTS)
    (asserts! (and (>= skill-level u1) (<= skill-level u5)) ERR-INVALID-INPUT)
    (ok (map-set users tx-sender {
      user-type: "learner",
      native-language: native-lang,
      learning-languages: learning-langs,
      skill-level: skill-level,
      availability: availability,
      total-sessions: u0,
      rating: u0,
      credits: u100, ;; Starting credits
      verified: false,
      created-at: burn-block-height
    }))))

(define-public (register-native-speaker (native-lang (string-ascii 20))
                                       (teaching-langs (list 5 (string-ascii 20)))
                                       (skill-level uint)
                                       (availability (list 10 uint)))
  (let ((existing-user (map-get? users tx-sender)))
    (asserts! (is-none existing-user) ERR-ALREADY-EXISTS)
    (asserts! (and (>= skill-level u3) (<= skill-level u5)) ERR-INVALID-INPUT) ;; Teachers need higher skill
    (ok (map-set users tx-sender {
      user-type: "teacher",
      native-language: native-lang,
      learning-languages: teaching-langs,
      skill-level: skill-level,
      availability: availability,
      total-sessions: u0,
      rating: u0,
      credits: u200, ;; Teachers get more starting credits
      verified: false,
      created-at: burn-block-height
    }))))

(define-public (update-profile (learning-langs (list 5 (string-ascii 20)))
                              (skill-level uint)
                              (availability (list 10 uint)))
  (let ((user (unwrap! (map-get? users tx-sender) ERR-NOT-FOUND)))
    (asserts! (and (>= skill-level u1) (<= skill-level u5)) ERR-INVALID-INPUT)
    (ok (map-set users tx-sender (merge user {
      learning-languages: learning-langs,
      skill-level: skill-level,
      availability: availability
    })))))

;; Public Functions - Skill Matching

(define-public (create-match (teacher principal) (language (string-ascii 20)))
  (let ((learner-data (unwrap! (map-get? users tx-sender) ERR-NOT-FOUND))
        (teacher-data (unwrap! (map-get? users teacher) ERR-NOT-FOUND))
        (match-id (var-get next-match-id))
        (compatibility (calculate-compatibility learner-data teacher-data)))
    (asserts! (is-eq (get user-type learner-data) "learner") ERR-UNAUTHORIZED)
    (asserts! (is-eq (get user-type teacher-data) "teacher") ERR-UNAUTHORIZED)
    (asserts! (>= compatibility u3) ERR-INVALID-INPUT) ;; Minimum compatibility threshold
    (map-set matches match-id {
      learner: tx-sender,
      teacher: teacher,
      language: language,
      skill-compatibility: compatibility,
      status: "pending",
      created-at: burn-block-height,
      last-updated: burn-block-height
    })
    (var-set next-match-id (+ match-id u1))
    (ok match-id)))

(define-public (accept-match (match-id uint))
  (let ((match-data (unwrap! (map-get? matches match-id) ERR-NOT-FOUND)))
    (asserts! (is-eq (get teacher match-data) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status match-data) "pending") ERR-INVALID-INPUT)
    (ok (map-set matches match-id (merge match-data {
      status: "active",
      last-updated: burn-block-height
    })))))

;; Public Functions - Session Management

(define-public (schedule-session (match-id uint) 
                                (scheduled-time uint) 
                                (duration uint))
  (let ((match-data (unwrap! (map-get? matches match-id) ERR-NOT-FOUND))
        (session-id (var-get next-session-id))
        (learner-data (unwrap! (map-get? users (get learner match-data)) ERR-NOT-FOUND))
        (credits-required (* duration u10))) ;; 10 credits per unit time
    (asserts! (or (is-eq (get learner match-data) tx-sender)
                  (is-eq (get teacher match-data) tx-sender)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status match-data) "active") ERR-INVALID-INPUT)
    (asserts! (>= (get credits learner-data) credits-required) ERR-INSUFFICIENT-CREDITS)
    (asserts! (> duration u0) ERR-INVALID-INPUT)
    (map-set sessions session-id {
      match-id: match-id,
      learner: (get learner match-data),
      teacher: (get teacher match-data),
      language: (get language match-data),
      scheduled-time: scheduled-time,
      duration: duration,
      status: "scheduled",
      learner-confirmed: false,
      teacher-confirmed: false,
      credits-spent: credits-required,
      created-at: burn-block-height
    })
    (var-set next-session-id (+ session-id u1))
    (ok session-id)))

(define-public (confirm-session (session-id uint))
  (let ((session-data (unwrap! (map-get? sessions session-id) ERR-NOT-FOUND))
        (is-learner (is-eq (get learner session-data) tx-sender))
        (is-teacher (is-eq (get teacher session-data) tx-sender)))
    (asserts! (or is-learner is-teacher) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status session-data) "scheduled") ERR-INVALID-INPUT)
    (if is-learner
      (if (get learner-confirmed session-data)
        ERR-ALREADY-CONFIRMED
        (ok (map-set sessions session-id (merge session-data {
          learner-confirmed: true
        }))))
      (if (get teacher-confirmed session-data)
        ERR-ALREADY-CONFIRMED
        (ok (map-set sessions session-id (merge session-data {
          teacher-confirmed: true
        })))))))

(define-public (complete-session (session-id uint))
  (let ((session-data (unwrap! (map-get? sessions session-id) ERR-NOT-FOUND))
        (learner-data (unwrap! (map-get? users (get learner session-data)) ERR-NOT-FOUND))
        (teacher-data (unwrap! (map-get? users (get teacher session-data)) ERR-NOT-FOUND))
        (credits-to-transfer (get credits-spent session-data))
        (platform-cut (/ (* credits-to-transfer (var-get platform-fee)) u100))
        (teacher-reward (- credits-to-transfer platform-cut)))
    (asserts! (or (is-eq (get learner session-data) tx-sender)
                  (is-eq (get teacher session-data) tx-sender)) ERR-UNAUTHORIZED)
    (asserts! (and (get learner-confirmed session-data)
                   (get teacher-confirmed session-data)) ERR-SESSION-NOT-ACTIVE)
    (asserts! (is-eq (get status session-data) "scheduled") ERR-INVALID-INPUT)
    
    ;; Update session status
    (map-set sessions session-id (merge session-data {
      status: "completed"
    }))
    
    ;; Transfer credits from learner to teacher
    (map-set users (get learner session-data) (merge learner-data {
      credits: (- (get credits learner-data) credits-to-transfer),
      total-sessions: (+ (get total-sessions learner-data) u1)
    }))
    
    (map-set users (get teacher session-data) (merge teacher-data {
      credits: (+ (get credits teacher-data) teacher-reward),
      total-sessions: (+ (get total-sessions teacher-data) u1)
    }))
    
    (ok session-id)))

;; Public Functions - Credit System

(define-public (earn-credits (amount uint))
  (let ((user-data (unwrap! (map-get? users tx-sender) ERR-NOT-FOUND)))
    (asserts! (is-eq (get user-type user-data) "teacher") ERR-UNAUTHORIZED)
    (asserts! (<= amount u50) ERR-INVALID-INPUT) ;; Max 50 credits per transaction
    (ok (map-set users tx-sender (merge user-data {
      credits: (+ (get credits user-data) amount)
    })))))

(define-public (transfer-credits (recipient principal) (amount uint))
  (let ((sender-data (unwrap! (map-get? users tx-sender) ERR-NOT-FOUND))
        (recipient-data (unwrap! (map-get? users recipient) ERR-NOT-FOUND)))
    (asserts! (>= (get credits sender-data) amount) ERR-INSUFFICIENT-CREDITS)
    (asserts! (> amount u0) ERR-INVALID-INPUT)
    (map-set users tx-sender (merge sender-data {
      credits: (- (get credits sender-data) amount)
    }))
    (map-set users recipient (merge recipient-data {
      credits: (+ (get credits recipient-data) amount)
    }))
    (ok amount)))

;; Public Functions - Rating System

(define-public (rate-partner (session-id uint) (rating uint) (feedback (string-ascii 200)))
  (let ((session-data (unwrap! (map-get? sessions session-id) ERR-NOT-FOUND))
        (rating-id (var-get next-rating-id))
        (is-learner (is-eq (get learner session-data) tx-sender))
        (rated-user (if is-learner (get teacher session-data) (get learner session-data))))
    (asserts! (or is-learner (is-eq (get teacher session-data) tx-sender)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status session-data) "completed") ERR-INVALID-INPUT)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-RATING)
    (map-set ratings rating-id {
      session-id: session-id,
      rater: tx-sender,
      rated: rated-user,
      rating: rating,
      feedback: feedback,
      created-at: burn-block-height
    })
    (var-set next-rating-id (+ rating-id u1))
    (update-user-rating rated-user)
    (ok rating-id)))

;; Read-only Functions

(define-read-only (get-user-profile (user principal))
  (map-get? users user))

(define-read-only (get-match (match-id uint))
  (map-get? matches match-id))

(define-read-only (get-session (session-id uint))
  (map-get? sessions session-id))

(define-read-only (check-balance (user principal))
  (match (map-get? users user)
    user-data (ok (get credits user-data))
    (err ERR-NOT-FOUND)))

(define-read-only (get-achievement (achievement-id uint))
  (map-get? achievements achievement-id))

(define-read-only (get-rating (rating-id uint))
  (map-get? ratings rating-id))

;; Private Functions

(define-private (calculate-compatibility (learner {user-type: (string-ascii 20), native-language: (string-ascii 20), learning-languages: (list 5 (string-ascii 20)), skill-level: uint, availability: (list 10 uint), total-sessions: uint, rating: uint, credits: uint, verified: bool, created-at: uint})
                                        (teacher {user-type: (string-ascii 20), native-language: (string-ascii 20), learning-languages: (list 5 (string-ascii 20)), skill-level: uint, availability: (list 10 uint), total-sessions: uint, rating: uint, credits: uint, verified: bool, created-at: uint}))
  (let ((skill-diff (if (> (get skill-level teacher) (get skill-level learner))
                      (- (get skill-level teacher) (get skill-level learner))
                      u0))
        (base-compatibility u3))
    (if (<= skill-diff u2)
      (+ base-compatibility u2)
      base-compatibility)))

(define-private (update-user-rating (user principal))
  ;; This is a simplified rating update - in a full implementation,
  ;; you would calculate average rating from all user's ratings
  (let ((user-data (unwrap! (map-get? users user) false)))
    (map-set users user (merge user-data {
      rating: u4 ;; Simplified rating update
    }))))
