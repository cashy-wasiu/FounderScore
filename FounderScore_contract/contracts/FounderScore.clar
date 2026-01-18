;; title: FounderScore
;; version: 1.0.0
;; summary: Founder reputation tracking system for the Stacks ecosystem
;; description: Tracks venture success rates, capital deployment efficiency,
;;              and ecosystem contribution with historical scorecard mechanics

;; ============================================
;; CONSTANTS
;; ============================================

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-FOUNDER-NOT-FOUND (err u101))
(define-constant ERR-FOUNDER-ALREADY-EXISTS (err u102))
(define-constant ERR-VENTURE-NOT-FOUND (err u103))
(define-constant ERR-VENTURE-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-SCORE (err u105))
(define-constant ERR-INVALID-AMOUNT (err u106))
(define-constant ERR-VENTURE-ALREADY-FINALIZED (err u107))
(define-constant ERR-NOT-EVALUATOR (err u108))
(define-constant ERR-SELF-EVALUATION (err u109))

;; Score weights (out of 100)
(define-constant WEIGHT-SUCCESS-RATE u40)
(define-constant WEIGHT-CAPITAL-EFFICIENCY u35)
(define-constant WEIGHT-ECOSYSTEM-CONTRIBUTION u25)

;; Maximum score value
(define-constant MAX-SCORE u100)

;; Venture status values
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-SUCCESSFUL u2)
(define-constant STATUS-FAILED u3)

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Global counters
(define-data-var total-founders uint u0)
(define-data-var total-ventures uint u0)
(define-data-var next-venture-id uint u1)

;; ============================================
;; DATA MAPS
;; ============================================

;; Founder profile storage
(define-map founders
    principal
    {
        name: (string-ascii 64),
        registered-at: uint,
        total-ventures: uint,
        successful-ventures: uint,
        failed-ventures: uint,
        total-capital-raised: uint,
        total-capital-deployed: uint,
        ecosystem-score: uint,
        is-active: bool
    }
)

;; Venture tracking
(define-map ventures
    uint
    {
        founder: principal,
        name: (string-ascii 64),
        capital-raised: uint,
        capital-deployed: uint,
        status: uint,
        created-at: uint,
        finalized-at: uint,
        success-metrics: uint
    }
)

;; Founder to venture IDs mapping (tracks venture count per founder for iteration)
(define-map founder-venture-count
    principal
    uint
)

;; Historical scorecards - tracks score snapshots over time
(define-map scorecards
    { founder: principal, snapshot-block: uint }
    {
        success-rate-score: uint,
        capital-efficiency-score: uint,
        ecosystem-score: uint,
        total-weighted-score: uint,
        ventures-at-snapshot: uint
    }
)

;; Latest scorecard block for each founder
(define-map latest-scorecard-block
    principal
    uint
)

;; Authorized evaluators for ecosystem contributions
(define-map evaluators
    principal
    bool
)

;; Ecosystem contribution records
(define-map ecosystem-contributions
    { founder: principal, contribution-id: uint }
    {
        description: (string-ascii 128),
        score: uint,
        evaluated-by: principal,
        recorded-at: uint
    }
)

;; Contribution counter per founder
(define-map founder-contribution-count
    principal
    uint
)

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if caller is an authorized evaluator
(define-private (is-evaluator (caller principal))
    (default-to false (map-get? evaluators caller))
)

;; Calculate success rate score (0-100)
(define-private (calculate-success-rate (successful uint) (total uint))
    (if (is-eq total u0)
        u50  ;; Default score for new founders
        (/ (* successful u100) total)
    )
)

;; Calculate capital efficiency score (0-100)
(define-private (calculate-capital-efficiency (deployed uint) (raised uint))
    (if (is-eq raised u0)
        u50  ;; Default score
        (if (>= deployed raised)
            u100  ;; Perfect deployment
            (/ (* deployed u100) raised)
        )
    )
)

