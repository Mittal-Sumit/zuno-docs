# Event Catalog — SQS & SNS Messages

## Overview

The platform uses SQS queues for async processing and SNS topics for fan-out notifications. All messages are JSON. This catalog is the source of truth for message shapes.

---

## SQS Queues

### 1. Intake Queue

| Property | Value |
|---|---|
| Queue name | `zuno-claims-<env>-intake` |
| DLQ | `zuno-claims-<env>-intake-dlq` |
| Producer | Case API (ECS Fargate) |
| Consumer | GenAI Pipeline (Step Functions trigger Lambda) |
| Max receive count | 3 (then DLQ) |
| Visibility timeout | 300 seconds |

```json
{
  "message_type": "process_claim",
  "case_id": "uuid",
  "s3_keys": ["raw/<case_id>/<filename>"],
  "tpa_id": "uuid",
  "claim_type": "cashless | reimbursement | null",
  "reprocess": false,
  "triggered_at": "ISO-8601"
}
```

### 2. Orbit Report Queue

| Property | Value |
|---|---|
| Queue name | `zuno-claims-<env>-orbit` |
| DLQ | `zuno-claims-<env>-orbit-dlq` |
| Producer | Case API (after investigator uploads findings) |
| Consumer | GenAI Pipeline (Step Functions) |
| Max receive count | 3 |
| Visibility timeout | 600 seconds |

```json
{
  "message_type": "generate_orbit_report",
  "case_id": "uuid",
  "findings_s3_keys": ["findings/<case_id>/<upload_id>/summary.json"],
  "document_s3_keys": ["raw/<case_id>/...", "processed/<case_id>/..."],
  "triggered_at": "ISO-8601"
}
```

### 3. Notification Queue

| Property | Value |
|---|---|
| Queue name | `zuno-claims-<env>-notification` |
| DLQ | `zuno-claims-<env>-notification-dlq` |
| Producer | Case API |
| Consumer | Notification Lambda |
| Max receive count | 3 |
| Visibility timeout | 30 seconds |

```json
{
  "event_type": "case_assigned | pipeline_completed | over_tat_warning | ...",
  "case_id": "uuid",
  "recipients": {
    "in_app": ["user_id"],
    "email": ["email@example.com"],
    "sms": ["+91xxxxxxxxxx"]
  },
  "template": "case_assigned",
  "template_data": {
    "case_display_id": "CASE-1041",
    "claimant_name": "K. Iyer",
    "investigator_name": "R. Kulkarni",
    "claim_type": "reimbursement",
    "tat_remaining": "6 days"
  }
}
```

### 4. Fraud Scoring Queue

| Property | Value |
|---|---|
| Queue name | `zuno-claims-<env>-fraud-scoring` |
| DLQ | `zuno-claims-<env>-fraud-scoring-dlq` |
| Producer | Case API (when case reaches `pending_scoring`) |
| Consumer | Fraud Model Adapter Lambda |
| Max receive count | 3 |
| Visibility timeout | 120 seconds |

```json
{
  "message_type": "score_claim",
  "case_id": "uuid",
  "extracted_fields": {
    "claimant_name": "...",
    "policy_number": "...",
    "hospital_name": "...",
    "claim_amount": 125000,
    "claim_type": "reimbursement",
    "admission_date": "2027-01-10",
    "discharge_date": "2027-01-13"
  },
  "consistency_flags": [],
  "triggered_at": "ISO-8601"
}
```

---

## SNS Topics

### 1. Case Events Topic

| Property | Value |
|---|---|
| Topic name | `zuno-claims-<env>-case-events` |
| Publisher | Case API |
| Subscribers | OpenSearch indexer Lambda, Notification queue, Audit logger |

Published on every case status change:
```json
{
  "event_type": "case_status_changed",
  "case_id": "uuid",
  "display_id": "CASE-1041",
  "old_status": "assigned",
  "new_status": "under_investigation",
  "changed_by": "uuid",
  "changed_at": "ISO-8601",
  "metadata": {}
}
```

### 2. TAT Alert Topic

| Property | Value |
|---|---|
| Topic name | `zuno-claims-<env>-tat-alerts` |
| Publisher | TAT monitor Lambda (runs every 5 min via EventBridge) |
| Subscribers | Notification queue |

```json
{
  "event_type": "over_tat_warning | over_tat_breach",
  "case_id": "uuid",
  "display_id": "CASE-1041",
  "claim_type": "cashless",
  "tat_deadline": "ISO-8601",
  "time_remaining_minutes": 30,
  "assigned_to": "uuid | null"
}
```

### 3. Pipeline Status Topic

| Property | Value |
|---|---|
| Topic name | `zuno-claims-<env>-pipeline-status` |
| Publisher | GenAI Pipeline (Step Functions) |
| Subscribers | Notification queue, Case events topic (for indexing) |

```json
{
  "event_type": "pipeline_started | pipeline_stage_completed | pipeline_completed | pipeline_failed",
  "case_id": "uuid",
  "pipeline_run_id": "uuid",
  "stage": "ocr_classification | extraction | consistency_check",
  "status": "success | failed",
  "error": {
    "code": "OCR_FAILED",
    "message": "...",
    "retryable": true
  }
}
```

---

## SES Events

### Inbound (Email Intake)

| Property | Value |
|---|---|
| Receipt rule set | `zuno-claims-<env>-intake` |
| Action | Store to S3, trigger Lambda |
| S3 prefix | `email-intake/<message-id>/` |

The email intake Lambda parses the MIME message and produces an intake queue message (same schema as queue #1).

### Outbound Templates

| Template ID | Trigger | Recipients |
|---|---|---|
| `document_request` | Investigator requests documents | Claimant, Hospital |
| `document_reminder` | Scheduled (3 days after request) | Claimant, Hospital |
| `case_outcome_approved` | Final decision: approved | TPA distribution list |
| `case_outcome_repudiated` | Final decision: repudiated | TPA distribution list, claimant |
| `orbit_report` | Orbit report generated | Claims team distribution list |
| `assignment_notification` | Case assigned to investigator | Investigator (email) |

---

## EventBridge Rules

| Rule | Schedule | Target |
|---|---|---|
| TAT monitor | `rate(5 minutes)` | TAT monitor Lambda |
| Assignment timeout checker | `rate(15 minutes)` | Assignment timeout Lambda |
| Daily summary | `cron(0 8 ? * MON-FRI *)` | Daily summary Lambda |

---

## DLQ Alarms

Every DLQ has a CloudWatch alarm:
- Metric: `ApproximateNumberOfMessagesVisible`
- Threshold: > 0 for 5 minutes
- Action: SNS → admin email
