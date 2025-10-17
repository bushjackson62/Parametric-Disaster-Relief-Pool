(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_FUNDS (err u101))
(define-constant ERR_INVALID_THRESHOLD (err u102))
(define-constant ERR_DISASTER_ALREADY_DECLARED (err u103))
(define-constant ERR_NO_DISASTER_DECLARED (err u104))
(define-constant ERR_CLAIM_WINDOW_CLOSED (err u105))
(define-constant ERR_ALREADY_CLAIMED (err u106))
(define-constant ERR_ORACLE_EXISTS (err u107))
(define-constant MIN_ORACLES_REQUIRED u3)

(define-data-var total-pool-balance uint u0)
(define-data-var disaster-threshold uint u75)
(define-data-var claim-window-blocks uint u144)
(define-data-var current-disaster-id uint u0)
(define-data-var oracle-count uint u0)
(define-data-var registered-beneficiaries uint u0)

(define-map oracles principal bool)
(define-map disaster-indices { disaster-id: uint, oracle: principal } { value: uint, timestamp: uint })
(define-map disasters { disaster-id: uint } { declared-at: uint, total-index: uint, payout-per-beneficiary: uint })
(define-map beneficiaries principal { registered-at: uint, region: (string-ascii 50) })
(define-map claims { disaster-id: uint, beneficiary: principal } bool)
(define-map oracle-submissions { disaster-id: uint } { count: uint, total-value: uint })

(define-public (add-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-none (map-get? oracles oracle)) ERR_ORACLE_EXISTS)
        (map-set oracles oracle true)
        (var-set oracle-count (+ (var-get oracle-count) u1))
        (ok true)))

(define-public (remove-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (if (default-to false (map-get? oracles oracle))
            (var-set oracle-count (- (var-get oracle-count) u1))
            true)
        (map-delete oracles oracle)
        (ok true)))

(define-public (fund-pool)
    (let ((amount (stx-get-balance tx-sender)))
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
        (ok amount)))

(define-public (register-beneficiary (region (string-ascii 50)))
    (let ((is-new (is-none (map-get? beneficiaries tx-sender))))
        (map-set beneficiaries tx-sender { 
            registered-at: stacks-block-height, 
            region: region 
        })
        (if is-new 
            (var-set registered-beneficiaries (+ (var-get registered-beneficiaries) u1))
            true)
        (ok true)))

(define-public (submit-disaster-index (disaster-id uint) (index-value uint))
    (begin
        (asserts! (default-to false (map-get? oracles tx-sender)) ERR_UNAUTHORIZED)
        (asserts! (<= index-value u100) ERR_INVALID_THRESHOLD)
        
        (let ((existing-submission (map-get? disaster-indices { disaster-id: disaster-id, oracle: tx-sender }))
              (current-data (default-to { count: u0, total-value: u0 } 
                            (map-get? oracle-submissions { disaster-id: disaster-id }))))
            
            (map-set disaster-indices 
                { disaster-id: disaster-id, oracle: tx-sender }
                { value: index-value, timestamp: stacks-block-height })
            
            (if (is-none existing-submission)
                (map-set oracle-submissions { disaster-id: disaster-id } {
                    count: (+ (get count current-data) u1),
                    total-value: (+ (get total-value current-data) index-value)
                })
                (map-set oracle-submissions { disaster-id: disaster-id } {
                    count: (get count current-data),
                    total-value: (+ (- (get total-value current-data) 
                                    (get value (unwrap-panic existing-submission))) 
                                   index-value)
                }))
            
            (let ((declared (check-and-declare-disaster disaster-id)))
                (ok true)))))

(define-public (claim-relief (disaster-id uint))
    (let (
        (disaster-info (unwrap! (map-get? disasters { disaster-id: disaster-id }) ERR_NO_DISASTER_DECLARED))
        (beneficiary-info (unwrap! (map-get? beneficiaries tx-sender) ERR_UNAUTHORIZED))
        (claim-deadline (+ (get declared-at disaster-info) (var-get claim-window-blocks)))
        (payout-amount (get payout-per-beneficiary disaster-info))
    )
        (asserts! (<= stacks-block-height claim-deadline) ERR_CLAIM_WINDOW_CLOSED)
        (asserts! (is-none (map-get? claims { disaster-id: disaster-id, beneficiary: tx-sender })) ERR_ALREADY_CLAIMED)
        (asserts! (>= (var-get total-pool-balance) payout-amount) ERR_INSUFFICIENT_FUNDS)
        
        (map-set claims { disaster-id: disaster-id, beneficiary: tx-sender } true)
        (var-set total-pool-balance (- (var-get total-pool-balance) payout-amount))
        (try! (as-contract (stx-transfer? payout-amount tx-sender tx-sender)))
        (ok payout-amount)))

(define-public (set-disaster-threshold (new-threshold uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= new-threshold u100) ERR_INVALID_THRESHOLD)
        (var-set disaster-threshold new-threshold)
        (ok true)))

(define-public (set-claim-window (blocks uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set claim-window-blocks blocks)
        (ok true)))

