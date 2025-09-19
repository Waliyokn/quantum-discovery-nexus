;; holographic-mind-vault

;; =========================================
;; Protocol Configuration Parameters  
;; =========================================
;; Primary nexus administrator designation
(define-constant NEXUS-ADMINISTRATOR tx-sender)

;; Protocol Error Response Codes
(define-constant ERROR-ACCESS-DENIED-UNAUTHORIZED (err u305))
(define-constant ERROR-DISCOVERY-RECORD-NOT-FOUND (err u301))
(define-constant ERROR-DUPLICATE-DISCOVERY-ENTRY (err u302))
(define-constant ERROR-INVALID-DISCOVERY-TITLE (err u303))
(define-constant ERROR-MAGNITUDE-VALUE-OUT-OF-RANGE (err u304))
(define-constant ERROR-VIEWING-PERMISSIONS-ABSENT (err u308))
(define-constant ERROR-INVALID-KNOWLEDGE-TRANSFER-TARGET (err u306))
(define-constant ERROR-RESTRICTED-ADMINISTRATOR-OPERATION (err u307))

;; =========================================
;; Memory Storage Architecture
;; =========================================
;; Sequential discovery identification tracker
(define-data-var global-discovery-sequence uint u0)

;; Core repository for quantum discovery records
(define-map nexus-discovery-vault
  { discovery-id: uint }
  {
    discovery-name: (string-ascii 64),
    original-researcher: principal,
    impact-magnitude: uint,
    timestamp-recorded: uint,
    research-summary: (string-ascii 128),
    field-classifications: (list 10 (string-ascii 32))
  }
)

;; Access control matrix for discovery viewing
(define-map viewing-access-matrix
  { discovery-id: uint, viewer: principal }
  { access-granted: bool }
)

;; =========================================
;; Internal Validation Support Functions
;; =========================================
;; Confirms existence of discovery record in vault
(define-private (record-exists-in-vault? (discovery-id uint))
  (is-some (map-get? nexus-discovery-vault { discovery-id: discovery-id }))
)

;; Validates researcher ownership of discovery
(define-private (confirm-researcher-ownership? (discovery-id uint) (researcher principal))
  (match (map-get? nexus-discovery-vault { discovery-id: discovery-id })
    discovery-data (is-eq (get original-researcher discovery-data) researcher)
    false
  )
)

;; Performs string length boundary validation
(define-private (check-string-boundaries (input-string (string-ascii 64)) (minimum-chars uint) (maximum-chars uint))
  (and 
    (>= (len input-string) minimum-chars)
    (<= (len input-string) maximum-chars)
  )
)

;; Advances global counter and returns previous value
(define-private (advance-sequence-counter)
  (let ((current-sequence (var-get global-discovery-sequence)))
    (var-set global-discovery-sequence (+ current-sequence u1))
    (ok current-sequence)
  )
)

;; Extracts magnitude rating from discovery record
(define-private (extract-discovery-magnitude (discovery-id uint))
  (default-to u0 
    (get impact-magnitude 
      (map-get? nexus-discovery-vault { discovery-id: discovery-id })
    )
  )
)

;; Validates individual field classification format
(define-private (check-field-classification? (classification (string-ascii 32)))
  (and 
    (> (len classification) u0)
    (< (len classification) u33)
  )
)

;; Validates complete field classification list
(define-private (validate-classification-list? (classifications (list 10 (string-ascii 32))))
  (and
    (> (len classifications) u0)
    (<= (len classifications) u10)
    (is-eq (len (filter check-field-classification? classifications)) (len classifications))
  )
)

;; =========================================
;; Core Protocol Interface Functions
;; =========================================
;; Archives new quantum discovery in nexus vault
(define-public (archive-quantum-discovery (discovery-name (string-ascii 64)) (impact-magnitude uint) (research-summary (string-ascii 128)) (field-classifications (list 10 (string-ascii 32))))
  (let
    (
      (next-discovery-sequence (+ (var-get global-discovery-sequence) u1))
    )
    ;; Execute comprehensive parameter validation
    (asserts! (and (> (len discovery-name) u0) (< (len discovery-name) u65)) ERROR-INVALID-DISCOVERY-TITLE)
    (asserts! (and (> impact-magnitude u0) (< impact-magnitude u1000000000)) ERROR-MAGNITUDE-VALUE-OUT-OF-RANGE)
    (asserts! (and (> (len research-summary) u0) (< (len research-summary) u129)) ERROR-INVALID-DISCOVERY-TITLE)
    (asserts! (validate-classification-list? field-classifications) ERROR-INVALID-DISCOVERY-TITLE)

    ;; Store discovery record in primary vault
    (map-insert nexus-discovery-vault
      { discovery-id: next-discovery-sequence }
      {
        discovery-name: discovery-name,
        original-researcher: tx-sender,
        impact-magnitude: impact-magnitude,
        timestamp-recorded: block-height,
        research-summary: research-summary,
        field-classifications: field-classifications
      }
    )

    ;; Establish viewing privileges for original researcher
    (map-insert viewing-access-matrix
      { discovery-id: next-discovery-sequence, viewer: tx-sender }
      { access-granted: true }
    )

    ;; Update global sequence tracker
    (var-set global-discovery-sequence next-discovery-sequence)
    (ok next-discovery-sequence)
  )
)

