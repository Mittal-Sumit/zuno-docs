# Case API Endpoints Spec

## Overview

The Case API (FastAPI on ECS Fargate) is the system of record. It is the ONLY writer of Aurora. It serves the aggregated, role-scoped workbench payload. All endpoints require authentication unless noted.

Base path: `/api/v1`

---

## Cases

### `POST /api/v1/cases`
**Create a new case from manual upload.**
- **Auth:** Claims User
- **Request body:**
  ```json
  {
    "tpa_id": "uuid",
    "claim_type": "cashless | reimbursement | null",
    "claimant_name": "string",
    "policy_number": "string | null",
    "hospital_name": "string | null",
    "documents": ["s3_key_1", "s3_key_2"]
  }
  ```
- **Response:** `201` with created case (status = "created", TAT clock not started yet — starts after pipeline processes)
- **Business rules:**
  - Generates a sequential case display ID (`CASE-XXXX`)
  - Internal ID is UUID v4
  - Associates uploaded documents with the case
  - Triggers pipeline processing (puts message on SQS intake queue)
  - Audit event: `case_created`

### `GET /api/v1/cases`
**List cases (backlog view).**
- **Auth:** All roles (scoped by TPA for Claims User / Investigator; all for Admin)
- **Query params:**
  - `status` — filter by one or more statuses (comma-separated)
  - `tpa_id` — filter by TPA (Admin only; others auto-scoped)
  - `assigned_to` — filter by investigator user ID
  - `claim_type` — cashless | reimbursement
  - `over_tat` — boolean, only cases past their TAT deadline
  - `cursor` — pagination cursor
  - `limit` — page size (default 25, max 100)
  - `sort` — `tat_remaining_asc` (default) | `created_at_desc` | `updated_at_desc`
- **Response:** Paginated list of case summaries:
  ```json
  {
    "data": {
      "cases": [
        {
          "id": "uuid",
          "display_id": "CASE-1041",
          "claimant_name": "A. Rao",
          "claim_type": "cashless",
          "status": "under_investigation",
          "waiting_on": "investigator",
          "assigned_to": {"id": "uuid", "name": "R. Kulkarni"},
          "tpa": {"id": "uuid", "name": "TPA Name"},
          "tat": {"deadline": "2027-01-15T12:00:00Z", "remaining": "1h 20m", "over_tat": false},
          "created_at": "2027-01-15T10:00:00Z",
          "updated_at": "2027-01-15T10:30:00Z"
        }
      ],
      "next_cursor": "...",
      "total_count": 42
    }
  }
  ```

### `GET /api/v1/cases/{case_id}`
**Full case detail (workbench view).**
- **Auth:** Claims User (own TPA), Investigator (assigned cases), Admin (all)
- **Response:** Complete case with timeline, documents, flags, assignment, decisions:
  ```json
  {
    "data": {
      "id": "uuid",
      "display_id": "CASE-1032",
      "status": "under_investigation",
      "claim_type": "reimbursement",
      "claimant": {"name": "K. Iyer", "contact": "..."},
      "hospital": {"name": "...", "contact": "..."},
      "policy_number": "...",
      "tpa": {"id": "uuid", "name": "..."},
      "tat": {
        "type": "reimbursement",
        "started_at": "...",
        "deadline": "...",
        "remaining": "Day 4 of 10-12",
        "paused": false,
        "over_tat": false
      },
      "extracted_fields": {"field_name": {"value": "...", "source": "pipeline|human", "confidence": 0.95}},
      "consistency_check": {
        "status": "flags_found",
        "flags": [{"type": "name_mismatch", "documents": ["KYC", "discharge_summary"], "details": "..."}]
      },
      "mandatory_documents": {"met": true, "missing": []},
      "fraud_flags": {
        "scored": true,
        "flags": [{"flag": "...", "signal": "...", "severity": "high"}]
      },
      "assignment": {
        "assigned_to": {"id": "uuid", "name": "R. Kulkarni", "role": "investigator"},
        "assigned_at": "...",
        "accepted_at": "...",
        "status": "accepted"
      },
      "orbit_report": {
        "available": true,
        "colour_code": "red",
        "summary": "...",
        "report_url": "presigned_s3_url",
        "generated_at": "..."
      },
      "decision": null,
      "documents": [
        {"id": "uuid", "type": "kyc", "filename": "...", "uploaded_by": "tpa", "url": "presigned_url"}
      ],
      "timeline": [
        {"event": "case_created", "actor": "system", "timestamp": "...", "details": "..."},
        {"event": "pipeline_completed", "actor": "system", "timestamp": "..."},
        {"event": "assigned_to_investigator", "actor": "system", "timestamp": "...", "details": "R. Kulkarni"}
      ],
      "notes": [
        {"id": "uuid", "author": {"id": "uuid", "name": "..."}, "type": "phone_call", "content": "...", "created_at": "..."}
      ]
    }
  }
  ```