(define-private (check-and-declare-disaster (disaster-id uint))
    (let (
        (existing-disaster (map-get? disasters { disaster-id: disaster-id }))
        (submission-data (default-to { count: u0, total-value: u0 } 
                         (map-get? oracle-submissions { disaster-id: disaster-id })))
        (submission-count (get count submission-data))
        (average-index (if (> submission-count u0) 
                       (/ (get total-value submission-data) submission-count) 
                       u0))
    )
        (if (and 
            (is-none existing-disaster)
            (>= submission-count MIN_ORACLES_REQUIRED)
            (>= average-index (var-get disaster-threshold)))
            (begin
                (let ((beneficiary-count (var-get registered-beneficiaries)))
                    (map-set disasters { disaster-id: disaster-id } {
                        declared-at: stacks-block-height,
                        total-index: average-index,
                        payout-per-beneficiary: (if (> beneficiary-count u0) 
                            (/ (var-get total-pool-balance) beneficiary-count) 
                            u0)
                    })
                    (var-set current-disaster-id disaster-id)
                    (ok true)))
            (ok false))))

(define-read-only (get-pool-balance)
    (var-get total-pool-balance))

(define-read-only (get-disaster-info (disaster-id uint))
    (map-get? disasters { disaster-id: disaster-id }))

(define-read-only (get-beneficiary-info (beneficiary principal))
    (map-get? beneficiaries beneficiary))

(define-read-only (get-oracle-submission (disaster-id uint) (oracle principal))
    (map-get? disaster-indices { disaster-id: disaster-id, oracle: oracle }))

(define-read-only (has-claimed (disaster-id uint) (beneficiary principal))
    (default-to false (map-get? claims { disaster-id: disaster-id, beneficiary: beneficiary })))

(define-read-only (is-oracle (address principal))
    (default-to false (map-get? oracles address)))

(define-read-only (get-current-disaster-id)
    (var-get current-disaster-id))

(define-read-only (get-disaster-threshold)
    (var-get disaster-threshold))

(define-read-only (get-claim-window)
    (var-get claim-window-blocks))

(define-read-only (get-oracle-count)
    (var-get oracle-count))

(define-read-only (get-registered-beneficiaries)
    (var-get registered-beneficiaries))

(define-read-only (get-disaster-submission-stats (disaster-id uint))
    (map-get? oracle-submissions { disaster-id: disaster-id }))


(define-constant ERR_ORACLE_NOT_FOUND (err u108))

(define-map oracle-stats principal {
    total-submissions: uint,
    accurate-submissions: uint,
    last-submission-height: uint,
    reputation-score: uint
})

(define-public (submit-disaster-index-with-tracking (disaster-id uint) (index-value uint))
    (begin
        (asserts! (default-to false (map-get? oracles tx-sender)) ERR_UNAUTHORIZED)
        (asserts! (<= index-value u100) ERR_INVALID_THRESHOLD)
        
        (let ((existing-submission (map-get? disaster-indices { disaster-id: disaster-id, oracle: tx-sender }))
              (current-data (default-to { count: u0, total-value: u0 } 
                            (map-get? oracle-submissions { disaster-id: disaster-id }))))
            
            (map-set disaster-indices 
                { disaster-id: disaster-id, oracle: tx-sender }
                { value: index-value, timestamp: stacks-block-height })
            
            (if (is-none existing-submission)
                (map-set oracle-submissions { disaster-id: disaster-id } {
                    count: (+ (get count current-data) u1),
                    total-value: (+ (get total-value current-data) index-value)
                })
                (map-set oracle-submissions { disaster-id: disaster-id } {
                    count: (get count current-data),
                    total-value: (+ (- (get total-value current-data) 
                                    (get value (unwrap-panic existing-submission))) 
                                   index-value)
                }))
            
            (let ((current-stats (default-to 
                    { total-submissions: u0, accurate-submissions: u0, last-submission-height: u0, reputation-score: u100 }
                    (map-get? oracle-stats tx-sender)))
                  (submission-count (get count (default-to { count: u0, total-value: u0 } 
                                    (map-get? oracle-submissions { disaster-id: disaster-id }))))
                  (average-index (if (> submission-count u0)
                                 (/ (get total-value (default-to { count: u0, total-value: u0 }
                                    (map-get? oracle-submissions { disaster-id: disaster-id }))) submission-count)
                                 index-value))
                  (deviation (if (> index-value average-index)
                             (- index-value average-index)
                             (- average-index index-value)))
                  (is-accurate (< deviation u20)))
                
                (map-set oracle-stats tx-sender {
                    total-submissions: (+ (get total-submissions current-stats) u1),
                    accurate-submissions: (if is-accurate 
                        (+ (get accurate-submissions current-stats) u1)
                        (get accurate-submissions current-stats)),
                    last-submission-height: stacks-block-height,
                    reputation-score: (calculate-reputation-score 
                        (+ (get total-submissions current-stats) u1)
                        (if is-accurate 
                            (+ (get accurate-submissions current-stats) u1)
                            (get accurate-submissions current-stats)))
                }))
            
            (let ((declared (check-and-declare-disaster disaster-id)))
                (ok true)))))

(define-private (calculate-reputation-score (total uint) (accurate uint))
    (if (is-eq total u0)
        u100
        (/ (* accurate u100) total)))

(define-read-only (get-oracle-stats (oracle principal))
    (map-get? oracle-stats oracle))

(define-read-only (get-oracle-reputation (oracle principal))
    (get reputation-score (default-to 
        { total-submissions: u0, accurate-submissions: u0, last-submission-height: u0, reputation-score: u100 }
        (map-get? oracle-stats oracle))))

(define-read-only (get-top-performing-oracle (oracle1 principal) (oracle2 principal))
    (let ((rep1 (get-oracle-reputation oracle1))
          (rep2 (get-oracle-reputation oracle2)))
        (if (> rep1 rep2) oracle1 oracle2)))