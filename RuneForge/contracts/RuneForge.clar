;; RuneForge - ERC-721 equivalent NFT contract for Stacks blockchain
;; An enchanted rune crafting system with spell casting and mystical trading

;; Define the NFT
(define-non-fungible-token power-rune uint)

;; Constants
(define-constant forge-master tx-sender)
(define-constant err-master-only (err u100))
(define-constant err-not-rune-owner (err u101))
(define-constant err-rune-not-forged (err u102))
(define-constant err-forge-locked (err u103))
(define-constant err-max-runes-reached (err u104))
(define-constant err-batch-overflow (err u105))
(define-constant err-forge-dormant (err u106))
(define-constant err-invalid-tribute (err u107))
(define-constant err-rune-exists (err u108))
(define-constant err-insufficient-essence (err u109))
(define-constant err-bind-blocked (err u110))

;; Data variables
(define-data-var last-rune-id uint u0)
(define-data-var forge-base-uri (string-ascii 256) "https://api.runeforge.io/runes/")
(define-data-var forge-locked bool false)
(define-data-var max-runes uint u10000)
(define-data-var forge-active bool true)
(define-data-var tribute-rate uint u500) ;; 5% = 500 basis points
(define-data-var essence-pool principal tx-sender)
(define-data-var essence-cost uint u0) ;; Price in microSTX

;; Data maps
(define-map rune-codex uint {
    sigil: (string-ascii 64),
    spell: (string-ascii 256),
    element: (string-ascii 256),
    power: (string-ascii 512)
})

(define-map bind-rights {owner: principal, binder: principal} bool)
(define-map rune-proxies uint principal)
(define-map owner-rune-tally principal uint)
(define-map forge-adepts principal bool)
(define-map rune-value uint uint)
(define-map rune-seal uint bool)

;; Private functions
(define-private (is-rune-owner (rune-id uint) (user principal))
    (is-eq user (unwrap! (nft-get-owner? power-rune rune-id) false)))

(define-private (is-bind-allowed (owner principal) (binder principal))
    (default-to false (map-get? bind-rights {owner: owner, binder: binder})))

(define-private (is-rune-proxy (rune-id uint) (user principal))
    (match (map-get? rune-proxies rune-id)
        proxy (is-eq proxy user)
        false))

(define-private (is-forge-adept (user principal))
    (default-to false (map-get? forge-adepts user)))

(define-private (update-owner-rune-tally (owner principal) (delta int))
    (let ((current-tally (default-to u0 (map-get? owner-rune-tally owner))))
        (if (> delta 0)
            (map-set owner-rune-tally owner (+ current-tally (to-uint delta)))
            (map-set owner-rune-tally owner (if (>= current-tally (to-uint (- delta))) 
                                                (- current-tally (to-uint (- delta))) 
                                                u0)))))

(define-private (calculate-tribute (value uint))
    (/ (* value (var-get tribute-rate)) u10000))

(define-private (add-forge-adept-helper (user principal))
    (map-set forge-adepts user true))

;; Read-only functions
(define-read-only (get-last-rune-id)
    (ok (var-get last-rune-id)))

(define-read-only (get-rune-uri (rune-id uint))
    (ok (concat (var-get forge-base-uri) "rune")))

(define-read-only (get-rune-owner (rune-id uint))
    (ok (nft-get-owner? power-rune rune-id)))

(define-read-only (get-rune-codex (rune-id uint))
    (map-get? rune-codex rune-id))

(define-read-only (get-max-runes)
    (ok (var-get max-runes)))

(define-read-only (get-forge-base-uri)
    (ok (var-get forge-base-uri)))

(define-read-only (get-forge-status)
    (ok (var-get forge-active)))

(define-read-only (get-tribute-info)
    (ok {rate: (var-get tribute-rate), pool: (var-get essence-pool)}))

(define-read-only (get-essence-cost)
    (ok (var-get essence-cost)))

(define-read-only (rune-balance-of (owner principal))
    (ok (default-to u0 (map-get? owner-rune-tally owner))))

(define-read-only (get-rune-proxy (rune-id uint))
    (map-get? rune-proxies rune-id))

(define-read-only (is-bind-for-all (owner principal) (binder principal))
    (is-bind-allowed owner binder))

(define-read-only (total-runes-forged)
    (ok (var-get last-rune-id)))

(define-read-only (get-rune-value (rune-id uint))
    (map-get? rune-value rune-id))

(define-read-only (is-rune-seal-active (rune-id uint))
    (default-to false (map-get? rune-seal rune-id)))

