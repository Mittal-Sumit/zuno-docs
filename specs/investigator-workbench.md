# Investigator Workbench Spec

## Overview

The investigator workbench is the single workspace where an investigator reviews a case's documents, decides if more evidence is needed, contacts claimants/hospitals, logs follow-ups, and uploads findings. It must be mobile-responsive for on-site use.

## Screen Layout (from UI/UX mockups)

### Document Review Screen
- **Header:** "Review the TPA document set" + Investigator badge
- **Subheader:** Case display ID, claimant name, claim type
- **Document list:** Cards for each document (KYC, Lab reports, Hospital details, etc.)
  - Each card shows: document type, source ("Received from the TPA"), "Open" link
  - "Open" generates a presigned download URL and opens in a new tab / in-app viewer
- **Why this case came to you:** Box showing fraud model reasons and routing rule
- **Right sidebar:**
  - TAT clock (e.g., "Reimbursement clock, 10-12 days — Day 4")
  - "Do you need more documents?" with two actions:
    - "Yes, request documents" → navigates to document request screen
    - "No, send to Orbit" → triggers findings upload flow

### Document Request Screen
- **Header:** "Request documents" + case info
- **Who do we ask?** Checkboxes: Claimant, Hospital
- **How do we send it?** Checkboxes: SMS, Email
- **Which documents do you need?** Free text textarea
- **"Send request" button** + Cancel
- **Right sidebar:**
  - "Are the documents in on time?" — shows status per recipient (Waiting / Received)
  - "If the time runs out" — explanation of escalation

### Follow-Up Log
- **"Or follow up yourself"** section below document request
- **What did you do?** Radio: Phone call / Hospital visit
- **What was said or found?** Free text textarea
- **"Log follow up" button**

## Functional Requirements

### Document Viewing
- Investigator sees all documents associated with the case
- Documents grouped by source (TPA upload, claimant upload, hospital upload)
- Each document has a "type" label (from pipeline classification)
- Documents can be downloaded individually
- PDF viewer inline (or open in new tab)

### Document Request
- Investigator selects recipients (claimant, hospital, or both)
- Selects channel (SMS, email, or both)
- Describes what documents are needed (free text)
- System sends the request via SES/SNS
- Each request includes a unique presigned upload link for the recipient
- System tracks whether documents were received within TAT

### Follow-Up Logging
- Investigator logs phone calls and hospital visits
- Each log entry: type, summary, timestamp (auto), investigator (auto)
- Visible on the case timeline

### Findings Upload
- When investigation is complete (all documents reviewed, follow-ups done)
- Investigator writes a summary of findings
- Can attach additional documents (photos, notes)
- Submitting findings triggers Orbit AI report generation

### Case Actions from Workbench
- **Accept case** (from assigned status)
- **Reject case** (with reason, triggers reassignment)
- **Put on hold** (with reason, returns to Claims User)
- **Request documents** (from claimant/hospital)
- **Log follow-up** (phone call, hospital visit)
- **Upload findings** (triggers Orbit)

## Mobile Responsiveness

The workbench must work on mobile devices (investigators use phones/tablets on-site):
- Single-column layout on mobile
- Document list as a scrollable list (not a grid)
- Large touch targets for buttons
- File upload works from mobile camera
- Offline consideration: at minimum, show cached case data if network drops (stretch goal)

## Data Dependencies

- Case detail from `GET /api/v1/cases/{case_id}`
- Documents from the case detail response (documents array)
- Download URLs from `GET /api/v1/cases/{case_id}/documents/{doc_id}/download-url`
- Document request via `POST /api/v1/cases/{case_id}/request-documents`
- Follow-up logging via `POST /api/v1/cases/{case_id}/follow-ups`
- Findings upload via `POST /api/v1/cases/{case_id}/upload-findings`
