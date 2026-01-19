;; title: BotMetric
;; version: 1.0.0
;; summary: On-chain performance metrics and legitimacy scoring for trading bot addresses
;; description: Provides transparent bot derivative metrics including trade counts, success rates,
;;              volume tracking, and legitimacy scores. Creates a decentralized reputation system
;;              for trading bots on the Stacks blockchain.

;; ============================================
;; Constants
;; ============================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-BOT-NOT-FOUND (err u101))
(define-constant ERR-BOT-ALREADY-REGISTERED (err u102))
(define-constant ERR-INVALID-SCORE (err u103))
(define-constant ERR-INVALID-VOLUME (err u104))
(define-constant ERR-SELF-VOUCH-NOT-ALLOWED (err u105))
(define-constant ERR-ALREADY-VOUCHED (err u106))
(define-constant ERR-BOT-SUSPENDED (err u107))

;; Scoring thresholds
(define-constant MAX-LEGITIMACY-SCORE u100)
(define-constant MIN-LEGITIMACY-SCORE u0)
(define-constant VOUCH-SCORE-BONUS u5)
(define-constant TRADE-SUCCESS-WEIGHT u2)
(define-constant SUSPENSION-THRESHOLD u20)

;; ============================================
;; Data Variables
;; ============================================

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Total registered bots counter
(define-data-var total-bots uint u0)

;; Total vouches issued
(define-data-var total-vouches uint u0)

;; ============================================
;; Data Maps
;; ============================================

;; Main bot metrics storage
(define-map bot-metrics
    principal
    {
        registered-at: uint,
        total-trades: uint,
        successful-trades: uint,
        failed-trades: uint,
        total-volume: uint,
        legitimacy-score: uint,
        vouch-count: uint,
        last-activity: uint,
        is-suspended: bool,
        metadata-uri: (optional (string-utf8 256))
    }
)

;; Track vouches between addresses (voucher -> bot -> vouched)
(define-map vouches
    { voucher: principal, bot: principal }
    { vouched-at: uint }
)

;; Authorized reporters who can submit metrics
(define-map authorized-reporters
    principal
    bool
)

;; ============================================
;; Authorization Functions
;; ============================================

;; Check if caller is contract owner
(define-private (is-owner)
    (is-eq tx-sender (var-get contract-owner))
)

;; Check if caller is authorized reporter
(define-private (is-authorized-reporter)
    (default-to false (map-get? authorized-reporters tx-sender))
)

;; Check if caller can report metrics (owner or authorized reporter)
(define-private (can-report)
    (or (is-owner) (is-authorized-reporter))
)

;; ============================================
;; Admin Functions
;; ============================================

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

;; Add authorized reporter
(define-public (add-reporter (reporter principal))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (map-set authorized-reporters reporter true)
        (ok true)
    )
)

;; Remove authorized reporter
(define-public (remove-reporter (reporter principal))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (map-delete authorized-reporters reporter)
        (ok true)
    )
)

;; ============================================
;; Bot Registration Functions
;; ============================================

;; Register a new bot address
(define-public (register-bot (bot-address principal) (metadata-uri (optional (string-utf8 256))))
    (begin
        (asserts! (can-report) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? bot-metrics bot-address)) ERR-BOT-ALREADY-REGISTERED)

        (map-set bot-metrics bot-address {
            registered-at: stacks-block-height,
            total-trades: u0,
            successful-trades: u0,
            failed-trades: u0,
            total-volume: u0,
            legitimacy-score: u50,  ;; Start with neutral score
            vouch-count: u0,
            last-activity: stacks-block-height,
            is-suspended: false,
            metadata-uri: metadata-uri
        })

        (var-set total-bots (+ (var-get total-bots) u1))
        (ok true)
    )
)

;; Self-registration for bots (starts with lower initial score)
(define-public (self-register (metadata-uri (optional (string-utf8 256))))
    (begin
        (asserts! (is-none (map-get? bot-metrics tx-sender)) ERR-BOT-ALREADY-REGISTERED)

        (map-set bot-metrics tx-sender {
            registered-at: stacks-block-height,
            total-trades: u0,
            successful-trades: u0,
            failed-trades: u0,
            total-volume: u0,
            legitimacy-score: u30,  ;; Lower initial score for self-registration
            vouch-count: u0,
            last-activity: stacks-block-height,
            is-suspended: false,
            metadata-uri: metadata-uri
        })

        (var-set total-bots (+ (var-get total-bots) u1))
        (ok true)
    )
)

;; ============================================
;; Metrics Reporting Functions
;; ============================================

