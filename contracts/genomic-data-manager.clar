;; Precision Medicine Platform - Genomic Data Manager
;; This contract manages secure storage and access control for genomic data
;; with privacy-preserving features for precision medicine applications

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-INVALID-DATA (err u400))
(define-constant ERR-DATA-EXISTS (err u409))
(define-constant ERR-DATA-NOT-FOUND (err u404))
(define-constant ERR-CONSENT-REQUIRED (err u403))
(define-constant ERR-INVALID-SIGNATURE (err u402))
(define-constant ERR-EXPIRED-CONSENT (err u410))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data structures for genomic information
(define-map genomic-profiles
    { patient-id: uint }
    {
        data-hash: (buff 32),
        encryption-key-hash: (buff 32),
        created-at: uint,
        updated-at: uint,
        access-level: (string-ascii 20),
        data-type: (string-ascii 50),
        version: uint
    }
)

;; Access control and permissions
(define-map access-permissions
    { patient-id: uint, requester: principal }
    {
        granted: bool,
        access-type: (string-ascii 30),
        granted-at: uint,
        expires-at: uint,
        purpose: (string-ascii 100)
    }
)

;; Research consent tracking
(define-map research-consent
    { patient-id: uint, study-id: (string-ascii 50) }
    {
        consented: bool,
        consent-date: uint,
        consent-expiry: uint,
        consent-scope: (string-ascii 200),
        withdrawal-allowed: bool
    }
)

;; Healthcare provider registrations
(define-map healthcare-providers
    { provider: principal }
    {
        verified: bool,
        license-number: (string-ascii 50),
        specialization: (string-ascii 100),
        registered-at: uint,
        active: bool
    }
)

;; Clinical trial information
(define-map clinical-trials
    { trial-id: (string-ascii 50) }
    {
        sponsor: principal,
        title: (string-ascii 200),
        phase: (string-ascii 10),
        target-condition: (string-ascii 100),
        eligibility-criteria: (string-ascii 500),
        active: bool,
        created-at: uint
    }
)

;; Patient genomic markers for trial matching
(define-map genomic-markers
    { patient-id: uint, marker-type: (string-ascii 50) }
    {
        marker-value: (string-ascii 100),
        confidence-score: uint,
        verified: bool,
        lab-certification: (string-ascii 100)
    }
)

;; Treatment recommendations based on genomic data
(define-map treatment-recommendations
    { patient-id: uint, recommendation-id: uint }
    {
        treatment-type: (string-ascii 100),
        drug-interaction-score: uint,
        efficacy-prediction: uint,
        side-effect-risk: uint,
        recommended-dosage: (string-ascii 50),
        evidence-level: (string-ascii 20),
        created-by: principal,
        created-at: uint
    }
)

;; Audit trail for all data access
(define-map access-audit
    { audit-id: uint }
    {
        patient-id: uint,
        accessor: principal,
        access-type: (string-ascii 50),
        timestamp: uint,
        purpose: (string-ascii 200),
        approved: bool
    }
)

;; Counter for generating unique IDs
(define-data-var next-audit-id uint u1)
(define-data-var next-recommendation-id uint u1)

;; Patient data registration and management
(define-public (register-genomic-profile
    (patient-id uint)
    (data-hash (buff 32))
    (encryption-key-hash (buff 32))
    (access-level (string-ascii 20))
    (data-type (string-ascii 50)))
    (begin
        (asserts! (is-eq tx-sender (unwrap! (get-patient-principal patient-id) ERR-NOT-AUTHORIZED)) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? genomic-profiles { patient-id: patient-id })) ERR-DATA-EXISTS)
        
        (map-set genomic-profiles
            { patient-id: patient-id }
            {
                data-hash: data-hash,
                encryption-key-hash: encryption-key-hash,
                created-at: block-height,
                updated-at: block-height,
                access-level: access-level,
                data-type: data-type,
                version: u1
            }
        )
        (ok patient-id)
    )
)

