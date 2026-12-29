# Zuno GI — Claims Processing & Investigation Platform

## Product Overview

A single web-based platform that carries a health insurance claim from first receipt through document extraction, consistency checks, fraud-propensity flagging, the Claims User's investigation decision, investigator allocation, evidence gathering, Orbit AI report generation, the human final decision, and closure — with every step tracked against TAT SLAs.

**Client:** Zuno General Insurance  
**Builder:** Ganit Inc.  
**Version basis:** BRD v3, HLD v1.1, FRD v0.3 (Oct 2026)

## Business Context

- Zuno works with 7–8 Third-Party Administrators (TPAs) for health insurance claims
- ~5,000 claims/month processed; ~10% (500) go to investigation
- Current process: email, manual file consolidation, manual case allocation — slow, person-dependent, no real-time tracking
- This platform replaces that with an automated, tracked, role-scoped system

## Users & Roles

### Claims User (Zuno Claims Team)
- Specialised to a TPA; cases assigned on that basis
- Reviews consistency-check flags and fraud signals
- Decides whether a claim merits investigation
- Reviews Orbit AI report + colour-code after investigation
- Makes final decision (approve/repudiate)
- Sees KPIs for their own cases

### Investigator (Zuno Investigation Team)
- Auto-assigned cases by routing algorithm
- Accepts/rejects assignments with reason
- Reviews documents, requests additional documents from claimants/hospitals
- Uploads investigation findings
- Works on mobile on-site
- Sees KPIs for their own cases

### System Administrator (Zuno / Ganit)
- Manages users, roles, TPA-scope mapping (identities via Azure AD SSO)
- Manages business rules (routing, escalation, retention)
- Views analytics across all cases

### External Parties (no login)
- **Claimant / Hospital:** Receive SMS/email document requests; upload via secure presigned link
- **Payments Team:** Receive approved claims for settlement through existing processes
- **Supervisor:** Alerted when no eligible investigator available for reassignment

## Feature List with Acceptance Criteria

### F1: Claim Intake
- Claims arrive via API (main TPA), email, or manual upload (including download from TPA portal)
- Raw files land in S3; async pipeline triggers automatically
- **AC:** A claim uploaded manually appears in the case queue within 30 seconds with status "Processing"

### F2: Document Processing (GenAI team owns implementation)
- OCR extraction for English and Hindi documents (Amazon Bedrock)
- Document separation and classification (combined PDF or separate files)
- Field extraction and standardisation
- Case ID creation
- **AC:** A combined 25-page PDF is separated, classified, and fields extracted within the pipeline SLA

### F3: Claim Type Classification
- Identify cashless vs reimbursement from extracted data
- Start appropriate TAT clock (working-day aware)
- **AC:** Cashless claims show a 2-hour clock; reimbursement claims show 10–12 day clock

### F4: Name & Document Consistency Check
- Uses Claim Form / Health Card as primary reference
- Compares names across supporting documents (KYC, bills, discharge summary, prescription, lab report)
- Flags name mismatches and missing mandatory documents
- **AC:** A claim with a name mismatch across KYC and discharge summary shows a flag visible to Claims User before scoring

### F5: Mandatory Document Gating
- Block submission to fraud model when required documents are missing
- Claims User resolves by uploading missing documents
- **AC:** A claim missing a mandatory document cannot proceed to fraud scoring; a clear message tells the user what is missing

### F6: Fraud Propensity Scoring
- Every claim sent to existing Fraud Propensity Model (Account B via API)
- Returns flags and supporting signals (NOT a colour-code)
- **AC:** Fraud flags and reasons display on the case detail page within the pipeline SLA

### F7: Investigation Decision (Human Gate)
- Claims User reviews fraud flags and decides whether to investigate
- NOT an automatic route — the human decides
- If not investigated, claim advances through normal processing
- **AC:** Claims User sees fraud flags and a clear "Send to investigation" / "Continue normal processing" choice