;; Retrieves research summary from discovery vault
(define-public (retrieve-research-summary (discovery-id uint))
  (let
    (
      (discovery-data (unwrap! (map-get? nexus-discovery-vault { discovery-id: discovery-id }) ERROR-DISCOVERY-RECORD-NOT-FOUND))
    )
    (ok (get research-summary discovery-data))
  )
)

;; Confirms viewer access privileges for specific discovery
(define-public (validate-viewer-access (discovery-id uint) (viewer principal))
  (let
    (
      (access-record (map-get? viewing-access-matrix { discovery-id: discovery-id, viewer: viewer }))
    )
    (ok (is-some access-record))
  )
)

;; Calculates total field classifications for discovery
(define-public (enumerate-discovery-fields (discovery-id uint))
  (let
    (
      (discovery-data (unwrap! (map-get? nexus-discovery-vault { discovery-id: discovery-id }) ERROR-DISCOVERY-RECORD-NOT-FOUND))
    )
    (ok (len (get field-classifications discovery-data)))
  )
)

;; Validates discovery name format specifications
(define-public (check-name-format-compliance (discovery-name (string-ascii 64)))
  (ok (and (> (len discovery-name) u0) (<= (len discovery-name) u64)))
)

;; Reassigns discovery ownership to different researcher
(define-public (reassign-discovery-ownership (discovery-id uint) (target-researcher principal))
  (let
    (
      (discovery-data (unwrap! (map-get? nexus-discovery-vault { discovery-id: discovery-id }) ERROR-DISCOVERY-RECORD-NOT-FOUND))
    )
    (asserts! (record-exists-in-vault? discovery-id) ERROR-DISCOVERY-RECORD-NOT-FOUND)
    (asserts! (is-eq (get original-researcher discovery-data) tx-sender) ERROR-ACCESS-DENIED-UNAUTHORIZED)

    ;; Execute ownership transfer operation
    (map-set nexus-discovery-vault
      { discovery-id: discovery-id }
      (merge discovery-data { original-researcher: target-researcher })
    )
    (ok true)
  )
)

;; Modifies existing discovery record with updated parameters
(define-public (modify-discovery-metadata (discovery-id uint) (updated-name (string-ascii 64)) (updated-magnitude uint) (updated-summary (string-ascii 128)) (updated-classifications (list 10 (string-ascii 32))))
  (let
    (
      (discovery-data (unwrap! (map-get? nexus-discovery-vault { discovery-id: discovery-id }) ERROR-DISCOVERY-RECORD-NOT-FOUND))
    )
    ;; Verify permissions and validate updated parameters
    (asserts! (record-exists-in-vault? discovery-id) ERROR-DISCOVERY-RECORD-NOT-FOUND)
    (asserts! (is-eq (get original-researcher discovery-data) tx-sender) ERROR-ACCESS-DENIED-UNAUTHORIZED)
    (asserts! (and (> (len updated-name) u0) (< (len updated-name) u65)) ERROR-INVALID-DISCOVERY-TITLE)
    (asserts! (and (> updated-magnitude u0) (< updated-magnitude u1000000000)) ERROR-MAGNITUDE-VALUE-OUT-OF-RANGE)
    (asserts! (and (> (len updated-summary) u0) (< (len updated-summary) u129)) ERROR-INVALID-DISCOVERY-TITLE)
    (asserts! (validate-classification-list? updated-classifications) ERROR-INVALID-DISCOVERY-TITLE)

    ;; Execute comprehensive record update operation
    (map-set nexus-discovery-vault
      { discovery-id: discovery-id }
      (merge discovery-data { 
        discovery-name: updated-name, 
        impact-magnitude: updated-magnitude, 
        research-summary: updated-summary, 
        field-classifications: updated-classifications 
      })
    )
    (ok true)
  )
)

;; Purges discovery record from quantum nexus permanently
(define-public (purge-discovery-record (discovery-id uint))
  (let
    (
      (discovery-data (unwrap! (map-get? nexus-discovery-vault { discovery-id: discovery-id }) ERROR-DISCOVERY-RECORD-NOT-FOUND))
    )
    (asserts! (record-exists-in-vault? discovery-id) ERROR-DISCOVERY-RECORD-NOT-FOUND)
    (asserts! (is-eq (get original-researcher discovery-data) tx-sender) ERROR-ACCESS-DENIED-UNAUTHORIZED)

    ;; Execute permanent discovery record elimination
    (map-delete nexus-discovery-vault { discovery-id: discovery-id })
    (ok true)
  )
)

