;; title: essential-item-classification-neural-network
;; version: 1.0.0
;; summary: Deep learning neural network for determining item necessity
;; description: Uses sophisticated algorithms to determine if you really need that second spoon

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-ITEM (err u101))
(define-constant ERR-ITEM-EXISTS (err u102))
(define-constant ERR-ITEM-NOT-FOUND (err u103))
(define-constant ERR-INVALID-CATEGORY (err u104))
(define-constant ERR-CALCULATION-ERROR (err u105))

;; Item categories
(define-constant CATEGORY-UTENSILS u0)
(define-constant CATEGORY-CONTAINERS u1)
(define-constant CATEGORY-DECORATIVE u2)
(define-constant CATEGORY-FUNCTIONAL u3)
(define-constant CATEGORY-ELECTRONIC u4)

;; Neural network weights and biases
(define-constant WEIGHT-FREQUENCY u25)
(define-constant WEIGHT-UTILITY u30)
(define-constant WEIGHT-SPACE-EFFICIENCY u20)
(define-constant WEIGHT-AESTHETIC u10)
(define-constant WEIGHT-MAINTENANCE u15)
(define-constant BIAS-MINIMALIST u50)

;; Threshold values
(define-constant NECESSITY-THRESHOLD u70)
(define-constant MAXIMUM-SCORE u100)
(define-constant SPOON-LIMIT u1)

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Item classification counter
(define-data-var item-counter uint u0)

;; Total classifications performed
(define-data-var total-classifications uint u0)

;; Neural network training state
(define-data-var network-trained bool false)

;; Item registry - stores all classified items
(define-map item-registry
    { item-id: uint }
    {
        name: (string-ascii 64),
        category: uint,
        frequency-score: uint,
        utility-score: uint,
        space-efficiency: uint,
        aesthetic-score: uint,
        maintenance-score: uint,
        necessity-score: uint,
        owner: principal,
        classification-time: uint,
        is-necessary: bool
    }
)

;; User item counts by category
(define-map user-category-counts
    { user: principal, category: uint }
    { count: uint }
)

;; Neural network decision patterns
(define-map decision-patterns
    { pattern-id: uint }
    {
        input-vector: (list 5 uint),
        expected-output: bool,
        confidence: uint,
        training-weight: uint
    }
)

;; User preference profiles
(define-map user-profiles
    { user: principal }
    {
        minimalist-level: uint,
        spoon-tolerance: uint,
        aesthetic-preference: uint,
        space-constraint: uint,
        total-items: uint
    }
)

;; Deep learning classification engine
(define-public (classify-item-necessity 
    (item-name (string-ascii 64))
    (category uint)
    (frequency uint)
    (utility uint)
    (space-efficiency uint)
    (aesthetic uint)
    (maintenance uint)
)
    (let (
        (item-id (+ (var-get item-counter) u1))
        (current-count (default-to u0 (get count (map-get? user-category-counts { user: tx-sender, category: category }))))
    )
        ;; Validate inputs
        (asserts! (<= category CATEGORY-ELECTRONIC) ERR-INVALID-CATEGORY)
        (asserts! (and (<= frequency MAXIMUM-SCORE) (<= utility MAXIMUM-SCORE) 
                      (<= space-efficiency MAXIMUM-SCORE) (<= aesthetic MAXIMUM-SCORE) 
                      (<= maintenance MAXIMUM-SCORE)) ERR-INVALID-ITEM)
        
        ;; Special spoon logic - Marie Kondo would be proud
        (if (and (is-eq category CATEGORY-UTENSILS) (> current-count SPOON-LIMIT))
            (begin
                ;; Record the failed classification
                (map-set item-registry
                    { item-id: item-id }
                    {
                        name: item-name,
                        category: category,
                        frequency-score: frequency,
                        utility-score: utility,
                        space-efficiency: space-efficiency,
                        aesthetic-score: aesthetic,
                        maintenance-score: maintenance,
                        necessity-score: u0,
                        owner: tx-sender,
                        classification-time: stacks-block-height,
                        is-necessary: false
                    }
                )
                (var-set item-counter item-id)
                (var-set total-classifications (+ (var-get total-classifications) u1))
                (ok { item-id: item-id, necessity-score: u0, is-necessary: false, reason: "Spoon limit exceeded - Marie Kondo disapproves" })
            )
            ;; Normal neural network processing
            (let (
                (raw-score (calculate-neural-network-score frequency utility space-efficiency aesthetic maintenance))
                (user-profile (get-or-create-user-profile tx-sender))
                (adjusted-score (apply-user-bias raw-score user-profile))
                (is-necessary (>= adjusted-score NECESSITY-THRESHOLD))
            )
                ;; Store classification result
                (map-set item-registry
                    { item-id: item-id }
                    {
                        name: item-name,
                        category: category,
                        frequency-score: frequency,
                        utility-score: utility,
                        space-efficiency: space-efficiency,
                        aesthetic-score: aesthetic,
                        maintenance-score: maintenance,
                        necessity-score: adjusted-score,
                        owner: tx-sender,
                        classification-time: stacks-block-height,
                        is-necessary: is-necessary
                    }
                )
                
                ;; Update counters
                (var-set item-counter item-id)
                (var-set total-classifications (+ (var-get total-classifications) u1))
                
                ;; Update user category count
                (if is-necessary
                    (map-set user-category-counts
                        { user: tx-sender, category: category }
                        { count: (+ current-count u1) }
                    )
                    true
                )
                
                (ok { item-id: item-id, necessity-score: adjusted-score, is-necessary: is-necessary, reason: "Neural network analysis complete" })
            )
        )
    )
)