### F8: Investigator Auto-Assignment
- Routing algorithm considers: required TAT, caseload, location, leave status
- Investigator notified; must accept or reject (with reason)
- On reject/leave/unavailable: auto-reassign to eligible investigator, else flag for manual / supervisor alert
- **AC:** When a claim is sent to investigation, an investigator is assigned within 1 minute and receives a notification

### F9: Investigator Workbench
- One workspace for all documents and evidence
- Review and download documents
- Request documents directly from claimant/hospital via SMS/email
- Put case on hold (returns to Claims User)
- Log phone call / hospital visit follow-ups
- Upload investigation findings
- Mobile-responsive for on-site work
- **AC:** Investigator can view all case documents, request additional documents, and upload findings from a single page

### F10: Document Request to External Parties
- Platform sends SMS/email requests directly to claimant and hospital
- Claimant/hospital receives a secure, no-login upload link (presigned S3)
- Track whether documents arrived within TAT
- If not: escalate; genuineness decision without report
- **AC:** Claimant receives an email with a working upload link; uploaded documents appear on the case within 1 minute

### F11: Orbit AI Report
- After investigation, Orbit AI (Account B via API) ingests investigator's findings
- Produces full report including colour-code and metrics
- Attached read-only to the case
- Claims team notified
- Orbit also emails report to Claims and Investigation teams
- **AC:** After investigator uploads findings, Orbit report appears on the case within the pipeline SLA with a colour-code visible

### F12: Final Decision & Closure
- Claims User reads fraud flags + Orbit report + colour-code
- Decides: Approve (hand to Payments) or Repudiate (close)
- Outcome recorded; TAT clock stops
- Feedback row links fraud flags, Orbit output, and final decision
- **AC:** After decision, case status changes to Closed, clock stops, TPA is informed

### F13: Notifications
- In-app notification centre + notifications page
- Outbound email for document requests
- Event alerts: reassignment, email send failure, over-TAT, OCR failure
- **AC:** Every state change produces an in-app notification for the relevant user(s) within 5 seconds

### F14: Dashboard & Analytics
- Role-scoped KPI dashboards
- Backlog landing page with filters (Pending, In Progress, On Hold, Over TAT)
- Vertical claim timeline with timestamps
- Excel export for dashboards and backlogs
- **AC:** Admin sees all cases; Claims User / Investigator see only their own. Filters and export work correctly.

### F15: User & Access Management
- Azure AD SSO for all three internal roles
- TPA-level data scoping enforced server-side
- System Administrator manages user-role-TPA mappings
- **AC:** A Claims User assigned to TPA-A sees zero cases from TPA-B

## Out of Scope (This Phase)

- Payment and settlement execution
- Automated retrieval from TPA portals (browser automation, OTP/CAPTCHA)
- Customer resolution follow-up communications / reminder cadences
- Advanced authentication (device-binding, conditional access)
- Doctor availability / registration number checks
- Building or redesigning the fraud propensity model or Orbit AI
- Anything not explicitly in scope above

## Glossary

- **TPA:** Third-Party Administrator — processes health insurance claims on behalf of insurers
- **TAT:** Turnaround Time — SLA clock for case processing
- **Cashless claim:** Hospital bills the insurer directly; TAT ~2 hours
- **Reimbursement claim:** Patient pays, then claims back; TAT ~10–12 working days
- **Orbit AI / OrbitAI:** Zuno's existing LLM-based investigation report generator
- **Fraud Propensity Model:** Zuno's existing ML model that scores claim fraud risk
- **Account B:** Separate AWS account hosting Fraud Model and OrbitAI, accessed via API
- **Colour-code:** Orbit AI's output rating (green/yellow/red/deep-red)
- **KYC:** Know Your Customer documents
- **Presigned URL:** Time-limited S3 URL allowing upload/download without AWS credentials
