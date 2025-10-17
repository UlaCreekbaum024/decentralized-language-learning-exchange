;; Cultural Integration Contract
;; Coordinates cultural exchange programs and immersive learning experiences
;; Manages community events and language practice groups
;; Handles mentor matching and advanced learner support systems
;; Provides cultural competency development and cross-cultural communication skill building

;; Constants
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-PROGRAM-FULL (err u403))
(define-constant ERR-NOT-ELIGIBLE (err u405))
(define-constant ERR-ALREADY-JOINED (err u406))
(define-constant ERR-EVENT-FULL (err u407))
(define-constant ERR-INVALID-STATUS (err u408))
(define-constant CONTRACT-OWNER tx-sender)

;; Data Types
(define-map cultural-programs uint {
  title: (string-ascii 50),
  description: (string-ascii 200),
  creator: principal,
  target-culture: (string-ascii 30),
  language: (string-ascii 20),
  difficulty-level: uint,
  max-participants: uint,
  current-participants: uint,
  duration-weeks: uint,
  start-date: uint,
  status: (string-ascii 20),
  rewards: uint,
  created-at: uint
})

(define-map program-participants {program-id: uint, participant: principal} {
  joined-at: uint,
  progress-percentage: uint,
  completion-status: (string-ascii 20),
  cultural-points: uint,
  mentor-assigned: (optional principal),
  feedback-score: uint
})

(define-map community-events uint {
  title: (string-ascii 50),
  description: (string-ascii 200),
  organizer: principal,
  event-type: (string-ascii 30),
  language-focus: (string-ascii 20),
  max-attendees: uint,
  current-attendees: uint,
  event-date: uint,
  duration-hours: uint,
  location-type: (string-ascii 20),
  cultural-theme: (string-ascii 30),
  status: (string-ascii 20),
  created-at: uint
})

(define-map event-attendees {event-id: uint, attendee: principal} {
  registered-at: uint,
  attendance-confirmed: bool,
  feedback-provided: bool,
  cultural-learning-points: uint
})

(define-map mentors principal {
  languages: (list 5 (string-ascii 20)),
  cultural-backgrounds: (list 3 (string-ascii 30)),
  experience-years: uint,
  specializations: (list 5 (string-ascii 30)),
  max-mentees: uint,
  current-mentees: uint,
  total-sessions: uint,
  rating: uint,
  availability: (list 7 bool), ;; Days of week availability
  verified: bool,
  created-at: uint
})

(define-map mentorship-relationships uint {
  mentor: principal,
  mentee: principal,
  language: (string-ascii 20),
  cultural-focus: (string-ascii 30),
  start-date: uint,
  status: (string-ascii 20),
  sessions-completed: uint,
  mentee-progress: uint,
  last-interaction: uint,
  goals: (string-ascii 200)
})

(define-map cultural-assessments uint {
  user: principal,
  assessment-type: (string-ascii 30),
  culture: (string-ascii 30),
  language: (string-ascii 20),
  score: uint,
  competency-level: (string-ascii 20),
  areas-improvement: (list 5 (string-ascii 30)),
  assessor: principal,
  completed-at: uint,
  valid-until: uint
})

(define-map immersive-experiences uint {
  title: (string-ascii 50),
  description: (string-ascii 200),
  coordinator: principal,
  experience-type: (string-ascii 30),
  target-culture: (string-ascii 30),
  language: (string-ascii 20),
  intensity-level: uint,
  max-participants: uint,
  current-participants: uint,
  duration-days: uint,
  start-date: uint,
  cost-credits: uint,
  prerequisites: (list 3 (string-ascii 30)),
  status: (string-ascii 20),
  created-at: uint
})

;; Data Variables
(define-data-var next-program-id uint u1)
(define-data-var next-event-id uint u1)
(define-data-var next-mentorship-id uint u1)
(define-data-var next-assessment-id uint u1)
(define-data-var next-experience-id uint u1)
(define-data-var total-cultural-programs uint u0)
(define-data-var total-community-events uint u0)
(define-data-var cultural-points-rate uint u5) ;; Points per activity