;; Train the neural network with decision patterns
(define-public (train-network
    (input-data (list 5 uint))
    (expected-result bool)
    (confidence uint)
)
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
        (let (
            (pattern-id (+ (var-get total-classifications) u1))
        )
            (map-set decision-patterns
                { pattern-id: pattern-id }
                {
                    input-vector: input-data,
                    expected-output: expected-result,
                    confidence: confidence,
                    training-weight: (if (> confidence u80) u2 u1)
                }
            )
            (var-set network-trained true)
            (ok pattern-id)
        )
    )
)

;; Update user minimalist preferences
(define-public (update-minimalist-profile
    (minimalist-level uint)
    (spoon-tolerance uint)
    (aesthetic-pref uint)
    (space-constraint uint)
)
    (begin
        (asserts! (and (<= minimalist-level MAXIMUM-SCORE) (<= spoon-tolerance u10) 
                      (<= aesthetic-pref MAXIMUM-SCORE) (<= space-constraint MAXIMUM-SCORE)) ERR-INVALID-ITEM)
        (let (
            (current-profile (default-to 
                { minimalist-level: u50, spoon-tolerance: u1, aesthetic-preference: u50, space-constraint: u50, total-items: u0 }
                (map-get? user-profiles { user: tx-sender })
            ))
        )
            (map-set user-profiles
                { user: tx-sender }
                (merge current-profile {
                    minimalist-level: minimalist-level,
                    spoon-tolerance: spoon-tolerance,
                    aesthetic-preference: aesthetic-pref,
                    space-constraint: space-constraint
                })
            )
            (ok true)
        )
    )
)

;; Get item classification details
(define-read-only (get-item-classification (item-id uint))
    (map-get? item-registry { item-id: item-id })
)

;; Get user's category count
(define-read-only (get-user-category-count (user principal) (category uint))
    (default-to u0 (get count (map-get? user-category-counts { user: user, category: category })))
)

;; Get neural network statistics
(define-read-only (get-network-stats)
    {
        total-classifications: (var-get total-classifications),
        network-trained: (var-get network-trained),
        current-item-id: (var-get item-counter),
        contract-owner: (var-get contract-owner)
    }
)

;; Calculate weighted neural network score
(define-private (calculate-neural-network-score
    (frequency uint)
    (utility uint)
    (space-efficiency uint)
    (aesthetic uint)
    (maintenance uint)
)
    (let (
        (weighted-frequency (* frequency WEIGHT-FREQUENCY))
        (weighted-utility (* utility WEIGHT-UTILITY))
        (weighted-space (* space-efficiency WEIGHT-SPACE-EFFICIENCY))
        (weighted-aesthetic (* aesthetic WEIGHT-AESTHETIC))
        (weighted-maintenance (* maintenance WEIGHT-MAINTENANCE))
        (total-weight (+ WEIGHT-FREQUENCY WEIGHT-UTILITY WEIGHT-SPACE-EFFICIENCY WEIGHT-AESTHETIC WEIGHT-MAINTENANCE))
        (raw-score (/ (+ weighted-frequency weighted-utility weighted-space weighted-aesthetic weighted-maintenance) total-weight))
    )
        ;; Apply minimalist bias
        (if (> raw-score BIAS-MINIMALIST)
            (- raw-score (/ (- raw-score BIAS-MINIMALIST) u2))
            raw-score
        )
    )
)

;; Apply user-specific bias to neural network output
(define-private (apply-user-bias (raw-score uint) (user-profile (tuple (minimalist-level uint) (spoon-tolerance uint) (aesthetic-preference uint) (space-constraint uint) (total-items uint))))
    (let (
        (minimalist-adjustment (if (> (get minimalist-level user-profile) u70) (- raw-score u10) raw-score))
        (space-adjustment (if (> (get space-constraint user-profile) u80) (- minimalist-adjustment u15) minimalist-adjustment))
        (final-score (if (> (get total-items user-profile) u20) (- space-adjustment u5) space-adjustment))
    )
        (if (> final-score MAXIMUM-SCORE) MAXIMUM-SCORE final-score)
    )
)

;; Get or create user profile with defaults
(define-private (get-or-create-user-profile (user principal))
    (match (map-get? user-profiles { user: user })
        existing-profile existing-profile
        { minimalist-level: u60, spoon-tolerance: u1, aesthetic-preference: u50, space-constraint: u50, total-items: u0 }
    )
)

