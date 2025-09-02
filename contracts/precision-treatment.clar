;; Precision Medicine Platform - Treatment Optimization Engine
;; This contract handles personalized treatment recommendations, outcome tracking,
;; and effectiveness measurement for precision medicine applications

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-INVALID-DATA (err u400))
(define-constant ERR-TREATMENT-NOT-FOUND (err u404))
(define-constant ERR-OUTCOME-EXISTS (err u409))
(define-constant ERR-INVALID-SCORE (err u422))
(define-constant ERR-INSUFFICIENT-DATA (err u422))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Treatment protocol definitions
(define-map treatment-protocols
    { protocol-id: (string-ascii 50) }
    {
        name: (string-ascii 200),
        target-conditions: (list 10 (string-ascii 100)),
        genomic-requirements: (string-ascii 500),
        drug-combinations: (list 5 (string-ascii 100)),
        success-rate: uint,
        side-effect-profile: (string-ascii 300),
        evidence-level: (string-ascii 20),
        created-by: principal,
        active: bool
    }
)

;; Personalized treatment plans
(define-map treatment-plans
    { patient-id: uint, plan-id: uint }
    {
        protocol-id: (string-ascii 50),
        personalization-factors: (string-ascii 400),
        custom-dosages: (list 5 (string-ascii 50)),
        monitoring-schedule: (string-ascii 300),
        expected-duration: uint,
        risk-assessment: uint,
        created-by: principal,
        created-at: uint,
        status: (string-ascii 20)
    }
)

;; Treatment outcomes and effectiveness tracking
(define-map treatment-outcomes
    { patient-id: uint, plan-id: uint, outcome-id: uint }
    {
        effectiveness-score: uint,
        side-effects-observed: (string-ascii 300),
        patient-reported-outcomes: (string-ascii 400),
        biomarker-changes: (string-ascii 300),
        adherence-rate: uint,
        treatment-duration: uint,
        outcome-date: uint,
        recorded-by: principal
    }
)

;; Drug-gene interaction database
(define-map drug-gene-interactions
    { drug-name: (string-ascii 100), gene-variant: (string-ascii 100) }
    {
        interaction-type: (string-ascii 50),
        effect-description: (string-ascii 300),
        dosage-modification: (string-ascii 100),
        risk-level: (string-ascii 20),
        clinical-evidence: (string-ascii 200),
        verified: bool
    }
)

;; Clinical decision support alerts
(define-map clinical-alerts
    { alert-id: uint }
    {
        patient-id: uint,
        alert-type: (string-ascii 50),
        severity: (string-ascii 20),
        message: (string-ascii 400),
        generated-at: uint,
        addressed: bool,
        addressed-by: (optional principal)
    }
)

;; Population health analytics
(define-map population-outcomes
    { condition: (string-ascii 100), treatment-type: (string-ascii 100) }
    {
        total-patients: uint,
        success-rate: uint,
        average-effectiveness: uint,
        common-side-effects: (string-ascii 300),
        optimal-dosage-range: (string-ascii 100),
        last-updated: uint
    }
)

;; Quality metrics for treatments
(define-map quality-metrics
    { metric-id: uint }
    {
        metric-name: (string-ascii 100),
        patient-id: uint,
        plan-id: uint,
        metric-value: uint,
        measurement-unit: (string-ascii 20),
        measured-at: uint,
        measured-by: principal
    }
)

;; Counters for generating unique IDs
(define-data-var next-plan-id uint u1)
(define-data-var next-outcome-id uint u1)
(define-data-var next-alert-id uint u1)
(define-data-var next-metric-id uint u1)