;; Record a successful trade
(define-public (record-successful-trade (bot-address principal) (volume uint))
    (let (
        (bot-data (unwrap! (map-get? bot-metrics bot-address) ERR-BOT-NOT-FOUND))
    )
        (asserts! (can-report) ERR-NOT-AUTHORIZED)
        (asserts! (not (get is-suspended bot-data)) ERR-BOT-SUSPENDED)
        (asserts! (> volume u0) ERR-INVALID-VOLUME)

        (let (
            (new-total (+ (get total-trades bot-data) u1))
            (new-successful (+ (get successful-trades bot-data) u1))
            (new-volume (+ (get total-volume bot-data) volume))
            (new-score (calculate-new-score
                (get legitimacy-score bot-data)
                new-successful
                (get failed-trades bot-data)))
        )
            (map-set bot-metrics bot-address (merge bot-data {
                total-trades: new-total,
                successful-trades: new-successful,
                total-volume: new-volume,
                legitimacy-score: new-score,
                last-activity: stacks-block-height
            }))
            (ok new-score)
        )
    )
)

;; Record a failed trade
(define-public (record-failed-trade (bot-address principal))
    (let (
        (bot-data (unwrap! (map-get? bot-metrics bot-address) ERR-BOT-NOT-FOUND))
    )
        (asserts! (can-report) ERR-NOT-AUTHORIZED)
        (asserts! (not (get is-suspended bot-data)) ERR-BOT-SUSPENDED)

        (let (
            (new-total (+ (get total-trades bot-data) u1))
            (new-failed (+ (get failed-trades bot-data) u1))
            (new-score (calculate-new-score
                (get legitimacy-score bot-data)
                (get successful-trades bot-data)
                new-failed))
            (should-suspend (<= new-score SUSPENSION-THRESHOLD))
        )
            (map-set bot-metrics bot-address (merge bot-data {
                total-trades: new-total,
                failed-trades: new-failed,
                legitimacy-score: new-score,
                last-activity: stacks-block-height,
                is-suspended: should-suspend
            }))
            (ok new-score)
        )
    )
)

;; Batch record trades (for efficiency)
(define-public (batch-record-trades
    (bot-address principal)
    (successful-count uint)
    (failed-count uint)
    (volume uint))
    (let (
        (bot-data (unwrap! (map-get? bot-metrics bot-address) ERR-BOT-NOT-FOUND))
    )
        (asserts! (can-report) ERR-NOT-AUTHORIZED)
        (asserts! (not (get is-suspended bot-data)) ERR-BOT-SUSPENDED)

        (let (
            (new-successful (+ (get successful-trades bot-data) successful-count))
            (new-failed (+ (get failed-trades bot-data) failed-count))
            (new-total (+ (get total-trades bot-data) (+ successful-count failed-count)))
            (new-volume (+ (get total-volume bot-data) volume))
            (new-score (calculate-new-score
                (get legitimacy-score bot-data)
                new-successful
                new-failed))
        )
            (map-set bot-metrics bot-address (merge bot-data {
                total-trades: new-total,
                successful-trades: new-successful,
                failed-trades: new-failed,
                total-volume: new-volume,
                legitimacy-score: new-score,
                last-activity: stacks-block-height
            }))
            (ok new-score)
        )
    )
)

;; ============================================
;; Vouch System Functions
;; ============================================

;; Vouch for a bot's legitimacy
(define-public (vouch-for-bot (bot-address principal))
    (let (
        (bot-data (unwrap! (map-get? bot-metrics bot-address) ERR-BOT-NOT-FOUND))
    )
        (asserts! (not (is-eq tx-sender bot-address)) ERR-SELF-VOUCH-NOT-ALLOWED)
        (asserts! (is-none (map-get? vouches { voucher: tx-sender, bot: bot-address })) ERR-ALREADY-VOUCHED)
        (asserts! (not (get is-suspended bot-data)) ERR-BOT-SUSPENDED)

        ;; Record the vouch
        (map-set vouches
            { voucher: tx-sender, bot: bot-address }
            { vouched-at: stacks-block-height }
        )

        ;; Update bot metrics with vouch bonus
        (let (
            (new-vouch-count (+ (get vouch-count bot-data) u1))
            (remaining-to-max (- MAX-LEGITIMACY-SCORE (get legitimacy-score bot-data)))
            (score-bonus (if (<= VOUCH-SCORE-BONUS remaining-to-max) VOUCH-SCORE-BONUS remaining-to-max))
            (new-score (+ (get legitimacy-score bot-data) score-bonus))
        )
            (map-set bot-metrics bot-address (merge bot-data {
                vouch-count: new-vouch-count,
                legitimacy-score: new-score
            }))

            (var-set total-vouches (+ (var-get total-vouches) u1))
            (ok new-score)
        )
    )
)

;; ============================================
;; Admin Moderation Functions
;; ============================================

