;; Cognition Bounty Protocol Smart Contract
;; A robust system for managing insight quests, contributor rewards, and knowledge collection

;; Constants
(define-constant protocol-architect tx-sender)
(define-constant err-architect-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-quest-closed (err u106))
(define-constant err-already-contributed (err u107))
(define-constant err-quest-not-active (err u108))

;; Data Variables
(define-data-var quest-sequence uint u0)
(define-data-var total-quests uint u0)
(define-data-var protocol-commission-rate uint u5) ;; 5% protocol commission

;; Data Maps
(define-map insight-quests
    uint
    {
        knowledge-seeker: principal,
        quest-label: (string-ascii 100),
        bounty-per-contributor: uint,
        total-treasury: uint,
        remaining-treasury: uint,
        max-contributors: uint,
        current-contributors: uint,
        is-active: bool,
        inception-block: uint
    }
)

(define-map contributors
    {quest-id: uint, contributor: principal}
    {
        contributed: bool,
        compensated: bool,
        contribution-block: uint,
        insight-hash: (buff 32)
    }
)

(define-map seeker-metrics
    principal
    {
        total-quests: uint,
        total-invested: uint,
        active-quests: uint
    }
)

(define-map contributor-metrics
    principal
    {
        total-contributions: uint,
        total-harvested: uint,
        success-ratio: uint
    }
)

;; Read-only functions
(define-read-only (get-insight-quest (quest-id uint))
    (map-get? insight-quests quest-id)
)

(define-read-only (get-contributor-record (quest-id uint) (contributor principal))
    (map-get? contributors {quest-id: quest-id, contributor: contributor})
)

(define-read-only (get-seeker-metrics (seeker principal))
    (default-to 
        {total-quests: u0, total-invested: u0, active-quests: u0}
        (map-get? seeker-metrics seeker)
    )
)

(define-read-only (get-contributor-metrics (contributor principal))
    (default-to 
        {total-contributions: u0, total-harvested: u0, success-ratio: u100}
        (map-get? contributor-metrics contributor)
    )
)

(define-read-only (get-protocol-commission-rate)
    (var-get protocol-commission-rate)
)

(define-read-only (calculate-protocol-commission (amount uint))
    (/ (* amount (var-get protocol-commission-rate)) u100)
)

(define-read-only (has-contributed (quest-id uint) (contributor principal))
    (is-some (map-get? contributors {quest-id: quest-id, contributor: contributor}))
)

;; Private functions
(define-private (update-seeker-metrics (seeker principal) (treasury uint) (is-new bool))
    (let (
        (current-metrics (get-seeker-metrics seeker))
    )
        (map-set seeker-metrics seeker {
            total-quests: (if is-new (+ (get total-quests current-metrics) u1) (get total-quests current-metrics)),
            total-invested: (+ (get total-invested current-metrics) treasury),
            active-quests: (+ (get active-quests current-metrics) u1)
        })
    )
)

(define-private (update-contributor-metrics (contributor principal) (harvested uint))
    (let (
        (current-metrics (get-contributor-metrics contributor))
    )
        (map-set contributor-metrics contributor {
            total-contributions: (+ (get total-contributions current-metrics) u1),
            total-harvested: (+ (get total-harvested current-metrics) harvested),
            success-ratio: (get success-ratio current-metrics)
        })
    )
)

;; Public functions
(define-public (initiate-quest (quest-label (string-ascii 100)) (bounty-per-contributor uint) (max-contributors uint))
    (let (
        (quest-id (+ (var-get quest-sequence) u1))
        (total-treasury (* bounty-per-contributor max-contributors))
    )
        (asserts! (> bounty-per-contributor u0) err-invalid-amount)
        (asserts! (> max-contributors u0) err-invalid-amount)
        (try! (stx-transfer? total-treasury tx-sender (as-contract tx-sender)))
        (map-set insight-quests quest-id {
            knowledge-seeker: tx-sender,
            quest-label: quest-label,
            bounty-per-contributor: bounty-per-contributor,
            total-treasury: total-treasury,
            remaining-treasury: total-treasury,
            max-contributors: max-contributors,
            current-contributors: u0,
            is-active: true,
            inception-block: block-height
        })
        (var-set quest-sequence quest-id)
        (var-set total-quests (+ (var-get total-quests) u1))
        (update-seeker-metrics tx-sender total-treasury true)
        (ok quest-id)
    )
)