;; Public Functions - Cultural Programs

(define-public (create-cultural-program (title (string-ascii 50))
                                       (description (string-ascii 200))
                                       (target-culture (string-ascii 30))
                                       (language (string-ascii 20))
                                       (difficulty-level uint)
                                       (max-participants uint)
                                       (duration-weeks uint)
                                       (start-date uint)
                                       (rewards uint))
  (let ((program-id (var-get next-program-id)))
    (asserts! (and (>= difficulty-level u1) (<= difficulty-level u5)) ERR-INVALID-INPUT)
    (asserts! (and (> max-participants u0) (<= max-participants u100)) ERR-INVALID-INPUT)
    (asserts! (and (> duration-weeks u0) (<= duration-weeks u52)) ERR-INVALID-INPUT)
(asserts! (> start-date burn-block-height) ERR-INVALID-INPUT)
    (map-set cultural-programs program-id {
      title: title,
      description: description,
      creator: tx-sender,
      target-culture: target-culture,
      language: language,
      difficulty-level: difficulty-level,
      max-participants: max-participants,
      current-participants: u0,
      duration-weeks: duration-weeks,
      start-date: start-date,
      status: "active",
      rewards: rewards,
      created-at: burn-block-height
    })
    (var-set next-program-id (+ program-id u1))
    (var-set total-cultural-programs (+ (var-get total-cultural-programs) u1))
    (ok program-id)))

(define-public (join-program (program-id uint))
  (let ((program (unwrap! (map-get? cultural-programs program-id) ERR-NOT-FOUND))
        (participant-key {program-id: program-id, participant: tx-sender})
        (existing-participant (map-get? program-participants participant-key)))
    (asserts! (is-none existing-participant) ERR-ALREADY-JOINED)
    (asserts! (is-eq (get status program) "active") ERR-INVALID-STATUS)
    (asserts! (< (get current-participants program) (get max-participants program)) ERR-PROGRAM-FULL)
    (asserts! (>= burn-block-height (- (get start-date program) u1000)) ERR-NOT-ELIGIBLE) ;; Can join 1000 blocks before start
    (map-set program-participants participant-key {
      joined-at: burn-block-height,
      progress-percentage: u0,
      completion-status: "active",
      cultural-points: u0,
      mentor-assigned: none,
      feedback-score: u0
    })
    (map-set cultural-programs program-id (merge program {
      current-participants: (+ (get current-participants program) u1)
    }))
    (ok true)))

(define-public (complete-program (program-id uint))
  (let ((program (unwrap! (map-get? cultural-programs program-id) ERR-NOT-FOUND))
        (participant-key {program-id: program-id, participant: tx-sender})
        (participant-data (unwrap! (map-get? program-participants participant-key) ERR-NOT-FOUND)))
    (asserts! (is-eq (get completion-status participant-data) "active") ERR-INVALID-STATUS)
    (asserts! (>= (get progress-percentage participant-data) u80) ERR-NOT-ELIGIBLE) ;; Need 80% progress
    (map-set program-participants participant-key (merge participant-data {
      completion-status: "completed",
      progress-percentage: u100,
      cultural-points: (+ (get cultural-points participant-data) (get rewards program))
    }))
    (ok true)))

;; Public Functions - Community Events

(define-public (create-event (title (string-ascii 50))
                            (description (string-ascii 200))
                            (event-type (string-ascii 30))
                            (language-focus (string-ascii 20))
                            (max-attendees uint)
                            (event-date uint)
                            (duration-hours uint)
                            (location-type (string-ascii 20))
                            (cultural-theme (string-ascii 30)))
  (let ((event-id (var-get next-event-id)))
    (asserts! (and (> max-attendees u0) (<= max-attendees u500)) ERR-INVALID-INPUT)
    (asserts! (> event-date burn-block-height) ERR-INVALID-INPUT)
    (asserts! (and (> duration-hours u0) (<= duration-hours u24)) ERR-INVALID-INPUT)
    (map-set community-events event-id {
      title: title,
      description: description,
      organizer: tx-sender,
      event-type: event-type,
      language-focus: language-focus,
      max-attendees: max-attendees,
      current-attendees: u0,
      event-date: event-date,
      duration-hours: duration-hours,
      location-type: location-type,
      cultural-theme: cultural-theme,
      status: "scheduled",
      created-at: burn-block-height
    })
    (var-set next-event-id (+ event-id u1))
    (var-set total-community-events (+ (var-get total-community-events) u1))
    (ok event-id)))

