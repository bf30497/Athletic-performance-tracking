;; Performance Tracker Contract
;; Manages athlete performance tracking, injury history, training progress,
;; and college recruitment visibility for youth sports

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-not-verified (err u105))
(define-constant err-invalid-severity (err u106))
(define-constant err-profile-private (err u107))
(define-constant err-invalid-metric (err u108))
(define-constant err-injury-active (err u109))

;; Sport Types
(define-constant sport-football u1)
(define-constant sport-basketball u2)
(define-constant sport-soccer u3)
(define-constant sport-baseball u4)
(define-constant sport-track u5)

;; Injury Severity Levels
(define-constant severity-minor u1)
(define-constant severity-moderate u2)
(define-constant severity-severe u3)

;; Metric Types
(define-constant metric-speed u1)
(define-constant metric-strength u2)
(define-constant metric-endurance u3)
(define-constant metric-skill u4)

;; Data Variables
(define-data-var athlete-id-nonce uint u0)
(define-data-var performance-id-nonce uint u0)
(define-data-var injury-id-nonce uint u0)
(define-data-var training-id-nonce uint u0)
(define-data-var recruiter-id-nonce uint u0)

;; Athlete Profile Data Structure
(define-map athlete-profiles
  { athlete-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    sport: uint,
    position: (string-ascii 50),
    birth-year: uint,
    verified: bool,
    profile-visible: bool,
    total-performances: uint,
    active-injuries: uint,
    registration-height: uint
  }
)

;; Performance Metrics Data Structure
(define-map performance-records
  { performance-id: uint }
  {
    athlete-id: uint,
    metric-type: uint,
    value: uint,
    unit-hash: (buff 32),
    verified-by: principal,
    recorded-height: uint,
    notes-hash: (buff 32)
  }
)

;; Injury History Data Structure
(define-map injury-records
  { injury-id: uint }
  {
    athlete-id: uint,
    injury-type-hash: (buff 32),
    severity: uint,
    injury-date: uint,
    recovery-date: uint,
    cleared: bool,
    recorded-by: principal,
    notes-hash: (buff 32)
  }
)

;; Training Session Data Structure
(define-map training-sessions
  { training-id: uint }
  {
    athlete-id: uint,
    session-type-hash: (buff 32),
    duration: uint,
    intensity: uint,
    session-date: uint,
    recorded-height: uint,
    coach: principal
  }
)

;; Recruiter Data Structure
(define-map recruiters
  { recruiter-id: uint }
  {
    owner: principal,
    school: (string-ascii 100),
    verified: bool,
    active: bool,
    total-interests: uint,
    registration-height: uint
  }
)

;; Recruitment Interest Tracking
(define-map recruitment-interests
  { recruiter-id: uint, athlete-id: uint }
  {
    expressed: bool,
    interest-height: uint,
    athlete-response: bool,
    response-height: uint
  }
)

;; Athlete lookup by principal
(define-map athlete-principals
  { owner: principal }
  { athlete-id: uint }
)

;; Recruiter lookup by principal
(define-map recruiter-principals
  { owner: principal }
  { recruiter-id: uint }
)

;; Coach verification
(define-map verified-coaches
  { coach: principal }
  { authorized: bool }
)

;; Admin list
(define-map admins
  { admin: principal }
  { authorized: bool }
)

;; Initialize contract owner as admin and verified coach
(map-set admins { admin: contract-owner } { authorized: true })
(map-set verified-coaches { coach: contract-owner } { authorized: true })

;; Read-only functions

(define-read-only (get-athlete-profile (athlete-id uint))
  (map-get? athlete-profiles { athlete-id: athlete-id })
)

(define-read-only (get-athlete-by-principal (owner principal))
  (match (map-get? athlete-principals { owner: owner })
    athlete-data (map-get? athlete-profiles { athlete-id: (get athlete-id athlete-data) })
    none
  )
)

(define-read-only (get-performance-record (performance-id uint))
  (map-get? performance-records { performance-id: performance-id })
)

(define-read-only (get-injury-record (injury-id uint))
  (map-get? injury-records { injury-id: injury-id })
)

(define-read-only (get-training-session (training-id uint))
  (map-get? training-sessions { training-id: training-id })
)

(define-read-only (get-recruiter (recruiter-id uint))
  (map-get? recruiters { recruiter-id: recruiter-id })
)

(define-read-only (get-recruitment-interest (recruiter-id uint) (athlete-id uint))
  (map-get? recruitment-interests { recruiter-id: recruiter-id, athlete-id: athlete-id })
)

(define-read-only (is-admin (address principal))
  (default-to false (get authorized (map-get? admins { admin: address })))
)

(define-read-only (is-verified-coach (address principal))
  (default-to false (get authorized (map-get? verified-coaches { coach: address })))
)

(define-read-only (can-view-profile (athlete-id uint) (viewer principal))
  (match (map-get? athlete-profiles { athlete-id: athlete-id })
    athlete
      (or
        (is-eq viewer (get owner athlete))
        (get profile-visible athlete)
        (is-admin viewer)
      )
    false
  )
)

;; Public functions