;; Healthcare provider verification
(define-public (register-healthcare-provider
    (license-number (string-ascii 50))
    (specialization (string-ascii 100)))
    (begin
        (asserts! (is-none (map-get? healthcare-providers { provider: tx-sender })) ERR-DATA-EXISTS)
        
        (map-set healthcare-providers
            { provider: tx-sender }
            {
                verified: false,
                license-number: license-number,
                specialization: specialization,
                registered-at: block-height,
                active: true
            }
        )
        (ok tx-sender)
    )
)

;; Admin function to verify healthcare providers
(define-public (verify-healthcare-provider (provider principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        
        (match (map-get? healthcare-providers { provider: provider })
            provider-data 
            (begin
                (map-set healthcare-providers
                    { provider: provider }
                    (merge provider-data { verified: true })
                )
                (ok provider)
            )
            ERR-DATA-NOT-FOUND
        )
    )
)

;; Grant access permissions
(define-public (grant-access-permission
    (patient-id uint)
    (requester principal)
    (access-type (string-ascii 30))
    (duration-blocks uint)
    (purpose (string-ascii 100)))
    (begin
        (asserts! (is-eq tx-sender (unwrap! (get-patient-principal patient-id) ERR-NOT-AUTHORIZED)) ERR-NOT-AUTHORIZED)
        (asserts! (is-some (map-get? healthcare-providers { provider: requester })) ERR-NOT-AUTHORIZED)
        
        (map-set access-permissions
            { patient-id: patient-id, requester: requester }
            {
                granted: true,
                access-type: access-type,
                granted-at: block-height,
                expires-at: (+ block-height duration-blocks),
                purpose: purpose
            }
        )
        
        ;; Log audit trail
        (let ((audit-id (var-get next-audit-id)))
            (map-set access-audit
                { audit-id: audit-id }
                {
                    patient-id: patient-id,
                    accessor: requester,
                    access-type: "permission-granted",
                    timestamp: block-height,
                    purpose: purpose,
                    approved: true
                }
            )
            (var-set next-audit-id (+ audit-id u1))
        )
        
        (ok true)
    )
)

;; Clinical trial registration
(define-public (register-clinical-trial
    (trial-id (string-ascii 50))
    (title (string-ascii 200))
    (phase (string-ascii 10))
    (target-condition (string-ascii 100))
    (eligibility-criteria (string-ascii 500)))
    (begin
        (asserts! (is-some (map-get? healthcare-providers { provider: tx-sender })) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? clinical-trials { trial-id: trial-id })) ERR-DATA-EXISTS)
        
        (map-set clinical-trials
            { trial-id: trial-id }
            {
                sponsor: tx-sender,
                title: title,
                phase: phase,
                target-condition: target-condition,
                eligibility-criteria: eligibility-criteria,
                active: true,
                created-at: block-height
            }
        )
        (ok trial-id)
    )
)

;; Research consent management
(define-public (provide-research-consent
    (patient-id uint)
    (study-id (string-ascii 50))
    (consent-duration-blocks uint)
    (consent-scope (string-ascii 200)))
    (begin
        (asserts! (is-eq tx-sender (unwrap! (get-patient-principal patient-id) ERR-NOT-AUTHORIZED)) ERR-NOT-AUTHORIZED)
        
        (map-set research-consent
            { patient-id: patient-id, study-id: study-id }
            {
                consented: true,
                consent-date: block-height,
                consent-expiry: (+ block-height consent-duration-blocks),
                consent-scope: consent-scope,
                withdrawal-allowed: true
            }
        )
        (ok true)
    )
)