### `PATCH /api/v1/cases/{case_id}`
**Update case fields (Claims User editing at ingestion or on hold).**
- **Auth:** Claims User (own TPA cases)
- **Request body:** Partial update of editable fields:
  ```json
  {
    "claimant_name": "corrected name",
    "hospital_name": "corrected hospital",
    "claim_type": "reimbursement",
    "custom_fields": {"field_name": "value"}
  }
  ```
- **Business rules:**
  - Marks field origin as "human" — pipeline will never overwrite
  - Allowed only in statuses: `created`, `pending_review`, `on_hold`
  - Audit event: `case_fields_updated` with old and new values

### `GET /api/v1/cases/search`
**Search cases by case number, claimant name, or policy number.**
- **Auth:** All roles (TPA-scoped)
- **Query params:** `q` (search query), `limit`
- **Backend:** Queries OpenSearch
- **Response:** List of matching case summaries

---

## Documents

### `POST /api/v1/cases/{case_id}/documents/upload-url`
**Generate presigned URL for document upload.**
- **Auth:** Claims User, Investigator (assigned case)
- **Request body:** `{"filename": "lab_report.pdf", "content_type": "application/pdf"}`
- **Response:** `{"upload_url": "presigned_s3_put_url", "document_id": "uuid", "expires_in": 900}`

### `GET /api/v1/cases/{case_id}/documents/{document_id}/download-url`
**Generate presigned URL for document download.**
- **Auth:** Claims User (own TPA), Investigator (assigned case), Admin
- **Response:** `{"download_url": "presigned_s3_get_url", "expires_in": 3600}`

### `DELETE /api/v1/cases/{case_id}/documents/{document_id}`
**Remove a document from a case.**
- **Auth:** Claims User (own TPA cases, only before fraud scoring)
- **Business rules:** Soft delete — document stays in S3 but is unlinked from case

---

## Case Actions

### `POST /api/v1/cases/{case_id}/submit-for-scoring`
**Submit case to fraud propensity model.**
- **Auth:** Claims User
- **Business rules:**
  - Mandatory document check must pass first (returns 422 if missing)
  - Consistency check flags must be reviewed (acknowledged)
  - Puts message on fraud-scoring SQS queue
  - Status transitions to `pending_scoring`
  - Audit event: `submitted_for_scoring`

### `POST /api/v1/cases/{case_id}/investigation-decision`
**Claims User decides whether to investigate.**
- **Auth:** Claims User
- **Request body:** `{"decision": "investigate | normal_processing", "reason": "optional string"}`
- **Business rules:**
  - Only after fraud scoring is complete
  - If `investigate`: triggers auto-assignment, status → `pending_assignment`
  - If `normal_processing`: status → `pending_decision` (goes straight to final decision)
  - Audit event: `investigation_decision`

### `POST /api/v1/cases/{case_id}/final-decision`
**Claims User makes final approve/repudiate decision.**
- **Auth:** Claims User
- **Request body:**
  ```json
  {
    "decision": "approved | repudiated",
    "reason": "required string"
  }
  ```
- **Business rules:**
  - Stops TAT clock
  - If approved: status → `closed_approved`, notification to Payments team
  - If repudiated: status → `closed_repudiated`, notification to TPA and claimant
  - Records feedback row: fraud flags + Orbit colour-code + decision
  - Audit event: `final_decision`

---

## Assignment

### `POST /api/v1/cases/{case_id}/accept`
**Investigator accepts the assigned case.**
- **Auth:** Investigator (must be the assigned investigator)
- **Business rules:** Status → `under_investigation`. Audit event: `case_accepted`

### `POST /api/v1/cases/{case_id}/reject`
**Investigator rejects the assigned case.**
- **Auth:** Investigator (must be the assigned investigator)
- **Request body:** `{"reason": "required string"}`
- **Business rules:**
  - Triggers auto-reassignment to next eligible investigator
  - If none eligible: supervisor alert
  - Audit event: `case_rejected`

### `POST /api/v1/cases/{case_id}/put-on-hold`
**Investigator puts case on hold.**
- **Auth:** Investigator (assigned case)
- **Request body:** `{"reason": "required string"}`
- **Business rules:** Status → `on_hold`, TAT clock pauses, returns to Claims User queue. Audit event: `case_on_hold`

### `POST /api/v1/cases/{case_id}/resume`
**Claims User resumes a held case.**
- **Auth:** Claims User
- **Business rules:** Status → `under_investigation`, TAT clock resumes. Audit event: `case_resumed`

### `POST /api/v1/cases/{case_id}/reassign`
**Manual reassignment (Claims User or Admin).**
- **Auth:** Claims User, Admin
- **Request body:** `{"new_investigator_id": "uuid", "reason": "required string"}`
- **Business rules:** Notifies old and new investigator. Audit event: `case_reassigned`

---

## Investigation