;; Calculate weighted total score
(define-private (calculate-weighted-score (success-score uint) (efficiency-score uint) (eco-score uint))
    (/ (+ (+ (* success-score WEIGHT-SUCCESS-RATE)
             (* efficiency-score WEIGHT-CAPITAL-EFFICIENCY))
          (* eco-score WEIGHT-ECOSYSTEM-CONTRIBUTION))
       u100)
)

;; ============================================
;; PUBLIC FUNCTIONS - ADMIN
;; ============================================

;; Add an authorized evaluator
(define-public (add-evaluator (evaluator principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (ok (map-set evaluators evaluator true))
    )
)

;; Remove an authorized evaluator
(define-public (remove-evaluator (evaluator principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (ok (map-delete evaluators evaluator))
    )
)

;; ============================================
;; PUBLIC FUNCTIONS - FOUNDER MANAGEMENT
;; ============================================

;; Register a new founder
(define-public (register-founder (name (string-ascii 64)))
    (let
        (
            (founder tx-sender)
        )
        (asserts! (is-none (map-get? founders founder)) ERR-FOUNDER-ALREADY-EXISTS)
        (map-set founders founder {
            name: name,
            registered-at: stacks-block-height,
            total-ventures: u0,
            successful-ventures: u0,
            failed-ventures: u0,
            total-capital-raised: u0,
            total-capital-deployed: u0,
            ecosystem-score: u50,  ;; Start with neutral score
            is-active: true
        })
        (map-set founder-venture-count founder u0)
        (map-set founder-contribution-count founder u0)
        (var-set total-founders (+ (var-get total-founders) u1))
        (ok true)
    )
)

;; Update founder name
(define-public (update-founder-name (new-name (string-ascii 64)))
    (let
        (
            (founder tx-sender)
            (founder-data (unwrap! (map-get? founders founder) ERR-FOUNDER-NOT-FOUND))
        )
        (ok (map-set founders founder (merge founder-data { name: new-name })))
    )
)

;; Deactivate founder profile
(define-public (deactivate-founder)
    (let
        (
            (founder tx-sender)
            (founder-data (unwrap! (map-get? founders founder) ERR-FOUNDER-NOT-FOUND))
        )
        (ok (map-set founders founder (merge founder-data { is-active: false })))
    )
)

;; ============================================
;; PUBLIC FUNCTIONS - VENTURE MANAGEMENT
;; ============================================

;; Create a new venture
(define-public (create-venture (name (string-ascii 64)) (capital-raised uint))
    (let
        (
            (founder tx-sender)
            (founder-data (unwrap! (map-get? founders founder) ERR-FOUNDER-NOT-FOUND))
            (venture-id (var-get next-venture-id))
            (current-venture-count (default-to u0 (map-get? founder-venture-count founder)))
        )
        (asserts! (> capital-raised u0) ERR-INVALID-AMOUNT)

        ;; Create venture record
        (map-set ventures venture-id {
            founder: founder,
            name: name,
            capital-raised: capital-raised,
            capital-deployed: u0,
            status: STATUS-ACTIVE,
            created-at: stacks-block-height,
            finalized-at: u0,
            success-metrics: u0
        })

        ;; Update founder data
        (map-set founders founder (merge founder-data {
            total-ventures: (+ (get total-ventures founder-data) u1),
            total-capital-raised: (+ (get total-capital-raised founder-data) capital-raised)
        }))

        ;; Update counters
        (map-set founder-venture-count founder (+ current-venture-count u1))
        (var-set next-venture-id (+ venture-id u1))
        (var-set total-ventures (+ (var-get total-ventures) u1))

        (ok venture-id)
    )
)

;; Record capital deployment for a venture
(define-public (deploy-capital (venture-id uint) (amount uint))
    (let
        (
            (venture-data (unwrap! (map-get? ventures venture-id) ERR-VENTURE-NOT-FOUND))
            (founder tx-sender)
            (founder-data (unwrap! (map-get? founders founder) ERR-FOUNDER-NOT-FOUND))
        )
        (asserts! (is-eq (get founder venture-data) founder) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status venture-data) STATUS-ACTIVE) ERR-VENTURE-ALREADY-FINALIZED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Update venture
        (map-set ventures venture-id (merge venture-data {
            capital-deployed: (+ (get capital-deployed venture-data) amount)
        }))

        ;; Update founder totals
        (map-set founders founder (merge founder-data {
            total-capital-deployed: (+ (get total-capital-deployed founder-data) amount)
        }))

        (ok true)
    )
)

;; Mark venture as successful
(define-public (finalize-venture-success (venture-id uint) (success-metrics uint))
    (let
        (
            (venture-data (unwrap! (map-get? ventures venture-id) ERR-VENTURE-NOT-FOUND))
            (founder tx-sender)
            (founder-data (unwrap! (map-get? founders founder) ERR-FOUNDER-NOT-FOUND))
        )
        (asserts! (is-eq (get founder venture-data) founder) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status venture-data) STATUS-ACTIVE) ERR-VENTURE-ALREADY-FINALIZED)

        ;; Update venture
        (map-set ventures venture-id (merge venture-data {
            status: STATUS-SUCCESSFUL,
            finalized-at: stacks-block-height,
            success-metrics: success-metrics
        }))

        ;; Update founder success count
        (map-set founders founder (merge founder-data {
            successful-ventures: (+ (get successful-ventures founder-data) u1)
        }))

        (ok true)
    )
)

