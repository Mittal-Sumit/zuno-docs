# Decision & Closure Spec

## Overview

The final decision is always made by a Claims User. There are two paths:
1. **With investigation:** Claims User reviews fraud flags + Orbit AI report, then decides
2. **Without investigation:** Claims User reviews fraud flags only (normal processing path)
3. **Escalated (no report):** Documents not received within TAT, decision without Orbit report

## Review Screen (from UI/UX mockups)

### "Review the fraud score and Orbit report" screen
- **Left column — Fraud score card:**
  - Score value from fraud model
  - "Reasons the model gave" — list of flag reasons (e.g., "Two bills cover the same days at different hospitals")
  - Badge: "Fraud model"
- **Right column — Investigation report card:**
  - "Written by Orbit, Zuno's LLM tool, from the document set. Attached to the case."
  - "What Orbit found" — summary of findings
  - "Documents it read" — list of documents Orbit analysed
  - Badge: "Orbit"
- **Bottom:** "Continue to decision" button + "Back to case" link
- **Note panel:** "If the assigned reviewer is not available, the case waits. There is no backup."

### "Is the claim genuine?" decision screen
- **Header:** "Is the claim genuine?"
- **Subheader:** Case display ID, claimant name, claim type
- **Decision options:**
  - "Yes, approve" — "We inform the TPA and the claim is settled."
  - "No, repudiate and close" — "We inform the TPA and the claimant."
- **Reason textarea:** "Reason for your decision" (required)
  - Helper text: "We keep this with the case and share the outcome with the fraud model."
- **"Send decision" button** + Cancel
- **Right sidebar — "What we hold":**
  - TPA: Document set
  - Fraud model: Score and reasons
  - Orbit: Investigation report
  - TAT clock: "Stops when you send the decision"

### Escalated case screen (no Orbit report)
- **Header:** "Is the claim genuine?" + "Escalated, no report" badge
- **Context cards:**
  - "What happened" — explains documents were requested but not received within TAT, case escalated, no Orbit report available
  - "Reminders sent" — confirmation that reminders went to claimant and hospital
- **Decision options:**
  - "Genuine, keep the case open" — case stays open, pending further documents
  - "Not genuine, repudiate" — close and inform TPA and claimant

### Outcome recorded screen
- **Header:** "Outcome recorded"
- **Message:** "CASE-XXXX, [name] is closed. We stopped the clock and told the people who need to know."
- **Right sidebar — "What we did":**
  - Decision: Approved/Repudiated
  - Reimbursement clock: Stopped on day X
  - TPA: Informed, claim settled (or informed, case closed)
  - Fraud model: Outcome sent back
- **Actions:** "Open case queue" + "See overview"

## Business Rules

### Pre-Decision Checks
- Fraud scoring must be complete before final decision
- If investigated: Orbit report must be available (or case must be in escalated state)
- Claims User must be assigned to the case's TPA

### On Approve
1. Status → `closed_approved`
2. TAT clock stops
3. Notification to Payments team (downstream, via existing process)
4. Notification to TPA: claim settled
5. Feedback row recorded: fraud flags + Orbit colour-code + "approved" + reason
6. Outcome sent back to fraud model (for model quality loop)
7. Audit event: `final_decision` with `outcome=approved`

### On Repudiate
1. Status → `closed_repudiated`
2. TAT clock stops
3. Notification to TPA: claim repudiated
4. Notification to claimant: claim repudiated
5. Feedback row recorded: fraud flags + Orbit colour-code + "repudiated" + reason
6. Outcome sent back to fraud model
7. Audit event: `final_decision` with `outcome=repudiated`

### On Escalated — "Genuine, keep open"
1. Status stays `escalated` (or transitions to a re-opened state)
2. TAT clock pauses
3. Re-request documents from claimant/hospital
4. When documents arrive, case resumes normal flow

### On Escalated — "Not genuine, repudiate"
1. Same as repudiate above, but noted as "repudiated without investigation report"

## Feedback Loop

The feedback row links:
- Fraud model flags and signals
- Orbit AI colour-code and cited evidence
- Human decision (approved / repudiated)
- Whether the Orbit summary was edited by the Claims User
- Reason for decision

This data feeds back to the fraud model for quality improvement (out of scope for platform to build, but the data must be stored and accessible via API).

## Data Model

```sql
CREATE TABLE decisions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id) UNIQUE,
    decision VARCHAR(20) NOT NULL CHECK (decision IN ('approved', 'repudiated')),
    reason TEXT NOT NULL,
    decided_by UUID NOT NULL REFERENCES users(id),
    decided_at TIMESTAMP NOT NULL DEFAULT NOW(),
    fraud_flags_snapshot JSONB,
    orbit_colour_code VARCHAR(20),
    orbit_report_version INTEGER,
    is_escalated BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT NOW()
);
```