;; Add genomic markers for precision matching
(define-public (add-genomic-marker
    (patient-id uint)
    (marker-type (string-ascii 50))
    (marker-value (string-ascii 100))
    (confidence-score uint)
    (lab-certification (string-ascii 100)))
    (begin
        (asserts! (has-data-access patient-id tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (<= confidence-score u100) ERR-INVALID-DATA)
        
        (map-set genomic-markers
            { patient-id: patient-id, marker-type: marker-type }
            {
                marker-value: marker-value,
                confidence-score: confidence-score,
                verified: true,
                lab-certification: lab-certification
            }
        )
        (ok true)
    )
)

;; Generate treatment recommendations
(define-public (create-treatment-recommendation
    (patient-id uint)
    (treatment-type (string-ascii 100))
    (drug-interaction-score uint)
    (efficacy-prediction uint)
    (side-effect-risk uint)
    (recommended-dosage (string-ascii 50))
    (evidence-level (string-ascii 20)))
    (begin
        (asserts! (has-data-access patient-id tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (<= drug-interaction-score u100) ERR-INVALID-DATA)
        (asserts! (<= efficacy-prediction u100) ERR-INVALID-DATA)
        (asserts! (<= side-effect-risk u100) ERR-INVALID-DATA)
        
        (let ((recommendation-id (var-get next-recommendation-id)))
            (map-set treatment-recommendations
                { patient-id: patient-id, recommendation-id: recommendation-id }
                {
                    treatment-type: treatment-type,
                    drug-interaction-score: drug-interaction-score,
                    efficacy-prediction: efficacy-prediction,
                    side-effect-risk: side-effect-risk,
                    recommended-dosage: recommended-dosage,
                    evidence-level: evidence-level,
                    created-by: tx-sender,
                    created-at: block-height
                }
            )
            (var-set next-recommendation-id (+ recommendation-id u1))
            (ok recommendation-id)
        )
    )
)

;; Withdraw consent
(define-public (withdraw-consent
    (patient-id uint)
    (study-id (string-ascii 50)))
    (begin
        (asserts! (is-eq tx-sender (unwrap! (get-patient-principal patient-id) ERR-NOT-AUTHORIZED)) ERR-NOT-AUTHORIZED)
        
        (match (map-get? research-consent { patient-id: patient-id, study-id: study-id })
            consent-data 
            (begin
                (map-set research-consent
                    { patient-id: patient-id, study-id: study-id }
                    (merge consent-data { consented: false })
                )
                (ok true)
            )
            ERR-DATA-NOT-FOUND
        )
    )
)

;; Helper function to check data access permissions
(define-private (has-data-access (patient-id uint) (requester principal))
    (match (map-get? access-permissions { patient-id: patient-id, requester: requester })
        permission-data (and 
            (get granted permission-data)
            (< block-height (get expires-at permission-data))
        )
        false
    )
)

;; Helper function to get patient principal (simplified for demo)
(define-private (get-patient-principal (patient-id uint))
    (if (> patient-id u0)
        (some tx-sender)
        none
    )
)

;; Read-only functions for querying data
(define-read-only (get-genomic-profile (patient-id uint))
    (map-get? genomic-profiles { patient-id: patient-id })
)

(define-read-only (get-access-permission (patient-id uint) (requester principal))
    (map-get? access-permissions { patient-id: patient-id, requester: requester })
)

(define-read-only (get-research-consent (patient-id uint) (study-id (string-ascii 50)))
    (map-get? research-consent { patient-id: patient-id, study-id: study-id })
)

(define-read-only (get-healthcare-provider (provider principal))
    (map-get? healthcare-providers { provider: provider })
)

(define-read-only (get-clinical-trial (trial-id (string-ascii 50)))
    (map-get? clinical-trials { trial-id: trial-id })
)

(define-read-only (get-genomic-marker (patient-id uint) (marker-type (string-ascii 50)))
    (map-get? genomic-markers { patient-id: patient-id, marker-type: marker-type })
)

(define-read-only (get-treatment-recommendation (patient-id uint) (recommendation-id uint))
    (map-get? treatment-recommendations { patient-id: patient-id, recommendation-id: recommendation-id })
)

(define-read-only (get-audit-record (audit-id uint))
    (map-get? access-audit { audit-id: audit-id })
)

;; Emergency access for critical healthcare situations
(define-public (emergency-access
    (patient-id uint)
    (emergency-justification (string-ascii 200)))
    (begin
        (asserts! (is-some (map-get? healthcare-providers { provider: tx-sender })) ERR-NOT-AUTHORIZED)
        
        ;; Log emergency access
        (let ((audit-id (var-get next-audit-id)))
            (map-set access-audit
                { audit-id: audit-id }
                {
                    patient-id: patient-id,
                    accessor: tx-sender,
                    access-type: "emergency-access",
                    timestamp: block-height,
                    purpose: emergency-justification,
                    approved: true
                }
            )
            (var-set next-audit-id (+ audit-id u1))
            (ok audit-id)
        )
    )
)
