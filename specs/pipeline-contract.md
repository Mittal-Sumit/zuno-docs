# Pipeline Integration Contract

## Purpose

This document defines the interface between the web platform (your responsibility) and the GenAI pipeline (data science team's responsibility). Share this document with your GenAI team member.

## Architecture Boundary

```
┌─────────────────────────────────────┐     ┌──────────────────────────────────┐
│          WEB PLATFORM (you)         │     │      GenAI PIPELINE (DS team)    │
│                                     │     │                                  │
│  React SPA                          │     │  Step Functions                  │
│  FastAPI Case API (ECS Fargate)     │     │  Lambda functions                │
│  Aurora PostgreSQL                  │     │  Amazon Bedrock (OCR, extraction)│
│  S3 (documents, reports)            │     │  Consistency check logic         │
│  OpenSearch                         │     │                                  │
│  SQS queues                         │     │                                  │
│  Notification Lambdas               │     │                                  │
│                                     │     │                                  │
│  YOU trigger pipeline via SQS ──────┼────►│  Pipeline reads from SQS         │
│                                     │     │  Pipeline reads docs from S3     │
│  YOU receive results via API ◄──────┼─────┤  Pipeline calls your API         │
│                                     │     │                                  │
└─────────────────────────────────────┘     └──────────────────────────────────┘
```

## Trigger: Web Platform → Pipeline

When a new case is created or needs reprocessing, the Case API puts a message on the SQS intake queue.

### SQS Queue
- Queue name: `zuno-claims-<env>-intake`
- DLQ: `zuno-claims-<env>-intake-dlq`

### Message Format
```json
{
  "message_type": "process_claim",
  "case_id": "uuid-string",
  "s3_keys": [
    "raw/<case_id>/upload_20270115_claim_form.pdf",
    "raw/<case_id>/upload_20270115_lab_reports.pdf"
  ],
  "tpa_id": "uuid-string",
  "claim_type": "cashless | reimbursement | null",
  "reprocess": false,
  "triggered_at": "2027-01-15T10:30:00Z"
}
```

### S3 Bucket
- Bucket: `zuno-claims-<env>-documents-<account-id>`
- Raw documents at: `raw/<case_id>/<filename>`
- Pipeline should write processed outputs to: `processed/<case_id>/`

## Results: Pipeline → Web Platform

The pipeline calls the Case API to write back results at each stage.

### Endpoint
```
POST /api/v1/cases/{case_id}/pipeline-results
Authorization: Bearer <service-token>
Content-Type: application/json
```

### Authentication
- The pipeline authenticates with a service token (not a user token)
- Token is stored in AWS Secrets Manager: `zuno-claims/<env>/pipeline/service-token`
- The Lambda authorizer recognises this token and assigns the `pipeline` role

### Stage 1: OCR & Document Classification
```json
{
  "pipeline_run_id": "uuid",
  "stage": "ocr_classification",
  "version": 1,
  "results": {
    "classified_documents": [
      {
        "s3_key": "raw/<case_id>/upload_20270115_claim_form.pdf",
        "document_type": "claim_form",
        "language": "en",
        "page_count": 3,
        "ocr_text_s3_key": "processed/<case_id>/ocr/claim_form.txt",
        "confidence": 0.95
      },
      {
        "s3_key": "raw/<case_id>/upload_20270115_lab_reports.pdf",
        "document_type": "lab_report",
        "language": "hi",
        "page_count": 5,
        "ocr_text_s3_key": "processed/<case_id>/ocr/lab_report.txt",
        "confidence": 0.88
      }
    ],
    "separated_documents": [
      {
        "original_s3_key": "raw/<case_id>/upload_20270115_combined.pdf",
        "separated_into": [
          {"s3_key": "processed/<case_id>/separated/kyc.pdf", "document_type": "kyc", "pages": "1-2"},
          {"s3_key": "processed/<case_id>/separated/discharge_summary.pdf", "document_type": "discharge_summary", "pages": "3-5"}
        ]
      }
    ]
  }
}
```

### Stage 2: Entity Extraction
```json
{
  "pipeline_run_id": "uuid",
  "stage": "extraction",
  "version": 1,
  "results": {
    "extracted_fields": {
      "claimant_name": {"value": "Kiran Iyer", "confidence": 0.97, "source_document": "claim_form"},
      "policy_number": {"value": "ZGI-2024-123456", "confidence": 0.99, "source_document": "claim_form"},
      "hospital_name": {"value": "Apollo Hospital", "confidence": 0.95, "source_document": "discharge_summary"},
      "admission_date": {"value": "2027-01-10", "confidence": 0.92, "source_document": "discharge_summary"},
      "discharge_date": {"value": "2027-01-13", "confidence": 0.92, "source_document": "discharge_summary"},
      "diagnosis": {"value": "Acute appendicitis", "confidence": 0.88, "source_document": "discharge_summary"},
      "claim_amount": {"value": 125000, "confidence": 0.94, "source_document": "claim_form"},
      "claim_type": {"value": "reimbursement", "confidence": 0.96, "source_document": "claim_form"}
    }
  }
}
```

### Stage 3: Name & Document Consistency Check
```json
{
  "pipeline_run_id": "uuid",
  "stage": "consistency_check",
  "version": 1,
  "results": {
    "consistency_flags": [
      {
        "type": "name_mismatch",
        "reference_document": "claim_form",
        "reference_name": "Kiran Iyer",
        "mismatched_document": "kyc",
        "mismatched_name": "K. Iyer",
        "severity": "low",
        "details": "Abbreviated first name in KYC"
      }
    ],
    "mandatory_documents": {
      "met": true,
      "required": ["claim_form", "kyc", "discharge_summary"],
      "present": ["claim_form", "kyc", "discharge_summary", "lab_report"],
      "missing": []
    }
  }
}
```

### Stage 4: Fraud Scoring (via Account B adapter)
```json
{
  "pipeline_run_id": "uuid",
  "stage": "fraud_scoring",
  "version": 1,
  "results": {
    "fraud_flags": [
      {
        "flag": "overlapping_billing_periods",
        "signal": "Two bills cover the same days at different hospitals",
        "severity": "high",
        "confidence": 0.85
      },
      {
        "flag": "early_claim",
        "signal": "The claim came a few weeks after cover began",
        "severity": "medium",
        "confidence": 0.72
      }
    ],
    "model_version": "fp-v2.3",
    "scored_at": "2027-01-15T10:35:00Z"
  }
}
```

### Stage 5: Orbit AI Report (post-investigation)
```json
{
  "pipeline_run_id": "uuid",
  "stage": "orbit_report",
  "version": 1,
  "results": {
    "orbit_report": {
      "colour_code": "red",
      "summary": "Investigation findings indicate inconsistencies...",
      "report_s3_key": "reports/<case_id>/orbit_report_v1.pdf",
      "documents_analysed": ["kyc", "lab_report", "discharge_summary", "follow_up_docs"],
      "metrics": {
        "consistency_score": 0.45,
        "document_completeness": 0.80
      },
      "generated_at": "2027-01-15T14:00:00Z",
      "model_version": "orbit-v1.2"
    }
  }
}
```

## Write-Back Rules (enforced by Case API)

1. **Never overwrite human edits:** If a field's `source` is `human`, the pipeline value is stored as a suggestion but does not replace the human value.
2. **Versioned results:** Each pipeline call includes a `version`. Re-runs create new versions; prior versions are preserved.
3. **Idempotent:** Sending the same `pipeline_run_id` + `stage` + `version` again is a no-op (returns 200, does not duplicate).
4. **Status progression:** The Case API automatically advances the case status based on the stage:
   - `ocr_classification` received → case status becomes `processing`
   - `extraction` received → still `processing`
   - `consistency_check` received → case status becomes `consistency_check`
   - All three above received → case status becomes `pending_review`
   - `fraud_scoring` received → case status becomes `scored`
   - `orbit_report` received → case status becomes `pending_decision`

## Error Reporting

If the pipeline fails at any stage:
```json
{
  "pipeline_run_id": "uuid",
  "stage": "ocr_classification",
  "version": 1,
  "error": {
    "code": "OCR_FAILED",
    "message": "Could not process page 3 of claim_form.pdf: image quality too low",
    "retryable": true
  }
}
```

The Case API sets an error flag on the case and notifies the Claims User.

## Orbit Report Trigger

After the investigator uploads findings (`POST /api/v1/cases/{case_id}/upload-findings`), the Case API puts a message on the SQS orbit queue:

### SQS Queue
- Queue name: `zuno-claims-<env>-orbit`
- DLQ: `zuno-claims-<env>-orbit-dlq`

### Message Format
```json
{
  "message_type": "generate_orbit_report",
  "case_id": "uuid",
  "findings_s3_keys": ["findings/<case_id>/<upload_id>/summary.json"],
  "document_s3_keys": ["raw/<case_id>/...", "processed/<case_id>/..."],
  "triggered_at": "2027-01-15T12:00:00Z"
}
```
