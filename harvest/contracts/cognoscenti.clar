;; Cognoscenti Harvest Protocol
;; Decentralized intelligence gathering with merit-based remuneration

;; Constants
(define-constant protocol-sovereign tx-sender)
(define-constant err-sovereign-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-expedition-inactive (err u105))
(define-constant err-already-submitted (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-invalid-status (err u108))
(define-constant err-no-submissions (err u109))
(define-constant err-already-validated (err u110))

;; Data Variables
(define-data-var expedition-nonce uint u0)
(define-data-var chronicle-nonce uint u0)
(define-data-var protocol-levy-percent uint u5) ;; 5% protocol levy

;; Data Maps
(define-map expeditions
  uint
  {
    orchestrator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    bounty-per-chronicle: uint,
    total-endowment: uint,
    remaining-endowment: uint,
    min-chronicles: uint,
    max-chronicles: uint,
    current-chronicles: uint,
    is-active: bool,
    created-at: uint,
    expires-at: uint
  }
)

(define-map chronicles
  uint
  {
    expedition-id: uint,
    scribe: principal,
    data-hash: (string-ascii 64),
    ipfs-cid: (string-ascii 100),
    submitted-at: uint,
    is-validated: bool,
    is-approved: bool,
    adjudicator: (optional principal),
    bounty-paid: bool
  }
)

(define-map expedition-scribes
  {expedition-id: uint, scribe: principal}
  {chronicle-count: uint, total-accrued: uint}
)

(define-map scribe-prestige
  principal
  {total-chronicles: uint, approved-chronicles: uint, total-accrued: uint}
)

;; Read-only functions
(define-read-only (get-expedition (expedition-id uint))
  (map-get? expeditions expedition-id)
)

(define-read-only (get-chronicle (chronicle-id uint))
  (map-get? chronicles chronicle-id)
)

(define-read-only (get-scribe-metrics (expedition-id uint) (scribe principal))
  (default-to {chronicle-count: u0, total-accrued: u0}
    (map-get? expedition-scribes {expedition-id: expedition-id, scribe: scribe}))
)

(define-read-only (get-scribe-prestige (scribe principal))
  (default-to {total-chronicles: u0, approved-chronicles: u0, total-accrued: u0}
    (map-get? scribe-prestige scribe))
)

(define-read-only (get-expedition-nonce)
  (var-get expedition-nonce)
)

(define-read-only (get-chronicle-nonce)
  (var-get chronicle-nonce)
)

(define-read-only (calculate-bounty (expedition-id uint))
  (match (map-get? expeditions expedition-id)
    expedition
    (let ((levy (/ (* (get bounty-per-chronicle expedition) (var-get protocol-levy-percent)) u100)))
      (ok {gross-bounty: (get bounty-per-chronicle expedition), 
           protocol-levy: levy, 
           net-bounty: (- (get bounty-per-chronicle expedition) levy)}))
    err-not-found)
)

;; Public functions
(define-public (initiate-expedition 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (bounty-per-chronicle uint)
  (min-chronicles uint)
  (max-chronicles uint)
  (duration-blocks uint))
  (let
    (
      (expedition-id (+ (var-get expedition-nonce) u1))
      (total-endowment (* bounty-per-chronicle max-chronicles))
      (expires-at (+ block-height duration-blocks))
    )
    (asserts! (> bounty-per-chronicle u0) err-invalid-amount)
    (asserts! (> max-chronicles min-chronicles) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-amount)
    (try! (stx-transfer? total-endowment tx-sender (as-contract tx-sender)))
    (map-set expeditions expedition-id {
      orchestrator: tx-sender,
      title: title,
      description: description,
      bounty-per-chronicle: bounty-per-chronicle,
      total-endowment: total-endowment,
      remaining-endowment: total-endowment,
      min-chronicles: min-chronicles,
      max-chronicles: max-chronicles,
      current-chronicles: u0,
      is-active: true,
      created-at: block-height,
      expires-at: expires-at
    })
    (var-set expedition-nonce expedition-id)
    (ok expedition-id))
)

(define-public (inscribe-chronicle 
  (expedition-id uint)
  (data-hash (string-ascii 64))
  (ipfs-cid (string-ascii 100)))
  (let
    (
      (expedition (unwrap! (map-get? expeditions expedition-id) err-not-found))
      (chronicle-id (+ (var-get chronicle-nonce) u1))
      (scribe-metrics (get-scribe-metrics expedition-id tx-sender))
    )
    (asserts! (get is-active expedition) err-expedition-inactive)
    (asserts! (< block-height (get expires-at expedition)) err-expedition-inactive)
    (asserts! (< (get current-chronicles expedition) (get max-chronicles expedition)) err-invalid-amount)
    (asserts! (> (len data-hash) u0) err-invalid-amount)
    (asserts! (> (len ipfs-cid) u0) err-invalid-amount)
    
    (map-set chronicles chronicle-id {
      expedition-id: expedition-id,
      scribe: tx-sender,
      data-hash: data-hash,
      ipfs-cid: ipfs-cid,
      submitted-at: block-height,
      is-validated: false,
      is-approved: false,
      adjudicator: none,
      bounty-paid: false
    })
    
    (map-set expeditions expedition-id 
      (merge expedition {current-chronicles: (+ (get current-chronicles expedition) u1)}))
    
    (map-set expedition-scribes {expedition-id: expedition-id, scribe: tx-sender}
      {chronicle-count: (+ (get chronicle-count scribe-metrics) u1),
       total-accrued: (get total-accrued scribe-metrics)})
    
    (let ((scribe-rep (get-scribe-prestige tx-sender)))
      (map-set scribe-prestige tx-sender
        (merge scribe-rep {total-chronicles: (+ (get total-chronicles scribe-rep) u1)})))
    
    (var-set chronicle-nonce chronicle-id)
    (ok chronicle-id))
)

(define-public (adjudicate-chronicle (chronicle-id uint) (approve bool))
  (let
    (
      (chronicle (unwrap! (map-get? chronicles chronicle-id) err-not-found))
      (expedition (unwrap! (map-get? expeditions (get expedition-id chronicle)) err-not-found))
    )
    (asserts! (is-eq tx-sender (get orchestrator expedition)) err-unauthorized)
    (asserts! (not (get is-validated chronicle)) err-already-validated)
    
    (map-set chronicles chronicle-id
      (merge chronicle {
        is-validated: true,
        is-approved: approve,
        adjudicator: (some tx-sender)
      }))
    
    (if approve
      (begin
        (let ((scribe-rep (get-scribe-prestige (get scribe chronicle))))
          (map-set scribe-prestige (get scribe chronicle)
            (merge scribe-rep {approved-chronicles: (+ (get approved-chronicles scribe-rep) u1)})))
        (ok true))
      (ok true)))
)

(define-public (claim-bounty (chronicle-id uint))
  (let
    (
      (chronicle (unwrap! (map-get? chronicles chronicle-id) err-not-found))
      (expedition (unwrap! (map-get? expeditions (get expedition-id chronicle)) err-not-found))
      (bounty-calc (unwrap! (calculate-bounty (get expedition-id chronicle)) err-invalid-amount))
      (net-bounty (get net-bounty bounty-calc))
      (protocol-levy (get protocol-levy bounty-calc))
    )
    (asserts! (is-eq tx-sender (get scribe chronicle)) err-unauthorized)
    (asserts! (get is-validated chronicle) err-invalid-status)
    (asserts! (get is-approved chronicle) err-invalid-status)
    (asserts! (not (get bounty-paid chronicle)) err-already-exists)
    (asserts! (>= (get remaining-endowment expedition) (get bounty-per-chronicle expedition)) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? net-bounty tx-sender (get scribe chronicle))))
    (try! (as-contract (stx-transfer? protocol-levy tx-sender protocol-sovereign)))
    
    (map-set chronicles chronicle-id (merge chronicle {bounty-paid: true}))
    (map-set expeditions (get expedition-id chronicle)
      (merge expedition {remaining-endowment: (- (get remaining-endowment expedition) (get bounty-per-chronicle expedition))}))
    
    (let 
      (
        (scribe-metrics (get-scribe-metrics (get expedition-id chronicle) (get scribe chronicle)))
        (scribe-rep (get-scribe-prestige (get scribe chronicle)))
      )
      (map-set expedition-scribes 
        {expedition-id: (get expedition-id chronicle), scribe: (get scribe chronicle)}
        {chronicle-count: (get chronicle-count scribe-metrics),
         total-accrued: (+ (get total-accrued scribe-metrics) net-bounty)})
      (map-set scribe-prestige (get scribe chronicle)
        (merge scribe-rep {total-accrued: (+ (get total-accrued scribe-rep) net-bounty)})))
    
    (ok net-bounty))
)