;; Treatment protocol registration
(define-public (register-treatment-protocol
    (protocol-id (string-ascii 50))
    (name (string-ascii 200))
    (target-conditions (list 10 (string-ascii 100)))
    (genomic-requirements (string-ascii 500))
    (drug-combinations (list 5 (string-ascii 100)))
    (success-rate uint)
    (side-effect-profile (string-ascii 300))
    (evidence-level (string-ascii 20)))
    (begin
        (asserts! (is-authorized-provider tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (<= success-rate u100) ERR-INVALID-SCORE)
        (asserts! (is-none (map-get? treatment-protocols { protocol-id: protocol-id })) ERR-INVALID-DATA)
        
        (map-set treatment-protocols
            { protocol-id: protocol-id }
            {
                name: name,
                target-conditions: target-conditions,
                genomic-requirements: genomic-requirements,
                drug-combinations: drug-combinations,
                success-rate: success-rate,
                side-effect-profile: side-effect-profile,
                evidence-level: evidence-level,
                created-by: tx-sender,
                active: true
            }
        )
        (ok protocol-id)
    )
)

;; Create personalized treatment plan
(define-public (create-treatment-plan
    (patient-id uint)
    (protocol-id (string-ascii 50))
    (personalization-factors (string-ascii 400))
    (custom-dosages (list 5 (string-ascii 50)))
    (monitoring-schedule (string-ascii 300))
    (expected-duration uint)
    (risk-assessment uint))
    (begin
        (asserts! (is-authorized-provider tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-some (map-get? treatment-protocols { protocol-id: protocol-id })) ERR-TREATMENT-NOT-FOUND)
        (asserts! (<= risk-assessment u100) ERR-INVALID-SCORE)
        
        (let ((plan-id (var-get next-plan-id)))
            (map-set treatment-plans
                { patient-id: patient-id, plan-id: plan-id }
                {
                    protocol-id: protocol-id,
                    personalization-factors: personalization-factors,
                    custom-dosages: custom-dosages,
                    monitoring-schedule: monitoring-schedule,
                    expected-duration: expected-duration,
                    risk-assessment: risk-assessment,
                    created-by: tx-sender,
                    created-at: block-height,
                    status: "active"
                }
            )
            (var-set next-plan-id (+ plan-id u1))
            
            ;; Generate safety alert if high risk
            (if (>= risk-assessment u80)
                (unwrap! (generate-clinical-alert patient-id "high-risk-treatment" "high" 
                    "High-risk treatment plan requires enhanced monitoring") ERR-INVALID-DATA)
                u0
            )
            
            (ok plan-id)
        )
    )
)

;; Record treatment outcomes
(define-public (record-treatment-outcome
    (patient-id uint)
    (plan-id uint)
    (effectiveness-score uint)
    (side-effects-observed (string-ascii 300))
    (patient-reported-outcomes (string-ascii 400))
    (biomarker-changes (string-ascii 300))
    (adherence-rate uint)
    (treatment-duration uint))
    (begin
        (asserts! (is-authorized-provider tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-some (map-get? treatment-plans { patient-id: patient-id, plan-id: plan-id })) ERR-TREATMENT-NOT-FOUND)
        (asserts! (<= effectiveness-score u100) ERR-INVALID-SCORE)
        (asserts! (<= adherence-rate u100) ERR-INVALID-SCORE)
        
        (let ((outcome-id (var-get next-outcome-id)))
            (map-set treatment-outcomes
                { patient-id: patient-id, plan-id: plan-id, outcome-id: outcome-id }
                {
                    effectiveness-score: effectiveness-score,
                    side-effects-observed: side-effects-observed,
                    patient-reported-outcomes: patient-reported-outcomes,
                    biomarker-changes: biomarker-changes,
                    adherence-rate: adherence-rate,
                    treatment-duration: treatment-duration,
                    outcome-date: block-height,
                    recorded-by: tx-sender
                }
            )
            (var-set next-outcome-id (+ outcome-id u1))
            
            ;; Update treatment plan status
            (unwrap! (update-treatment-plan-status patient-id plan-id "completed") ERR-INVALID-DATA)
            
            (ok outcome-id)
        )
    )
)

;; Add drug-gene interaction
(define-public (add-drug-gene-interaction
    (drug-name (string-ascii 100))
    (gene-variant (string-ascii 100))
    (interaction-type (string-ascii 50))
    (effect-description (string-ascii 300))
    (dosage-modification (string-ascii 100))
    (risk-level (string-ascii 20))
    (clinical-evidence (string-ascii 200)))
    (begin
        (asserts! (is-authorized-provider tx-sender) ERR-NOT-AUTHORIZED)
        
        (map-set drug-gene-interactions
            { drug-name: drug-name, gene-variant: gene-variant }
            {
                interaction-type: interaction-type,
                effect-description: effect-description,
                dosage-modification: dosage-modification,
                risk-level: risk-level,
                clinical-evidence: clinical-evidence,
                verified: true
            }
        )
        (ok true)
    )
)

;; Generate clinical decision support alerts
(define-private (generate-clinical-alert
    (patient-id uint)
    (alert-type (string-ascii 50))
    (severity (string-ascii 20))
    (message (string-ascii 400)))
    (let ((alert-id (var-get next-alert-id)))
        (map-set clinical-alerts
            { alert-id: alert-id }
            {
                patient-id: patient-id,
                alert-type: alert-type,
                severity: severity,
                message: message,
                generated-at: block-height,
                addressed: false,
                addressed-by: none
            }
        )
        (var-set next-alert-id (+ alert-id u1))
        (ok alert-id)
    )
)

;; Address clinical alert
(define-public (address-clinical-alert (alert-id uint))
    (begin
        (asserts! (is-authorized-provider tx-sender) ERR-NOT-AUTHORIZED)
        
        (match (map-get? clinical-alerts { alert-id: alert-id })
            alert-data 
            (begin
                (map-set clinical-alerts
                    { alert-id: alert-id }
                    (merge alert-data { addressed: true, addressed-by: (some tx-sender) })
                )
                (ok true)
            )
            ERR-TREATMENT-NOT-FOUND
        )
    )
)

;; Update population health metrics
(define-public (update-population-outcomes
    (condition (string-ascii 100))
    (treatment-type (string-ascii 100))
    (total-patients uint)
    (success-rate uint)
    (average-effectiveness uint)
    (common-side-effects (string-ascii 300))
    (optimal-dosage-range (string-ascii 100)))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (<= success-rate u100) ERR-INVALID-SCORE)
        (asserts! (<= average-effectiveness u100) ERR-INVALID-SCORE)
        
        (map-set population-outcomes
            { condition: condition, treatment-type: treatment-type }
            {
                total-patients: total-patients,
                success-rate: success-rate,
                average-effectiveness: average-effectiveness,
                common-side-effects: common-side-effects,
                optimal-dosage-range: optimal-dosage-range,
                last-updated: block-height
            }
        )
        (ok true)
    )
)