(define-public (contribute-to-quest (quest-id uint) (insight-hash (buff 32)))
    (let (
        (quest (unwrap! (map-get? insight-quests quest-id) err-not-found))
    )
        (asserts! (get is-active quest) err-quest-not-active)
        (asserts! (< (get current-contributors quest) (get max-contributors quest)) err-quest-closed)
        (asserts! (not (has-contributed quest-id tx-sender)) err-already-contributed)
        (map-set contributors 
            {quest-id: quest-id, contributor: tx-sender}
            {
                contributed: true,
                compensated: false,
                contribution-block: block-height,
                insight-hash: insight-hash
            }
        )
        (map-set insight-quests quest-id (merge quest {
            current-contributors: (+ (get current-contributors quest) u1)
        }))
        (ok true)
    )
)

(define-public (disperse-bounty (quest-id uint) (contributor principal))
    (let (
        (quest (unwrap! (map-get? insight-quests quest-id) err-not-found))
        (contribution (unwrap! (map-get? contributors {quest-id: quest-id, contributor: contributor}) err-not-found))
        (bounty (get bounty-per-contributor quest))
        (protocol-commission (calculate-protocol-commission bounty))
        (net-bounty (- bounty protocol-commission))
    )
        (asserts! (is-eq tx-sender (get knowledge-seeker quest)) err-unauthorized)
        (asserts! (get contributed contribution) err-unauthorized)
        (asserts! (not (get compensated contribution)) err-already-exists)
        (asserts! (>= (get remaining-treasury quest) bounty) err-insufficient-funds)
        (try! (as-contract (stx-transfer? net-bounty tx-sender contributor)))
        (try! (as-contract (stx-transfer? protocol-commission tx-sender protocol-architect)))
        (map-set contributors 
            {quest-id: quest-id, contributor: contributor}
            (merge contribution {compensated: true})
        )
        (map-set insight-quests quest-id (merge quest {
            remaining-treasury: (- (get remaining-treasury quest) bounty)
        }))
        (update-contributor-metrics contributor net-bounty)
        (ok true)
    )
)

(define-public (terminate-quest (quest-id uint))
    (let (
        (quest (unwrap! (map-get? insight-quests quest-id) err-not-found))
        (surplus (get remaining-treasury quest))
    )
        (asserts! (is-eq tx-sender (get knowledge-seeker quest)) err-unauthorized)
        (asserts! (get is-active quest) err-quest-not-active)
        (if (> surplus u0)
            (try! (as-contract (stx-transfer? surplus tx-sender (get knowledge-seeker quest))))
            true
        )
        (map-set insight-quests quest-id (merge quest {is-active: false}))
        (let (
            (metrics (get-seeker-metrics (get knowledge-seeker quest)))
        )
            (map-set seeker-metrics (get knowledge-seeker quest) 
                (merge metrics {active-quests: (- (get active-quests metrics) u1)})
            )
        )
        (ok true)
    )
)

(define-public (adjust-protocol-commission (new-commission uint))
    (begin
        (asserts! (is-eq tx-sender protocol-architect) err-architect-only)
        (asserts! (<= new-commission u20) err-invalid-amount)
        (var-set protocol-commission-rate new-commission)
        (ok true)
    )
)

(define-public (mass-disperse-bounties (quest-id uint) (contributors-roster (list 20 principal)))
    (let (
        (quest (unwrap! (map-get? insight-quests quest-id) err-not-found))
    )
        (asserts! (is-eq tx-sender (get knowledge-seeker quest)) err-unauthorized)
        (ok (map disperse-single-bounty contributors-roster))
    )
)

(define-private (disperse-single-bounty (contributor principal))
    (match (disperse-bounty (var-get quest-sequence) contributor)
        success true
        error false
    )
)