;; Athlete Management

(define-public (register-athlete (name (string-ascii 100)) (sport uint) (position (string-ascii 50)) (birth-year uint))
  (let
    (
      (new-athlete-id (+ (var-get athlete-id-nonce) u1))
    )
    (asserts! (is-none (map-get? athlete-principals { owner: tx-sender })) err-already-exists)
    (asserts! (and (>= sport sport-football) (<= sport sport-track)) err-invalid-input)
    (asserts! (> birth-year u1990) err-invalid-input)
    (asserts! (<= birth-year u2020) err-invalid-input)
    
    (map-set athlete-profiles
      { athlete-id: new-athlete-id }
      {
        owner: tx-sender,
        name: name,
        sport: sport,
        position: position,
        birth-year: birth-year,
        verified: false,
        profile-visible: true,
        total-performances: u0,
        active-injuries: u0,
        registration-height: block-height
      }
    )
    
    (map-set athlete-principals
      { owner: tx-sender }
      { athlete-id: new-athlete-id }
    )
    
    (var-set athlete-id-nonce new-athlete-id)
    (ok new-athlete-id)
  )
)

(define-public (verify-athlete (athlete-id uint))
  (let
    (
      (athlete (unwrap! (map-get? athlete-profiles { athlete-id: athlete-id }) err-not-found))
    )
    (asserts! (is-admin tx-sender) err-owner-only)
    (asserts! (not (get verified athlete)) err-already-exists)
    
    (map-set athlete-profiles
      { athlete-id: athlete-id }
      (merge athlete { verified: true })
    )
    (ok true)
  )
)