### `POST /api/v1/cases/{case_id}/request-documents`
**Request documents from claimant/hospital.**
- **Auth:** Investigator (assigned case)
- **Request body:**
  ```json
  {
    "recipients": [{"type": "claimant | hospital", "channel": "email | sms", "contact": "..."}],
    "documents_needed": "free text describing what is needed"
  }
  ```
- **Business rules:**
  - Sends SMS/email via SES/SNS with a presigned upload link
  - Records the request on the case timeline
  - Audit event: `documents_requested`

### `POST /api/v1/cases/{case_id}/follow-ups`
**Log a phone call or hospital visit.**
- **Auth:** Investigator (assigned case)
- **Request body:** `{"type": "phone_call | hospital_visit", "summary": "what was said or found"}`
- **Business rules:** Added to case notes and timeline. Audit event: `follow_up_logged`

### `POST /api/v1/cases/{case_id}/upload-findings`
**Investigator uploads investigation findings.**
- **Auth:** Investigator (assigned case)
- **Request body:** `{"summary": "investigation summary", "document_ids": ["uuid"]}`
- **Business rules:**
  - Triggers OrbitAI report generation (puts message on orbit queue)
  - Status → `pending_orbit_report`
  - Audit event: `findings_uploaded`

---

## Pipeline Integration

### `POST /api/v1/cases/{case_id}/pipeline-results`
**GenAI pipeline writes back OCR/extraction/consistency results.**
- **Auth:** Service token (pipeline role only)
- **Request body:**
  ```json
  {
    "pipeline_run_id": "uuid",
    "stage": "ocr | extraction | consistency_check | fraud_scoring | orbit_report",
    "version": 1,
    "results": {
      "extracted_fields": {"field_name": {"value": "...", "confidence": 0.95}},
      "consistency_flags": [{"type": "name_mismatch", "details": "..."}],
      "mandatory_documents": {"met": true, "missing": []},
      "classified_documents": [{"document_id": "uuid", "type": "kyc", "language": "en"}],
      "fraud_flags": [{"flag": "...", "signal": "...", "severity": "high"}],
      "orbit_report": {"colour_code": "red", "summary": "...", "report_s3_key": "..."}
    }
  }
  ```
- **Business rules:**
  - Never overwrites fields with origin "human"
  - Creates a versioned result — re-runs do not replace prior versions
  - Updates case status based on stage completion
  - Audit event: `pipeline_results_received`

---

## Notifications

### `GET /api/v1/notifications`
**Get user's notifications.**
- **Auth:** All roles
- **Query params:** `read` (boolean), `cursor`, `limit`
- **Response:** List of notifications with type, message, case reference, timestamp, read status

### `PATCH /api/v1/notifications/{notification_id}`
**Mark notification as read.**
- **Auth:** Notification owner

---

## Dashboard

### `GET /api/v1/dashboard/kpis`
**Role-scoped KPI data.**
- **Auth:** All roles (auto-scoped)
- **Response:**
  ```json
  {
    "data": {
      "claims_received": 5,
      "clocks_at_risk": 2,
      "sent_for_investigation": {"count": 1, "total": 5},
      "cases_waiting_no_backup": 1,
      "tat_watchlist": [{"case_id": "...", "display_id": "...", "remaining": "35 min", "type": "cashless"}],
      "investigator_workload": [{"investigator": "...", "case_count": 1}]
    }
  }
  ```
- **Query params:** `date_from`, `date_to`, `tpa_id`

### `GET /api/v1/dashboard/export`
**Export dashboard/backlog data as Excel.**
- **Auth:** All roles (scoped)
- **Query params:** Same filters as cases list
- **Response:** `application/vnd.openxmlformats-officedocument.spreadsheetml.sheet`

---

## Users (Admin)

### `GET /api/v1/users`
**List platform users.**
- **Auth:** Admin only
- **Response:** List of users with role, TPA assignments, status

### `POST /api/v1/users`
**Create a user mapping (AD user → platform role + TPA scope).**
- **Auth:** Admin only

### `PATCH /api/v1/users/{user_id}`
**Update user role or TPA assignments.**
- **Auth:** Admin only

### `DELETE /api/v1/users/{user_id}`
**Deactivate a user.**
- **Auth:** Admin only

---

## External Upload

### `GET /api/v1/external/upload/{token}`
**Validate an external upload token and get case info.**
- **Auth:** None (token in URL is the credential)
- **Response:** Case display ID, what documents were requested
- **Business rules:** Token is a signed, time-limited JWT containing case_id and request_id

### `POST /api/v1/external/upload/{token}`
**Get presigned URLs for external document upload.**
- **Auth:** None (token validates)
- **Request body:** `{"documents": [{"filename": "...", "content_type": "..."}]}`
- **Response:** Array of presigned upload URLs

---

## Health

### `GET /api/v1/health`
**Health check.**
- **Auth:** None
- **Response:** `{"status": "healthy", "version": "1.0.0", "timestamp": "..."}`