;; Mark venture as failed
(define-public (finalize-venture-failure (venture-id uint))
    (let
        (
            (venture-data (unwrap! (map-get? ventures venture-id) ERR-VENTURE-NOT-FOUND))
            (founder tx-sender)
            (founder-data (unwrap! (map-get? founders founder) ERR-FOUNDER-NOT-FOUND))
        )
        (asserts! (is-eq (get founder venture-data) founder) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status venture-data) STATUS-ACTIVE) ERR-VENTURE-ALREADY-FINALIZED)

        ;; Update venture
        (map-set ventures venture-id (merge venture-data {
            status: STATUS-FAILED,
            finalized-at: stacks-block-height
        }))

        ;; Update founder failure count
        (map-set founders founder (merge founder-data {
            failed-ventures: (+ (get failed-ventures founder-data) u1)
        }))

        (ok true)
    )
)

;; ============================================
;; PUBLIC FUNCTIONS - ECOSYSTEM CONTRIBUTION
;; ============================================

;; Record an ecosystem contribution (evaluator only)
(define-public (record-ecosystem-contribution
    (founder principal)
    (description (string-ascii 128))
    (score uint))
    (let
        (
            (evaluator tx-sender)
            (founder-data (unwrap! (map-get? founders founder) ERR-FOUNDER-NOT-FOUND))
            (contribution-count (default-to u0 (map-get? founder-contribution-count founder)))
            (current-eco-score (get ecosystem-score founder-data))
        )
        (asserts! (or (is-evaluator evaluator) (is-contract-owner)) ERR-NOT-EVALUATOR)
        (asserts! (not (is-eq evaluator founder)) ERR-SELF-EVALUATION)
        (asserts! (<= score MAX-SCORE) ERR-INVALID-SCORE)

        ;; Record contribution
        (map-set ecosystem-contributions
            { founder: founder, contribution-id: contribution-count }
            {
                description: description,
                score: score,
                evaluated-by: evaluator,
                recorded-at: stacks-block-height
            }
        )

        ;; Update contribution count
        (map-set founder-contribution-count founder (+ contribution-count u1))

        ;; Update ecosystem score (rolling average with new contribution)
        (let
            (
                (new-eco-score (/ (+ current-eco-score score) u2))
            )
            (map-set founders founder (merge founder-data {
                ecosystem-score: new-eco-score
            }))
        )

        (ok true)
    )
)

;; ============================================
;; PUBLIC FUNCTIONS - SCORECARD
;; ============================================

