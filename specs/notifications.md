# Notifications & Events Catalog

## Overview

The platform has two notification channels:
1. **In-app notifications** — displayed in a notification centre (bell icon) and a dedicated Notifications page
2. **Outbound email/SMS** — sent via SES for emails, SNS for SMS

## In-App Notification Events

Each event creates a notification record in the database, displayed to the relevant user(s).

### For Claims Users
- `case_created` — "Case CASE-XXXX created from [TPA name] upload"
- `pipeline_completed` — "Case CASE-XXXX is ready for review"
- `pipeline_failed` — "Document processing failed for CASE-XXXX. Manual review needed."
- `case_on_hold` — "CASE-XXXX put on hold by [Investigator name]: [reason]"
- `orbit_report_ready` — "Orbit AI report is ready for CASE-XXXX"
- `documents_received` — "Documents received from [claimant/hospital] for CASE-XXXX"
- `over_tat_warning` — "CASE-XXXX TAT at risk — [time remaining]"
- `over_tat_breach` — "CASE-XXXX has exceeded its TAT deadline"
- `reassignment_needed` — "No eligible investigator for CASE-XXXX. Manual assignment required."
- `case_rejected_by_investigator` — "[Investigator name] rejected CASE-XXXX: [reason]"

### For Investigators
- `case_assigned` — "You have been assigned CASE-XXXX ([claim type], [TPA name])"
- `case_reassigned_away` — "CASE-XXXX has been reassigned to [new investigator]"
- `documents_received` — "Documents received from [claimant/hospital] for CASE-XXXX"
- `over_tat_warning` — "CASE-XXXX TAT at risk — [time remaining]"
- `case_resumed` — "CASE-XXXX has been resumed by [Claims User name]"

### For System Administrators
- `reassignment_escalation` — "No eligible investigator for CASE-XXXX after [N] attempts"
- `email_send_failure` — "Email to [recipient] for CASE-XXXX failed: [error]"
- `pipeline_failure` — "Pipeline failed for CASE-XXXX: [stage], [error]"
- `system_alert` — General system health alerts

## Outbound Email Events (via SES)

### To Claimant / Hospital
- `document_request` — "We need additional documents for your claim [CASE-XXXX]. Please upload them here: [presigned link]"
- `document_reminder` — Follow-up reminder if documents not received within configurable period

### To Internal Teams (Orbit report distribution)
- `orbit_report_distribution` — Orbit AI report emailed to Claims and Investigation team distribution lists
- `case_outcome_notification` — Case decision notification to TPA

## SMS Events (via SNS)

### To Claimant / Hospital
- `document_request_sms` — Short message with upload link
- `document_reminder_sms` — Follow-up reminder

## Notification Data Model

```sql
CREATE TABLE notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id),
    event_type VARCHAR(50) NOT NULL,
    title VARCHAR(200) NOT NULL,
    message TEXT NOT NULL,
    case_id UUID REFERENCES cases(id),
    is_read BOOLEAN DEFAULT FALSE,
    read_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT NOW(),
    metadata JSONB DEFAULT '{}'
);

CREATE INDEX idx_notifications_user_unread ON notifications(user_id, is_read) WHERE is_read = FALSE;
CREATE INDEX idx_notifications_user_created ON notifications(user_id, created_at DESC);
```

## Delivery Architecture

### In-App Notifications
- Written to the `notifications` table by the notification Lambda
- Frontend polls `GET /api/v1/notifications?read=false` every 30 seconds (or use WebSocket — open item)
- Notification bell shows unread count badge
- Clicking a notification marks it as read and navigates to the relevant case

### Outbound Notifications
- Case API puts a message on the `zuno-claims-<env>-notification` SQS queue
- Notification Lambda reads from the queue and sends via SES/SNS
- Failed sends go to the DLQ
- DLQ-not-empty alarm triggers an admin notification

### Message Format (SQS)
```json
{
  "event_type": "case_assigned",
  "case_id": "uuid",
  "recipients": {
    "in_app": ["user_id_1"],
    "email": ["email@example.com"],
    "sms": ["+91xxxxxxxxxx"]
  },
  "template": "case_assigned",
  "template_data": {
    "case_display_id": "CASE-1041",
    "investigator_name": "R. Kulkarni",
    "claim_type": "reimbursement"
  }
}
```

## Failure Handling

- SES bounce/complaint → SNS topic → update delivery status
- SMS failure → retry once, then alert admin
- In-app write failure → retry from SQS (3 attempts, then DLQ)
- DLQ-not-empty → CloudWatch alarm → admin notification