(define-public (set-profile-visibility (athlete-id uint) (visible bool))
  (let
    (
      (athlete (unwrap! (map-get? athlete-profiles { athlete-id: athlete-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner athlete)) err-unauthorized)
    
    (map-set athlete-profiles
      { athlete-id: athlete-id }
      (merge athlete { profile-visible: visible })
    )
    (ok true)
  )
)

(define-public (update-athlete-position (athlete-id uint) (new-position (string-ascii 50)))
  (let
    (
      (athlete (unwrap! (map-get? athlete-profiles { athlete-id: athlete-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner athlete)) err-unauthorized)
    
    (map-set athlete-profiles
      { athlete-id: athlete-id }
      (merge athlete { position: new-position })
    )
    (ok true)
  )
)

;; Performance Recording

(define-public (record-performance (athlete-id uint) (metric-type uint) (value uint) (unit-hash (buff 32)) (notes-hash (buff 32)))
  (let
    (
      (athlete (unwrap! (map-get? athlete-profiles { athlete-id: athlete-id }) err-not-found))
      (new-performance-id (+ (var-get performance-id-nonce) u1))
    )
    (asserts! (is-verified-coach tx-sender) err-not-verified)
    (asserts! (and (>= metric-type metric-speed) (<= metric-type metric-skill)) err-invalid-metric)
    (asserts! (> value u0) err-invalid-input)
    
    (map-set performance-records
      { performance-id: new-performance-id }
      {
        athlete-id: athlete-id,
        metric-type: metric-type,
        value: value,
        unit-hash: unit-hash,
        verified-by: tx-sender,
        recorded-height: block-height,
        notes-hash: notes-hash
      }
    )
    
    (map-set athlete-profiles
      { athlete-id: athlete-id }
      (merge athlete { total-performances: (+ (get total-performances athlete) u1) })
    )
    
    (var-set performance-id-nonce new-performance-id)
    (ok new-performance-id)
  )
)

;; Injury Management

(define-public (record-injury (athlete-id uint) (injury-type-hash (buff 32)) (severity uint) (injury-date uint) (notes-hash (buff 32)))
  (let
    (
      (athlete (unwrap! (map-get? athlete-profiles { athlete-id: athlete-id }) err-not-found))
      (new-injury-id (+ (var-get injury-id-nonce) u1))
    )
    (asserts! (or (is-verified-coach tx-sender) (is-eq tx-sender (get owner athlete))) err-unauthorized)
    (asserts! (and (>= severity severity-minor) (<= severity severity-severe)) err-invalid-severity)
    
    (map-set injury-records
      { injury-id: new-injury-id }
      {
        athlete-id: athlete-id,
        injury-type-hash: injury-type-hash,
        severity: severity,
        injury-date: injury-date,
        recovery-date: u0,
        cleared: false,
        recorded-by: tx-sender,
        notes-hash: notes-hash
      }
    )
    
    (map-set athlete-profiles
      { athlete-id: athlete-id }
      (merge athlete { active-injuries: (+ (get active-injuries athlete) u1) })
    )
    
    (var-set injury-id-nonce new-injury-id)
    (ok new-injury-id)
  )
)

(define-public (clear-injury (injury-id uint) (recovery-date uint))
  (let
    (
      (injury (unwrap! (map-get? injury-records { injury-id: injury-id }) err-not-found))
      (athlete (unwrap! (map-get? athlete-profiles { athlete-id: (get athlete-id injury) }) err-not-found))
    )
    (asserts! (is-verified-coach tx-sender) err-not-verified)
    (asserts! (not (get cleared injury)) err-already-exists)
    (asserts! (> recovery-date (get injury-date injury)) err-invalid-input)
    
    (map-set injury-records
      { injury-id: injury-id }
      (merge injury { cleared: true, recovery-date: recovery-date })
    )
    
    (map-set athlete-profiles
      { athlete-id: (get athlete-id injury) }
      (merge athlete { active-injuries: (- (get active-injuries athlete) u1) })
    )
    
    (ok true)
  )
)

;; Training Management

(define-public (log-training-session (athlete-id uint) (session-type-hash (buff 32)) (duration uint) (intensity uint) (session-date uint))
  (let
    (
      (athlete (unwrap! (map-get? athlete-profiles { athlete-id: athlete-id }) err-not-found))
      (new-training-id (+ (var-get training-id-nonce) u1))
    )
    (asserts! (or (is-verified-coach tx-sender) (is-eq tx-sender (get owner athlete))) err-unauthorized)
    (asserts! (> duration u0) err-invalid-input)
    (asserts! (and (>= intensity u1) (<= intensity u10)) err-invalid-input)
    
    (map-set training-sessions
      { training-id: new-training-id }
      {
        athlete-id: athlete-id,
        session-type-hash: session-type-hash,
        duration: duration,
        intensity: intensity,
        session-date: session-date,
        recorded-height: block-height,
        coach: tx-sender
      }
    )
    
    (var-set training-id-nonce new-training-id)
    (ok new-training-id)
  )
)

;; Recruiter Management

(define-public (register-recruiter (school (string-ascii 100)))
  (let
    (
      (new-recruiter-id (+ (var-get recruiter-id-nonce) u1))
    )
    (asserts! (is-none (map-get? recruiter-principals { owner: tx-sender })) err-already-exists)
    
    (map-set recruiters
      { recruiter-id: new-recruiter-id }
      {
        owner: tx-sender,
        school: school,
        verified: false,
        active: false,
        total-interests: u0,
        registration-height: block-height
      }
    )
    
    (map-set recruiter-principals
      { owner: tx-sender }
      { recruiter-id: new-recruiter-id }
    )
    
    (var-set recruiter-id-nonce new-recruiter-id)
    (ok new-recruiter-id)
  )
)

(define-public (verify-recruiter (recruiter-id uint))
  (let
    (
      (recruiter (unwrap! (map-get? recruiters { recruiter-id: recruiter-id }) err-not-found))
    )
    (asserts! (is-admin tx-sender) err-owner-only)
    (asserts! (not (get verified recruiter)) err-already-exists)
    
    (map-set recruiters
      { recruiter-id: recruiter-id }
      (merge recruiter { verified: true, active: true })
    )
    (ok true)
  )
)

(define-public (express-interest (athlete-id uint) (recruiter-id uint))
  (let
    (
      (athlete (unwrap! (map-get? athlete-profiles { athlete-id: athlete-id }) err-not-found))
      (recruiter (unwrap! (map-get? recruiters { recruiter-id: recruiter-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner recruiter)) err-unauthorized)
    (asserts! (get verified recruiter) err-not-verified)
    (asserts! (get active recruiter) err-not-verified)
    (asserts! (get profile-visible athlete) err-profile-private)
    
    (map-set recruitment-interests
      { recruiter-id: recruiter-id, athlete-id: athlete-id }
      {
        expressed: true,
        interest-height: block-height,
        athlete-response: false,
        response-height: u0
      }
    )
    
    (map-set recruiters
      { recruiter-id: recruiter-id }
      (merge recruiter { total-interests: (+ (get total-interests recruiter) u1) })
    )
    
    (ok true)
  )
)

(define-public (respond-to-interest (recruiter-id uint) (athlete-id uint) (response bool))
  (let
    (
      (athlete (unwrap! (map-get? athlete-profiles { athlete-id: athlete-id }) err-not-found))
      (interest (unwrap! (map-get? recruitment-interests { recruiter-id: recruiter-id, athlete-id: athlete-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner athlete)) err-unauthorized)
    (asserts! (get expressed interest) err-not-found)
    
    (map-set recruitment-interests
      { recruiter-id: recruiter-id, athlete-id: athlete-id }
      (merge interest { athlete-response: response, response-height: block-height })
    )
    
    (ok true)
  )
)

;; Admin functions

(define-public (add-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set admins { admin: new-admin } { authorized: true }))
  )
)

(define-public (remove-admin (admin-to-remove principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (is-eq admin-to-remove contract-owner)) err-unauthorized)
    (ok (map-set admins { admin: admin-to-remove } { authorized: false }))
  )
)

(define-public (add-verified-coach (coach principal))
  (begin
    (asserts! (is-admin tx-sender) err-owner-only)
    (ok (map-set verified-coaches { coach: coach } { authorized: true }))
  )
)

(define-public (remove-verified-coach (coach principal))
  (begin
    (asserts! (is-admin tx-sender) err-owner-only)
    (ok (map-set verified-coaches { coach: coach } { authorized: false }))
  )
)


;; title: performance-tracker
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