(define-public (register-for-event (event-id uint))
  (let ((event (unwrap! (map-get? community-events event-id) ERR-NOT-FOUND))
        (attendee-key {event-id: event-id, attendee: tx-sender})
        (existing-attendee (map-get? event-attendees attendee-key)))
    (asserts! (is-none existing-attendee) ERR-ALREADY-JOINED)
    (asserts! (is-eq (get status event) "scheduled") ERR-INVALID-STATUS)
    (asserts! (< (get current-attendees event) (get max-attendees event)) ERR-EVENT-FULL)
    (asserts! (> (get event-date event) burn-block-height) ERR-INVALID-INPUT)
    (map-set event-attendees attendee-key {
      registered-at: burn-block-height,
      attendance-confirmed: false,
      feedback-provided: false,
      cultural-learning-points: u0
    })
    (map-set community-events event-id (merge event {
      current-attendees: (+ (get current-attendees event) u1)
    }))
    (ok true)))

(define-public (confirm-attendance (event-id uint))
  (let ((attendee-key {event-id: event-id, attendee: tx-sender})
        (attendee-data (unwrap! (map-get? event-attendees attendee-key) ERR-NOT-FOUND))
        (event (unwrap! (map-get? community-events event-id) ERR-NOT-FOUND)))
    (asserts! (>= burn-block-height (get event-date event)) ERR-INVALID-INPUT) ;; Event must have started
    (asserts! (not (get attendance-confirmed attendee-data)) ERR-ALREADY-EXISTS)
    (map-set event-attendees attendee-key (merge attendee-data {
      attendance-confirmed: true,
      cultural-learning-points: (var-get cultural-points-rate)
    }))
    (ok true)))

;; Public Functions - Mentor System

(define-public (register-mentor (languages (list 5 (string-ascii 20)))
                               (cultural-backgrounds (list 3 (string-ascii 30)))
                               (experience-years uint)
                               (specializations (list 5 (string-ascii 30)))
                               (max-mentees uint)
                               (availability (list 7 bool)))
  (let ((existing-mentor (map-get? mentors tx-sender)))
    (asserts! (is-none existing-mentor) ERR-ALREADY-EXISTS)
    (asserts! (>= experience-years u1) ERR-INVALID-INPUT)
    (asserts! (and (> max-mentees u0) (<= max-mentees u10)) ERR-INVALID-INPUT)
    (ok (map-set mentors tx-sender {
      languages: languages,
      cultural-backgrounds: cultural-backgrounds,
      experience-years: experience-years,
      specializations: specializations,
      max-mentees: max-mentees,
      current-mentees: u0,
      total-sessions: u0,
      rating: u0,
      availability: availability,
      verified: false,
      created-at: burn-block-height
    }))))

(define-public (request-mentor (mentor principal)
                              (language (string-ascii 20))
                              (cultural-focus (string-ascii 30))
                              (goals (string-ascii 200)))
  (let ((mentor-data (unwrap! (map-get? mentors mentor) ERR-NOT-FOUND))
        (mentorship-id (var-get next-mentorship-id)))
    (asserts! (< (get current-mentees mentor-data) (get max-mentees mentor-data)) ERR-PROGRAM-FULL)
    (map-set mentorship-relationships mentorship-id {
      mentor: mentor,
      mentee: tx-sender,
      language: language,
      cultural-focus: cultural-focus,
      start-date: burn-block-height,
      status: "pending",
      sessions-completed: u0,
      mentee-progress: u0,
      last-interaction: burn-block-height,
      goals: goals
    })
    (var-set next-mentorship-id (+ mentorship-id u1))
    (ok mentorship-id)))