;; Public functions

;; Forge a new rune NFT (master only)
(define-public (forge-rune (recipient principal) (sigil (string-ascii 64)) (spell (string-ascii 256)) (element (string-ascii 256)) (power (string-ascii 512)))
    (let 
        (
            (rune-id (+ (var-get last-rune-id) u1))
            (forge-cost (var-get essence-cost))
        )
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (asserts! (var-get forge-active) err-forge-dormant)
        (asserts! (<= rune-id (var-get max-runes)) err-max-runes-reached)
        (if (> forge-cost u0)
            (try! (stx-transfer? forge-cost tx-sender (var-get essence-pool)))
            true)
        (try! (nft-mint? power-rune rune-id recipient))
        (map-set rune-codex rune-id {
            sigil: sigil,
            spell: spell, 
            element: element,
            power: power
        })
        (update-owner-rune-tally recipient 1)
        (var-set last-rune-id rune-id)
        (ok rune-id)))

;; Public rune forging (for adepts or open forge)
(define-public (public-forge-rune (sigil (string-ascii 64)) (spell (string-ascii 256)) (element (string-ascii 256)) (power (string-ascii 512)))
    (let 
        (
            (rune-id (+ (var-get last-rune-id) u1))
            (forge-cost (var-get essence-cost))
        )
        (asserts! (var-get forge-active) err-forge-dormant)
        (asserts! (or (is-forge-adept tx-sender) (is-eq (var-get essence-cost) u0)) err-master-only)
        (asserts! (<= rune-id (var-get max-runes)) err-max-runes-reached)
        (if (> forge-cost u0)
            (try! (stx-transfer? forge-cost tx-sender (var-get essence-pool)))
            true)
        (try! (nft-mint? power-rune rune-id tx-sender))
        (map-set rune-codex rune-id {
            sigil: sigil,
            spell: spell, 
            element: element,
            power: power
        })
        (update-owner-rune-tally tx-sender 1)
        (var-set last-rune-id rune-id)
        (ok rune-id)))

;; Bind rune NFT (enhanced with seal check)
(define-public (bind-rune (rune-id uint) (sender principal) (recipient principal))
    (begin
        (asserts! (var-get forge-active) err-forge-dormant)
        (asserts! (not (is-rune-seal-active rune-id)) err-bind-blocked)
        (asserts! (or (is-rune-owner rune-id tx-sender) 
                     (is-bind-allowed sender tx-sender)
                     (is-rune-proxy rune-id tx-sender))
                 err-not-rune-owner)
        (update-owner-rune-tally sender -1)
        (update-owner-rune-tally recipient 1)
        (map-delete rune-proxies rune-id)
        (nft-transfer? power-rune rune-id sender recipient)))

;; Safe bind with memo
(define-public (safe-bind-rune (rune-id uint) (sender principal) (recipient principal) (memo (buff 34)))
    (begin
        (try! (bind-rune rune-id sender recipient))
        (print memo)
        (ok true)))

;; Authorize specific rune
(define-public (authorize-rune-binder (rune-id uint) (delegate principal))
    (let ((owner (unwrap! (nft-get-owner? power-rune rune-id) err-rune-not-forged)))
        (asserts! (is-eq tx-sender owner) err-not-rune-owner)
        (ok (map-set rune-proxies rune-id delegate))))

;; Set bind authorization
(define-public (set-bind-auth (binder principal) (authorized bool))
    (ok (map-set bind-rights {owner: tx-sender, binder: binder} authorized)))

;; Shatter rune
(define-public (shatter-rune (rune-id uint))
    (let ((owner (unwrap! (nft-get-owner? power-rune rune-id) err-rune-not-forged)))
        (asserts! (is-eq tx-sender owner) err-not-rune-owner)
        (asserts! (not (is-rune-seal-active rune-id)) err-bind-blocked)
        (update-owner-rune-tally owner -1)
        (map-delete rune-codex rune-id)
        (map-delete rune-proxies rune-id)
        (map-delete rune-value rune-id)
        (map-delete rune-seal rune-id)
        (nft-burn? power-rune rune-id owner)))

;; Marketplace functions
(define-public (list-rune (rune-id uint) (price uint))
    (let ((owner (unwrap! (nft-get-owner? power-rune rune-id) err-rune-not-forged)))
        (asserts! (is-eq tx-sender owner) err-not-rune-owner)
        (asserts! (> price u0) err-invalid-tribute)
        (ok (map-set rune-value rune-id price))))

