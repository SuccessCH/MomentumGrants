;; MomentumGrants - Quadratic Funding Protocol for Community Impact
;; A decentralized grants system enabling democratic funding allocation on Stacks

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-round-inactive (err u104))
(define-constant err-round-ended (err u105))
(define-constant err-duplicate-contribution (err u106))
(define-constant err-unauthorized (err u107))

;; Data Variables
(define-data-var round-counter uint u0)
(define-data-var platform-fee-bps uint u200) ;; 2% (in basis points)

;; Data Maps
(define-map funding-rounds
  uint
  {
    round-title: (string-ascii 50),
    round-description: (string-ascii 500),
    coordinator: principal,
    matching-pool: uint,
    total-contributions: uint,
    start-block: uint,
    end-block: uint,
    is-open: bool,
    is-completed: bool
  }
)

(define-map grant-applications
  { round-id: uint, application-id: uint }
  {
    applicant: principal,
    project-title: (string-ascii 50),
    project-description: (string-ascii 500),
    contributions-received: uint,
    backer-count: uint,
    is-open: bool
  }
)

(define-map application-counter
  uint
  uint
)

(define-map contribution-records
  { round-id: uint, application-id: uint, backer: principal }
  {
    contribution-amount: uint,
    contribution-block: uint
  }
)

(define-map application-backers
  { round-id: uint, application-id: uint }
  (list 1000 principal)
)

;; Read-only functions
(define-read-only (get-funding-round (round-id uint))
  (map-get? funding-rounds round-id)
)

(define-read-only (get-grant-application (round-id uint) (application-id uint))
  (map-get? grant-applications { round-id: round-id, application-id: application-id })
)

(define-read-only (get-contribution-record (round-id uint) (application-id uint) (backer principal))
  (map-get? contribution-records { round-id: round-id, application-id: application-id, backer: backer })
)

(define-read-only (get-round-counter)
  (var-get round-counter)
)

(define-read-only (get-application-count (round-id uint))
  (default-to u0 (map-get? application-counter round-id))
)