;; Create a scorecard snapshot for a founder
(define-public (create-scorecard (founder principal))
    (let
        (
            (founder-data (unwrap! (map-get? founders founder) ERR-FOUNDER-NOT-FOUND))
            (total-v (get total-ventures founder-data))
            (successful-v (get successful-ventures founder-data))
            (capital-raised (get total-capital-raised founder-data))
            (capital-deployed (get total-capital-deployed founder-data))
            (eco-score (get ecosystem-score founder-data))
            (success-score (calculate-success-rate successful-v total-v))
            (efficiency-score (calculate-capital-efficiency capital-deployed capital-raised))
            (weighted-score (calculate-weighted-score success-score efficiency-score eco-score))
        )
        ;; Store scorecard
        (map-set scorecards
            { founder: founder, snapshot-block: stacks-block-height }
            {
                success-rate-score: success-score,
                capital-efficiency-score: efficiency-score,
                ecosystem-score: eco-score,
                total-weighted-score: weighted-score,
                ventures-at-snapshot: total-v
            }
        )

        ;; Update latest scorecard block
        (map-set latest-scorecard-block founder stacks-block-height)

        (ok weighted-score)
    )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get founder profile
(define-read-only (get-founder (founder principal))
    (map-get? founders founder)
)

;; Get venture details
(define-read-only (get-venture (venture-id uint))
    (map-get? ventures venture-id)
)

;; Get founder's current calculated score
(define-read-only (get-founder-score (founder principal))
    (match (map-get? founders founder)
        founder-data
        (let
            (
                (total-v (get total-ventures founder-data))
                (successful-v (get successful-ventures founder-data))
                (capital-raised (get total-capital-raised founder-data))
                (capital-deployed (get total-capital-deployed founder-data))
                (eco-score (get ecosystem-score founder-data))
                (success-score (calculate-success-rate successful-v total-v))
                (efficiency-score (calculate-capital-efficiency capital-deployed capital-raised))
            )
            (ok {
                success-rate-score: success-score,
                capital-efficiency-score: efficiency-score,
                ecosystem-score: eco-score,
                total-weighted-score: (calculate-weighted-score success-score efficiency-score eco-score)
            })
        )
        ERR-FOUNDER-NOT-FOUND
    )
)

;; Get historical scorecard
(define-read-only (get-scorecard (founder principal) (snapshot-block uint))
    (map-get? scorecards { founder: founder, snapshot-block: snapshot-block })
)

;; Get latest scorecard block for a founder
(define-read-only (get-latest-scorecard-block (founder principal))
    (map-get? latest-scorecard-block founder)
)

;; Get ecosystem contribution
(define-read-only (get-ecosystem-contribution (founder principal) (contribution-id uint))
    (map-get? ecosystem-contributions { founder: founder, contribution-id: contribution-id })
)

;; Get founder's contribution count
(define-read-only (get-founder-contribution-count (founder principal))
    (default-to u0 (map-get? founder-contribution-count founder))
)

;; Get founder's venture count
(define-read-only (get-founder-venture-count (founder principal))
    (default-to u0 (map-get? founder-venture-count founder))
)

;; Check if address is an evaluator
(define-read-only (is-authorized-evaluator (address principal))
    (default-to false (map-get? evaluators address))
)

;; Get global statistics
(define-read-only (get-global-stats)
    {
        total-founders: (var-get total-founders),
        total-ventures: (var-get total-ventures),
        next-venture-id: (var-get next-venture-id)
    }
)

;; Get contract owner
(define-read-only (get-contract-owner)
    CONTRACT-OWNER
)

;; Check if founder exists and is active
(define-read-only (is-founder-active (founder principal))
    (match (map-get? founders founder)
        founder-data (get is-active founder-data)
        false
    )
)

;; Get venture status as string equivalent
(define-read-only (get-venture-status-name (status uint))
    (if (is-eq status STATUS-ACTIVE)
        "active"
        (if (is-eq status STATUS-SUCCESSFUL)
            "successful"
            (if (is-eq status STATUS-FAILED)
                "failed"
                "unknown"
            )
        )
    )
)