(define-public (terminate-expedition (expedition-id uint))
  (let
    (
      (expedition (unwrap! (map-get? expeditions expedition-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get orchestrator expedition)) err-unauthorized)
    (asserts! (get is-active expedition) err-expedition-inactive)
    
    (map-set expeditions expedition-id (merge expedition {is-active: false}))
    
    (if (> (get remaining-endowment expedition) u0)
      (as-contract (stx-transfer? (get remaining-endowment expedition) tx-sender (get orchestrator expedition)))
      (ok true)))
)

(define-public (set-protocol-levy (new-levy uint))
  (begin
    (asserts! (is-eq tx-sender protocol-sovereign) err-sovereign-only)
    (asserts! (<= new-levy u20) err-invalid-amount)
    (var-set protocol-levy-percent new-levy)
    (ok true))
)

(define-public (emergency-reclamation (expedition-id uint))
  (let
    (
      (expedition (unwrap! (map-get? expeditions expedition-id) err-not-found))
    )
    (asserts! (is-eq tx-sender protocol-sovereign) err-sovereign-only)
    (asserts! (> (get remaining-endowment expedition) u0) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? (get remaining-endowment expedition) tx-sender protocol-sovereign)))
    (map-set expeditions expedition-id (merge expedition {remaining-endowment: u0, is-active: false}))
    (ok true))
)