;; Record quality metrics
(define-public (record-quality-metric
    (metric-name (string-ascii 100))
    (patient-id uint)
    (plan-id uint)
    (metric-value uint)
    (measurement-unit (string-ascii 20)))
    (begin
        (asserts! (is-authorized-provider tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (is-some (map-get? treatment-plans { patient-id: patient-id, plan-id: plan-id })) ERR-TREATMENT-NOT-FOUND)
        
        (let ((metric-id (var-get next-metric-id)))
            (map-set quality-metrics
                { metric-id: metric-id }
                {
                    metric-name: metric-name,
                    patient-id: patient-id,
                    plan-id: plan-id,
                    metric-value: metric-value,
                    measurement-unit: measurement-unit,
                    measured-at: block-height,
                    measured-by: tx-sender
                }
            )
            (var-set next-metric-id (+ metric-id u1))
            (ok metric-id)
        )
    )
)

;; Update treatment plan status
(define-private (update-treatment-plan-status
    (patient-id uint)
    (plan-id uint)
    (new-status (string-ascii 20)))
    (match (map-get? treatment-plans { patient-id: patient-id, plan-id: plan-id })
        plan-data 
        (begin
            (map-set treatment-plans
                { patient-id: patient-id, plan-id: plan-id }
                (merge plan-data { status: new-status })
            )
            (ok true)
        )
        ERR-TREATMENT-NOT-FOUND
    )
)

;; Calculate treatment effectiveness score based on multiple factors
(define-public (calculate-effectiveness-score
    (patient-id uint)
    (plan-id uint)
    (clinical-response uint)
    (quality-of-life uint)
    (biomarker-improvement uint)
    (side-effect-severity uint))
    (begin
        (asserts! (is-authorized-provider tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (<= clinical-response u100) ERR-INVALID-SCORE)
        (asserts! (<= quality-of-life u100) ERR-INVALID-SCORE)
        (asserts! (<= biomarker-improvement u100) ERR-INVALID-SCORE)
        (asserts! (<= side-effect-severity u100) ERR-INVALID-SCORE)
        
        (let (
            (weighted-score (/ (+
                (* clinical-response u40)
                (* quality-of-life u30)
                (* biomarker-improvement u20)
                (* (- u100 side-effect-severity) u10)
            ) u100))
        )
            (record-quality-metric "effectiveness-composite" patient-id plan-id weighted-score "percentage")
        )
    )
)

;; Helper function to check if caller is authorized healthcare provider
(define-private (is-authorized-provider (provider principal))
    ;; This would integrate with the genomic-data-manager contract in a real implementation
    ;; For now, simplified to allow any caller
    true
)

;; Read-only functions
(define-read-only (get-treatment-protocol (protocol-id (string-ascii 50)))
    (map-get? treatment-protocols { protocol-id: protocol-id })
)

(define-read-only (get-treatment-plan (patient-id uint) (plan-id uint))
    (map-get? treatment-plans { patient-id: patient-id, plan-id: plan-id })
)

(define-read-only (get-treatment-outcome (patient-id uint) (plan-id uint) (outcome-id uint))
    (map-get? treatment-outcomes { patient-id: patient-id, plan-id: plan-id, outcome-id: outcome-id })
)

(define-read-only (get-drug-gene-interaction (drug-name (string-ascii 100)) (gene-variant (string-ascii 100)))
    (map-get? drug-gene-interactions { drug-name: drug-name, gene-variant: gene-variant })
)

(define-read-only (get-clinical-alert (alert-id uint))
    (map-get? clinical-alerts { alert-id: alert-id })
)

(define-read-only (get-population-outcomes (condition (string-ascii 100)) (treatment-type (string-ascii 100)))
    (map-get? population-outcomes { condition: condition, treatment-type: treatment-type })
)

(define-read-only (get-quality-metric (metric-id uint))
    (map-get? quality-metrics { metric-id: metric-id })
)

;; Advanced analytics functions
(define-read-only (predict-treatment-success
    (patient-genomic-profile (string-ascii 200))
    (protocol-id (string-ascii 50)))
    (match (map-get? treatment-protocols { protocol-id: protocol-id })
        protocol-data (some (get success-rate protocol-data))
        none
    )
)

(define-read-only (get-personalized-dosage-recommendation
    (drug-name (string-ascii 100))
    (patient-gene-variant (string-ascii 100)))
    (match (map-get? drug-gene-interactions { drug-name: drug-name, gene-variant: patient-gene-variant })
        interaction-data (some (get dosage-modification interaction-data))
        none
    )
)

;; Emergency treatment optimization
(define-public (optimize-emergency-treatment
    (patient-id uint)
    (emergency-condition (string-ascii 100))
    (available-drugs (list 5 (string-ascii 100))))
    (begin
        (asserts! (is-authorized-provider tx-sender) ERR-NOT-AUTHORIZED)
        
        ;; Generate emergency treatment plan
        (let ((plan-id (var-get next-plan-id)))
            (map-set treatment-plans
                { patient-id: patient-id, plan-id: plan-id }
                {
                    protocol-id: "emergency-protocol",
                    personalization-factors: emergency-condition,
                    custom-dosages: (list "standard" "standard" "standard" "standard" "standard"),
                    monitoring-schedule: "continuous",
                    expected-duration: u24,
                    risk-assessment: u90,
                    created-by: tx-sender,
                    created-at: block-height,
                    status: "emergency"
                }
            )
            (var-set next-plan-id (+ plan-id u1))
            
            ;; Generate high-priority alert
            (unwrap! (generate-clinical-alert patient-id "emergency-treatment" "critical"
                "Emergency treatment plan initiated - requires immediate monitoring") ERR-INVALID-DATA)
            
            (ok plan-id)
        )
    )
)