;; Helper function for square root using lookup table approach
;; This calculates sqrt for common backer count values
(define-read-only (calculate-sqrt (n uint))
  (if (<= n u1)
    n
    (if (<= n u4)
      u2
      (if (<= n u9)
        u3
        (if (<= n u16)
          u4
          (if (<= n u25)
            u5
            (if (<= n u36)
              u6
              (if (<= n u49)
                u7
                (if (<= n u64)
                  u8
                  (if (<= n u81)
                    u9
                    (if (<= n u100)
                      u10
                      (if (<= n u144)
                        u12
                        (if (<= n u196)
                          u14
                          (if (<= n u256)
                            u16
                            (if (<= n u400)
                              u20
                              (if (<= n u625)
                                u25
                                (if (<= n u900)
                                  u30
                                  (if (<= n u1600)
                                    u40
                                    (if (<= n u2500)
                                      u50
                                      (if (<= n u10000)
                                        u100
                                        (if (<= n u40000)
                                          u200
                                          (if (<= n u90000)
                                            u300
                                            (if (<= n u160000)
                                              u400
                                              (if (<= n u1000000)
                                                u1000
                                                u1000
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

;; Calculate matching funds for an application using quadratic formula
(define-read-only (calculate-matching-amount (round-id uint) (application-id uint))
  (let
    (
      (round-data (unwrap! (get-funding-round round-id) u0))
      (application-data (unwrap! (get-grant-application round-id application-id) u0))
      (pool-balance (get matching-pool round-data))
      (backer-total (get backer-count application-data))
    )
    ;; Quadratic funding formula: sqrt(backer-count) * base-amount
    ;; In production, calculate sum of sqrt of individual contributions
    (if (> backer-total u0)
      (* (calculate-sqrt backer-total) u1000000) ;; 1 STX per sqrt of backers
      u0
    )
  )
)

;; Public functions

;; Initialize a new funding round
(define-public (create-funding-round 
  (round-title (string-ascii 50))
  (round-description (string-ascii 500))
  (duration-blocks uint))
  (let
    (
      (new-round-id (+ (var-get round-counter) u1))
      (start-block stacks-block-height)
      (end-block (+ stacks-block-height duration-blocks))
    )
    (map-set funding-rounds new-round-id {
      round-title: round-title,
      round-description: round-description,
      coordinator: tx-sender,
      matching-pool: u0,
      total-contributions: u0,
      start-block: start-block,
      end-block: end-block,
      is-open: true,
      is-completed: false
    })
    (var-set round-counter new-round-id)
    (map-set application-counter new-round-id u0)
    (ok new-round-id)
  )
)

;; Contribute to matching pool
(define-public (fund-matching-pool (round-id uint) (amount uint))
  (let
    (
      (round-data (unwrap! (get-funding-round round-id) err-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set funding-rounds round-id
      (merge round-data { matching-pool: (+ (get matching-pool round-data) amount) })
    )
    (ok true)
  )
)

;; Submit a grant application to a funding round
(define-public (submit-application
  (round-id uint)
  (project-title (string-ascii 50))
  (project-description (string-ascii 500)))
  (let
    (
      (round-data (unwrap! (get-funding-round round-id) err-not-found))
      (current-application-count (get-application-count round-id))
      (new-application-id (+ current-application-count u1))
    )
    (asserts! (get is-open round-data) err-round-inactive)
    (asserts! (< stacks-block-height (get end-block round-data)) err-round-ended)
    
    (map-set grant-applications 
      { round-id: round-id, application-id: new-application-id }
      {
        applicant: tx-sender,
        project-title: project-title,
        project-description: project-description,
        contributions-received: u0,
        backer-count: u0,
        is-open: true
      }
    )
    (map-set application-counter round-id new-application-id)
    (ok new-application-id)
  )
)

;; Make contribution to a grant application
(define-public (contribute-to-grant (round-id uint) (application-id uint) (amount uint))
  (let
    (
      (round-data (unwrap! (get-funding-round round-id) err-not-found))
      (application-data (unwrap! (get-grant-application round-id application-id) err-not-found))
      (existing-contribution (get-contribution-record round-id application-id tx-sender))
    )
    (asserts! (get is-open round-data) err-round-inactive)
    (asserts! (>= stacks-block-height (get start-block round-data)) err-round-inactive)
    (asserts! (< stacks-block-height (get end-block round-data)) err-round-ended)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (is-none existing-contribution) err-duplicate-contribution)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Record contribution
    (map-set contribution-records
      { round-id: round-id, application-id: application-id, backer: tx-sender }
      { contribution-amount: amount, contribution-block: stacks-block-height }
    )
    
    ;; Update application stats
    (map-set grant-applications
      { round-id: round-id, application-id: application-id }
      (merge application-data {
        contributions-received: (+ (get contributions-received application-data) amount),
        backer-count: (+ (get backer-count application-data) u1)
      })
    )
    
    ;; Update round stats
    (map-set funding-rounds round-id
      (merge round-data {
        total-contributions: (+ (get total-contributions round-data) amount)
      })
    )
    
    (ok true)
  )
)

;; Finalize funding round and enable payouts
(define-public (finalize-round (round-id uint))
  (let
    (
      (round-data (unwrap! (get-funding-round round-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get coordinator round-data)) err-unauthorized)
    (asserts! (>= stacks-block-height (get end-block round-data)) err-round-inactive)
    (asserts! (not (get is-completed round-data)) err-already-exists)
    
    (map-set funding-rounds round-id
      (merge round-data { is-completed: true, is-open: false })
    )
    (ok true)
  )
)

;; Claim grant funds (for applicants after round finalizes)
(define-public (claim-grant (round-id uint) (application-id uint))
  (let
    (
      (round-data (unwrap! (get-funding-round round-id) err-not-found))
      (application-data (unwrap! (get-grant-application round-id application-id) err-not-found))
      (matching-amount (calculate-matching-amount round-id application-id))
      (total-payout (+ (get contributions-received application-data) matching-amount))
    )
    (asserts! (is-eq tx-sender (get applicant application-data)) err-unauthorized)
    (asserts! (get is-completed round-data) err-round-inactive)
    
    ;; Transfer funds from contract to applicant
    (try! (as-contract (stx-transfer? total-payout tx-sender (get applicant application-data))))
    
    ;; Mark application as finalized
    (map-set grant-applications
      { round-id: round-id, application-id: application-id }
      (merge application-data { is-open: false })
    )
    
    (ok total-payout)
  )
)

;; Admin function to modify platform fee
(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-amount) ;; Max 10%
    (var-set platform-fee-bps new-fee)
    (ok true)
  )
)