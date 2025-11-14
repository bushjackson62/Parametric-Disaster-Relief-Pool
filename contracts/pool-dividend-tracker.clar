(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_NO_DIVIDENDS (err u201))
(define-constant ERR_ZERO_CONTRIBUTION (err u202))
(define-constant DIVIDEND_FEE_PERCENT u2)

(define-data-var total-contributions uint u0)
(define-data-var total-dividend-pool uint u0)
(define-data-var contributor-count uint u0)

(define-map contributor-shares principal { 
    amount-contributed: uint,
    unclaimed-dividends: uint,
    last-contribution-height: uint
})

(define-map contribution-history { contributor: principal, contribution-id: uint } { 
    amount: uint,
    block-height: uint
})

(define-map contributor-ids principal uint)

(define-public (track-contribution (amount uint))
    (let (
        (current-shares (default-to 
            { amount-contributed: u0, unclaimed-dividends: u0, last-contribution-height: u0 }
            (map-get? contributor-shares tx-sender)))
        (current-id (default-to u0 (map-get? contributor-ids tx-sender)))
        (is-new-contributor (is-eq (get amount-contributed current-shares) u0))
    )
        (map-set contributor-shares tx-sender {
            amount-contributed: (+ (get amount-contributed current-shares) amount),
            unclaimed-dividends: (get unclaimed-dividends current-shares),
            last-contribution-height: stacks-block-height
        })
        
        (map-set contribution-history 
            { contributor: tx-sender, contribution-id: current-id }
            { amount: amount, block-height: stacks-block-height })
        
        (map-set contributor-ids tx-sender (+ current-id u1))
        (var-set total-contributions (+ (var-get total-contributions) amount))
        
        (if is-new-contributor
            (var-set contributor-count (+ (var-get contributor-count) u1))
            true)
        
        (ok true)))

(define-public (distribute-dividend-from-claim (claim-amount uint))
    (let ((dividend-amount (/ (* claim-amount DIVIDEND_FEE_PERCENT) u100)))
        (var-set total-dividend-pool (+ (var-get total-dividend-pool) dividend-amount))
        (ok dividend-amount)))

(define-public (claim-dividends)
    (let (
        (shares (unwrap! (map-get? contributor-shares tx-sender) ERR_UNAUTHORIZED))
        (total-contrib (var-get total-contributions))
        (dividend-pool (var-get total-dividend-pool))
        (contributor-amount (get amount-contributed shares))
        (proportion (if (> total-contrib u0) (/ (* contributor-amount u1000000) total-contrib) u0))
        (entitled-dividends (/ (* dividend-pool proportion) u1000000))
        (claimable (+ (get unclaimed-dividends shares) entitled-dividends))
    )
        (asserts! (> claimable u0) ERR_NO_DIVIDENDS)
        (map-set contributor-shares tx-sender {
            amount-contributed: contributor-amount,
            unclaimed-dividends: u0,
            last-contribution-height: (get last-contribution-height shares)
        })
        (ok claimable)))

(define-read-only (get-contributor-stats (contributor principal))
    (map-get? contributor-shares contributor))

(define-read-only (get-total-dividend-pool)
    (var-get total-dividend-pool))

(define-read-only (get-contribution-share-percent (contributor principal))
    (let ((shares (default-to { amount-contributed: u0, unclaimed-dividends: u0, last-contribution-height: u0 }
                   (map-get? contributor-shares contributor)))
          (total (var-get total-contributions)))
        (if (> total u0)
            (/ (* (get amount-contributed shares) u100) total)
            u0)))