(define-public (accept-mentorship (mentorship-id uint))
  (let ((mentorship (unwrap! (map-get? mentorship-relationships mentorship-id) ERR-NOT-FOUND))
        (mentor-data (unwrap! (map-get? mentors tx-sender) ERR-NOT-FOUND)))
    (asserts! (is-eq (get mentor mentorship) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status mentorship) "pending") ERR-INVALID-STATUS)
    (map-set mentorship-relationships mentorship-id (merge mentorship {
      status: "active",
      last-interaction: burn-block-height
    }))
    (map-set mentors tx-sender (merge mentor-data {
      current-mentees: (+ (get current-mentees mentor-data) u1)
    }))
    (ok true)))

(define-public (provide-mentor-feedback (mentorship-id uint) (progress uint))
  (let ((mentorship (unwrap! (map-get? mentorship-relationships mentorship-id) ERR-NOT-FOUND)))
    (asserts! (is-eq (get mentor mentorship) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status mentorship) "active") ERR-INVALID-STATUS)
    (asserts! (<= progress u100) ERR-INVALID-INPUT)
    (map-set mentorship-relationships mentorship-id (merge mentorship {
      mentee-progress: progress,
      last-interaction: burn-block-height,
      sessions-completed: (+ (get sessions-completed mentorship) u1)
    }))
    (ok true)))

;; Public Functions - Cultural Assessments

(define-public (conduct-assessment (user principal)
                                  (assessment-type (string-ascii 30))
                                  (culture (string-ascii 30))
                                  (language (string-ascii 20))
                                  (score uint)
                                  (competency-level (string-ascii 20))
                                  (areas-improvement (list 5 (string-ascii 30))))
  (let ((assessment-id (var-get next-assessment-id)))
    (asserts! (and (>= score u0) (<= score u100)) ERR-INVALID-INPUT)
    (map-set cultural-assessments assessment-id {
      user: user,
      assessment-type: assessment-type,
      culture: culture,
      language: language,
      score: score,
      competency-level: competency-level,
      areas-improvement: areas-improvement,
      assessor: tx-sender,
      completed-at: burn-block-height,
      valid-until: (+ burn-block-height u52560) ;; Valid for ~1 year
    })
    (var-set next-assessment-id (+ assessment-id u1))
    (ok assessment-id)))

;; Read-only Functions

(define-read-only (get-cultural-program (program-id uint))
  (map-get? cultural-programs program-id))

(define-read-only (get-program-participant (program-id uint) (participant principal))
  (map-get? program-participants {program-id: program-id, participant: participant}))

(define-read-only (get-community-event (event-id uint))
  (map-get? community-events event-id))

(define-read-only (get-event-attendee (event-id uint) (attendee principal))
  (map-get? event-attendees {event-id: event-id, attendee: attendee}))

(define-read-only (get-mentor (mentor principal))
  (map-get? mentors mentor))

(define-read-only (get-mentorship (mentorship-id uint))
  (map-get? mentorship-relationships mentorship-id))

(define-read-only (get-cultural-assessment (assessment-id uint))
  (map-get? cultural-assessments assessment-id))

(define-read-only (get-immersive-experience (experience-id uint))
  (map-get? immersive-experiences experience-id))

(define-read-only (get-total-programs)
  (ok (var-get total-cultural-programs)))

(define-read-only (get-total-events)
  (ok (var-get total-community-events)))

;; Private Functions

(define-private (calculate-cultural-compatibility (user-culture (string-ascii 30)) (target-culture (string-ascii 30)))
  (if (is-eq user-culture target-culture)
    u5 ;; Perfect match
    u3)) ;; Basic compatibility

(define-private (validate-cultural-prerequisite (user principal) (required-level (string-ascii 20)))
  ;; Simplified validation - in full implementation would check user's assessment history
  true)