(define-public (unlist-rune (rune-id uint))
    (let ((owner (unwrap! (nft-get-owner? power-rune rune-id) err-rune-not-forged)))
        (asserts! (is-eq tx-sender owner) err-not-rune-owner)
        (ok (map-delete rune-value rune-id))))

(define-public (buy-rune (rune-id uint))
    (let 
        (
            (owner (unwrap! (nft-get-owner? power-rune rune-id) err-rune-not-forged))
            (sale-price (unwrap! (map-get? rune-value rune-id) err-rune-not-forged))
            (tribute-fee (calculate-tribute sale-price))
            (owner-payment (- sale-price tribute-fee))
        )
        (asserts! (not (is-eq tx-sender owner)) err-not-rune-owner)
        (try! (stx-transfer? tribute-fee tx-sender (var-get essence-pool)))
        (try! (stx-transfer? owner-payment tx-sender owner))
        (try! (bind-rune rune-id owner tx-sender))
        (map-delete rune-value rune-id)
        (ok true)))

;; Admin functions

(define-public (close-forge)
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (ok (var-set forge-active false))))

(define-public (open-forge)
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (ok (var-set forge-active true))))

(define-public (set-essence-cost (new-cost uint))
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (ok (var-set essence-cost new-cost))))

(define-public (add-forge-adept (user principal))
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (ok (map-set forge-adepts user true))))

(define-public (remove-forge-adept (user principal))
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (ok (map-delete forge-adepts user))))

(define-public (batch-add-adepts (users (list 50 principal)))
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (ok (map add-forge-adept-helper users))))

(define-public (activate-seal (rune-id uint))
    (let ((owner (unwrap! (nft-get-owner? power-rune rune-id) err-rune-not-forged)))
        (asserts! (is-eq tx-sender owner) err-not-rune-owner)
        (ok (map-set rune-seal rune-id true))))

(define-public (deactivate-seal (rune-id uint))
    (let ((owner (unwrap! (nft-get-owner? power-rune rune-id) err-rune-not-forged)))
        (asserts! (is-eq tx-sender owner) err-not-rune-owner)
        (ok (map-delete rune-seal rune-id))))

(define-public (set-tribute-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (asserts! (<= new-rate u2000) err-invalid-tribute)
        (ok (var-set tribute-rate new-rate))))

(define-public (set-essence-pool (new-pool principal))
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (ok (var-set essence-pool new-pool))))

(define-public (emergency-withdraw)
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (let ((balance (stx-get-balance (as-contract tx-sender))))
            (if (> balance u0)
                (match (stx-transfer? balance (as-contract tx-sender) forge-master)
                    success (ok balance)
                    error (err error))
                (ok u0)))))

(define-public (set-forge-base-uri (new-uri (string-ascii 256)))
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (asserts! (not (var-get forge-locked)) err-forge-locked)
        (ok (var-set forge-base-uri new-uri))))

(define-public (lock-forge)
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (ok (var-set forge-locked true))))

(define-public (set-max-runes (new-max uint))
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (ok (var-set max-runes new-max))))

(define-public (batch-forge (recipient principal) (count uint) (base-sigil (string-ascii 50)) (spell (string-ascii 256)) (element (string-ascii 256)))
    (begin
        (asserts! (is-eq tx-sender forge-master) err-master-only)
        (asserts! (<= count u10) err-batch-overflow)
        (asserts! (<= (+ (var-get last-rune-id) count) (var-get max-runes)) err-max-runes-reached)
        (fold batch-forge-fold (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) {
            recipient: recipient,
            base-sigil: base-sigil,
            spell: spell,
            element: element,
            count: count,
            current: u0,
            success: true
        })
        (ok count)))

(define-private (batch-forge-fold (n uint) (data {recipient: principal, base-sigil: (string-ascii 50), spell: (string-ascii 256), element: (string-ascii 256), count: uint, current: uint, success: bool}))
    (if (and (get success data) (<= (+ (get current data) u1) (get count data)))
        (let ((rune-sigil (default-to "Rune" (as-max-len? (concat (get base-sigil data) " ") u64))))
            (match (forge-rune (get recipient data) rune-sigil (get spell data) (get element data) "")
                success (merge data {current: (+ (get current data) u1)})
                error (merge data {success: false})))
        data))

;; Initialize contract
(begin
    (print "RuneForge NFT contract deployed successfully")
    (print {forge-master: forge-master, max-runes: (var-get max-runes)}))