;; Manually adjust legitimacy score (admin only)
(define-public (adjust-score (bot-address principal) (new-score uint))
    (let (
        (bot-data (unwrap! (map-get? bot-metrics bot-address) ERR-BOT-NOT-FOUND))
    )
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (asserts! (<= new-score MAX-LEGITIMACY-SCORE) ERR-INVALID-SCORE)

        (map-set bot-metrics bot-address (merge bot-data {
            legitimacy-score: new-score,
            is-suspended: (<= new-score SUSPENSION-THRESHOLD)
        }))
        (ok true)
    )
)

;; Suspend a bot
(define-public (suspend-bot (bot-address principal))
    (let (
        (bot-data (unwrap! (map-get? bot-metrics bot-address) ERR-BOT-NOT-FOUND))
    )
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)

        (map-set bot-metrics bot-address (merge bot-data {
            is-suspended: true
        }))
        (ok true)
    )
)

;; Reinstate a suspended bot
(define-public (reinstate-bot (bot-address principal))
    (let (
        (bot-data (unwrap! (map-get? bot-metrics bot-address) ERR-BOT-NOT-FOUND))
    )
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)

        (map-set bot-metrics bot-address (merge bot-data {
            is-suspended: false
        }))
        (ok true)
    )
)

;; Update bot metadata URI
(define-public (update-metadata-uri (bot-address principal) (new-uri (optional (string-utf8 256))))
    (let (
        (bot-data (unwrap! (map-get? bot-metrics bot-address) ERR-BOT-NOT-FOUND))
    )
        (asserts! (or (is-owner) (is-eq tx-sender bot-address)) ERR-NOT-AUTHORIZED)

        (map-set bot-metrics bot-address (merge bot-data {
            metadata-uri: new-uri
        }))
        (ok true)
    )
)

;; ============================================
;; Read-Only Functions
;; ============================================

;; Get full bot metrics
(define-read-only (get-bot-metrics (bot-address principal))
    (map-get? bot-metrics bot-address)
)

;; Get bot legitimacy score only
(define-read-only (get-legitimacy-score (bot-address principal))
    (match (map-get? bot-metrics bot-address)
        bot-data (some (get legitimacy-score bot-data))
        none
    )
)

;; Get bot success rate as percentage (0-100)
(define-read-only (get-success-rate (bot-address principal))
    (match (map-get? bot-metrics bot-address)
        bot-data
            (if (> (get total-trades bot-data) u0)
                (some (/ (* (get successful-trades bot-data) u100) (get total-trades bot-data)))
                (some u0)
            )
        none
    )
)

;; Check if bot is registered
(define-read-only (is-bot-registered (bot-address principal))
    (is-some (map-get? bot-metrics bot-address))
)

;; Check if bot is suspended
(define-read-only (is-bot-suspended (bot-address principal))
    (match (map-get? bot-metrics bot-address)
        bot-data (get is-suspended bot-data)
        false
    )
)

;; Check if address has vouched for a bot
(define-read-only (has-vouched (voucher principal) (bot-address principal))
    (is-some (map-get? vouches { voucher: voucher, bot: bot-address }))
)

;; Get vouch details
(define-read-only (get-vouch (voucher principal) (bot-address principal))
    (map-get? vouches { voucher: voucher, bot: bot-address })
)

;; Get total registered bots
(define-read-only (get-total-bots)
    (var-get total-bots)
)

;; Get total vouches issued
(define-read-only (get-total-vouches)
    (var-get total-vouches)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; Check if address is authorized reporter
(define-read-only (is-reporter (address principal))
    (default-to false (map-get? authorized-reporters address))
)

;; Get bot performance summary
(define-read-only (get-performance-summary (bot-address principal))
    (match (map-get? bot-metrics bot-address)
        bot-data {
            success-rate: (if (> (get total-trades bot-data) u0)
                (/ (* (get successful-trades bot-data) u100) (get total-trades bot-data))
                u0),
            legitimacy-score: (get legitimacy-score bot-data),
            total-trades: (get total-trades bot-data),
            total-volume: (get total-volume bot-data),
            vouch-count: (get vouch-count bot-data),
            is-active: (not (get is-suspended bot-data))
        }
        {
            success-rate: u0,
            legitimacy-score: u0,
            total-trades: u0,
            total-volume: u0,
            vouch-count: u0,
            is-active: false
        }
    )
)

;; ============================================
;; Private Helper Functions
;; ============================================

;; Calculate new legitimacy score based on trade history
(define-private (calculate-new-score (current-score uint) (successful uint) (failed uint))
    (let (
        (total (+ successful failed))
    )
        (if (is-eq total u0)
            current-score
            (let (
                (success-rate (/ (* successful u100) total))
                (weighted-score (/ (+ (* current-score u50) (* success-rate u50)) u100))
            )
                (if (> weighted-score MAX-LEGITIMACY-SCORE)
                    MAX-LEGITIMACY-SCORE
                    weighted-score
                )
            )
        )
    )
)
