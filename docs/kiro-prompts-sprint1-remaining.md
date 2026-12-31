# Sprint 1 Remaining Prompts — Use All 930 Credits Today

## Priority order and credit budget

| # | Prompt | Est. Credits | Running Total |
|---|---|---|---|
| 5 | Backend — All remaining endpoints + richer seed data | ~120 | 120 |
| 6 | Case Queue page (landing page) | ~80 | 200 |
| 7 | Case Detail page (most complex) | ~100 | 300 |
| 8 | Find Case / Search page | ~50 | 350 |
| 9 | Investigator Workbench | ~90 | 440 |
| 10 | Decision + Closure pages | ~90 | 530 |
| 11 | Dashboard page | ~80 | 610 |
| 12 | Notification page | ~50 | 660 |
| 13 | Admin pages (Users + TPA) | ~70 | 730 |
| 14 | External Upload page | ~50 | 780 |
| 15 | Frontend tests (Vitest + MSW) | ~80 | 860 |
| 16 | Backend tests (pytest) | ~70 | 930 |

Stop wherever you run out. Everything above 660 is bonus.

---

## Prompt 5: Backend — All Remaining Endpoints + Rich Seed Data

**Attach:** specs/case-api.md, specs/routing.md, specs/decision-closure.md, specs/notifications.md, specs/dashboard.md, schemas/database.sql

```
I have a FastAPI backend with these endpoints already built:
- POST /api/v1/auth/dev-login
- GET /api/v1/users/me
- GET /api/v1/tpas
- POST /api/v1/cases
- GET /api/v1/cases
- GET /api/v1/cases/{case_id}
- PATCH /api/v1/cases/{case_id}
- POST /api/v1/cases/{case_id}/submit
- POST /api/v1/cases/{case_id}/documents/upload-url
- GET /api/v1/notifications

Build ALL the remaining endpoints. Read the attached specs for the
full contract. Use the existing code patterns (routers, services,
schemas, auth dependencies).

### Assignment endpoints (app/routers/assignments.py)

1. POST /api/v1/cases/{case_id}/assign
   - Auto-route to best investigator, or manually assign if investigator_id provided
   - For now, auto-routing just picks the investigator with the fewest active cases
   - Status → assigned, creates assignment record

2. POST /api/v1/cases/{case_id}/assignments/{assignment_id}/accept
   - Auth: assigned investigator only
   - Status → under_investigation

3. POST /api/v1/cases/{case_id}/assignments/{assignment_id}/reject
   - Request: { reason }
   - Triggers re-routing (pick next investigator)

4. POST /api/v1/cases/{case_id}/hold
   - Auth: investigator
   - Request: { reason }
   - Status → on_hold, TAT clock pauses

5. POST /api/v1/cases/{case_id}/resume
   - Auth: claims_user
   - Status → under_investigation, TAT clock resumes

6. POST /api/v1/cases/{case_id}/reassign
   - Request: { investigator_id (optional), reason }

### Investigation endpoints (app/routers/investigation.py)

7. POST /api/v1/cases/{case_id}/request-documents
   - Request: { recipient_type: "claimant"|"hospital", channel: "email"|"sms", contact, documents_needed }
   - Creates a document_request record with upload_token (JWT, 24hr expiry)
   - For now, just save the record (no actual email/SMS)

8. GET /api/v1/cases/{case_id}/document-requests
   - Returns list of document requests with status (pending/received)

9. POST /api/v1/cases/{case_id}/follow-ups
   - Request: { note_type: "phone_call"|"hospital_visit", content }
   - Creates a case_note record

10. POST /api/v1/cases/{case_id}/upload-findings
    - Request: { summary, document_ids }
    - Status → pending_orbit_report
    - For now, after 1 second (simulated), auto-create a mock orbit report

### Case action endpoints (add to app/routers/cases.py)

11. POST /api/v1/cases/{case_id}/submit-for-scoring
    - Status → pending_scoring
    - Simulate: after saving, immediately create mock fraud flags on the case
    - Mock fraud flags: [
        { flag: "overlapping_billing", signal: "Two bills cover same dates at different hospitals", severity: "high" },
        { flag: "early_claim", signal: "Claim filed 3 weeks after policy started", severity: "medium" }
      ]
    - Status → scored

12. POST /api/v1/cases/{case_id}/investigation-decision
    - Request: { decision: "investigate"|"skip_investigation", reason }
    - If investigate: auto-assign, status → pending_assignment → assigned
    - If skip: status → pending_decision

13. POST /api/v1/cases/{case_id}/final-decision
    - Request: { decision: "approved"|"repudiated", reason }
    - Status → closed_approved or closed_repudiated
    - Stops TAT clock
    - Creates decision record + feedback record

### Pipeline write-back (app/routers/pipeline.py)

14. POST /api/v1/cases/{case_id}/pipeline-results
    - Auth: service token (or any authenticated user in dev mode)
    - Request: { pipeline_run_id, stage, version, results, error }
    - Stores in pipeline_results table
    - Updates case fields based on stage
    - Idempotent on (pipeline_run_id, stage, version)

### Dashboard endpoints (app/routers/dashboard.py)

15. GET /api/v1/dashboard/kpis
    - Query: date_from, date_to, tpa_id
    - Response: { claims_received, claims_by_type: {cashless, reimbursement},
      clocks_at_risk, sent_for_investigation, cases_waiting_no_backup,
      over_tat_count, approved_count, repudiated_count, average_tat_days }
    - Computed from actual case data in DB

16. GET /api/v1/dashboard/tat-watchlist
    - Open cases sorted by TAT urgency (least time remaining first)
    - Limit: 20

17. GET /api/v1/dashboard/investigator-workload
    - Active case count per investigator
    - Response: [ { investigator_id, investigator_name, active_cases, max_caseload } ]

18. GET /api/v1/dashboard/export
    - Query: format=xlsx, status, date_from, date_to
    - Returns Excel file using openpyxl
    - Columns: Case ID, Claimant, Claim Type, Status, TPA, Assigned To, TAT Deadline, Created

### User admin endpoints (app/routers/users.py)

19. GET /api/v1/users — List all users (admin only)
20. GET /api/v1/users/{user_id} — Get user detail
21. POST /api/v1/users — Create user (admin)
22. PATCH /api/v1/users/{user_id} — Update user (admin)
23. DELETE /api/v1/users/{user_id} — Deactivate user (soft delete)

### TPA admin endpoints (add to app/routers/tpas.py)

24. POST /api/v1/tpas — Create TPA (admin)
25. PATCH /api/v1/tpas/{tpa_id} — Update TPA (admin)

### External upload (app/routers/external.py)

26. GET /api/v1/external/upload/{token} — Validate token, return case display ID
27. POST /api/v1/external/upload/{token} — Get presigned upload URLs

### Notification endpoints (update app/routers/notifications.py)

28. GET /api/v1/notifications — Full list with pagination (already exists, enhance it)
29. POST /api/v1/notifications/{id}/read — Mark one as read
30. POST /api/v1/notifications/read-all — Mark all as read

### Enrich the seed data (update app/db/seed.py)

Add more sample data to make all pages look realistic:

**Cases (expand to 15):**
- 2 in draft (by Meena)
- 2 in processing/pending_review  
- 2 in scored (with mock fraud flags)
- 2 in assigned/under_investigation (assigned to Rajiv)
- 1 on_hold (with hold reason note)
- 1 in pending_decision (with orbit report)
- 1 in escalated
- 2 closed_approved
- 2 closed_repudiated

Each case should have:
- Realistic Indian names, hospitals, policy numbers
- 2-4 documents each (claim_form.pdf, kyc.jpg, discharge_summary.pdf, lab_reports.pdf)
- Audit events matching the case status history
- TAT deadlines (some past = over_tat, some upcoming)

**Assignments (for investigation cases):**
- Rajiv assigned to 4 cases, accepted 3, rejected 1 (with reason)

**Notifications (10 for Meena, 5 for Rajiv):**
- Mix of read and unread
- Types: case_created, pipeline_completed, case_assigned, over_tat_warning, documents_received

**Case notes (for investigation cases):**
- 2 phone call logs
- 1 hospital visit log

**Document requests:**
- 2 pending, 1 received

**Decisions (for closed cases):**
- 2 approved with reasons
- 2 repudiated with reasons

**Mock orbit report (for pending_decision case):**
- colour_code: "amber"
- summary: "Investigation findings indicate minor discrepancies in billing dates..."
- documents_analysed: ["claim_form", "discharge_summary", "lab_reports"]

**Add 2 more investigators:**
- Anita Verma (anita@zuno.com, investigator, location: Mumbai)
- Suresh Kumar (suresh@zuno.com, investigator, location: Delhi)
```

---

## Prompt 6: Case Queue Page (Landing Page)

**Attach:** specs/dashboard.md, specs/case-api.md + paste the Case Queue mockup image if you have it, otherwise describe it

```
Build the Case Queue page — this is the landing page users see after
login. It shows their filtered backlog of cases.

### Page: src/pages/CaseQueue.tsx

**Filter tabs (horizontal, top):**
- All | Pending | In Progress | On Hold | Over TAT | Closed
- Each tab shows a count badge (from API)
- "All" is default selected
- Tab mapping to API status filters:
  - Pending: created, processing, pending_review, pending_scoring, scored
  - In Progress: pending_assignment, assigned, under_investigation, pending_orbit_report, pending_decision
  - On Hold: on_hold
  - Over TAT: any status where is_over_tat=true
  - Closed: closed_approved, closed_repudiated

**Case table:**
- Columns: Case (display_id + claimant name), Claim type, Waiting on, Clock, Status
- "Waiting on" shows a descriptive badge:
  - processing → "Pipeline"
  - pending_review → "Claims User"
  - scored → "Claims User" 
  - assigned → "Investigator"
  - under_investigation → "Investigator"
  - on_hold → "Claims User"
  - pending_decision → "Claims User"
- "Clock" shows time remaining in human-readable format:
  - "> 1 day": "6 days left"
  - "< 1 day": "4h 20m left" (orange text)
  - "< 1 hour": "35 min left" (red text, bold)
  - Over TAT: "2 days overdue" (red background badge)
- "Status" badge with colors:
  - Draft: gray
  - Processing/Pending: blue
  - In Progress: teal
  - On Hold: yellow/amber
  - Over TAT: red
  - Approved: green
  - Repudiated: red

**Preview sidebar (right, appears when a row is clicked):**
- Case display ID + claimant name (large)
- Status badge
- Claim type + TPA name
- "Waiting on" with description
- TAT clock (prominent, with colored urgency)
- Hospital name
- Claimed amount (₹ formatted)
- "Open this case →" button (navigates to /cases/{id})

**Pagination:**
- "Load more" button at bottom (cursor-based)
- Shows "Showing X of Y cases"

### API calls
- GET /api/v1/cases with query params for the active filter tab
- Refetch when tab changes
- Use TanStack Query with keepPreviousData for smooth tab switching

### Hooks
- src/hooks/useCases.ts — add useCaseList(filters) and useCaseStatusCounts()

### Styling
- Table rows have subtle hover effect (light gray background)
- Selected row has teal left border
- Preview sidebar slides in from right with subtle animation
- Responsive: on mobile, table becomes card list, no sidebar
- Match the overall app shell styling from the Upload Claim page
```

---

## Prompt 7: Case Detail Page

**Attach:** specs/case-api.md (GET /cases/{case_id} section), specs/case-lifecycle.md

```
Build the Case Detail page — the most content-rich page in the app.
It shows everything about a case: timeline, documents, flags,
assignment, and action buttons based on the case's current status.

### Page: src/pages/CaseDetail.tsx

Route: /cases/:caseId

**Header section:**
- Case display ID (large, e.g., "PA-2026-11820")
- Status badge (colored)
- Claim type badge
- TAT clock (prominent): "Reimbursement clock — Day 4 of 10-12 days"
  with colored urgency indicator
- Claimant name, hospital, policy number, claimed amount
- TPA name

**Left column (~65% width):**

*Timeline card:*
- Vertical timeline showing all audit events chronologically
- Each event: icon + title + actor name + timestamp + details
- Event types with icons:
  - case_created: 📋 "Case created"
  - pipeline_completed: ⚙️ "Documents processed"
  - submitted_for_scoring: 📊 "Submitted for fraud scoring"
  - scored: 🎯 "Fraud score received"
  - investigation_decision: 🔍 "Sent for investigation" or "Normal processing"
  - case_assigned: 👤 "Assigned to [name]"
  - case_accepted: ✅ "Accepted by [name]"
  - documents_requested: 📨 "Documents requested from [recipient]"
  - follow_up_logged: 📞 "Phone call logged" / 🏥 "Hospital visit logged"
  - findings_uploaded: 📄 "Findings uploaded"
  - orbit_report_ready: 🤖 "Orbit report generated"
  - final_decision: ⚖️ "Approved" or "Repudiated"
- Use actual emoji or Lucide icons, not emoji text
- Timeline scrolls if long

*Documents card:*
- List of documents grouped by source (TPA upload, Investigator, External)
- Each: filename, type badge, "View" button (opens presigned URL in new tab)
- "Upload document" button (if status allows)

*Notes card (if any):*
- Phone calls and hospital visit logs
- Each: type icon + content + author + timestamp

**Right column (~35% width):**

*Action buttons card (changes based on status):*
- pending_review: "Submit for scoring" button
- scored: "Send for investigation" / "Process normally" buttons
  + Fraud flags display (flag name + signal + severity badge)
- assigned (if current user is the investigator): "Accept" / "Reject" buttons
- under_investigation: "Request documents" / "Log follow-up" / "Upload findings" / "Put on hold" buttons
- on_hold (if claims_user): "Resume" button
- pending_decision: "Review & decide" button (links to decision page)
- closed_*: "Decision" card showing outcome + reason

*Fraud flags card (if scored):*
- Each flag: severity badge (High=red, Medium=orange, Low=yellow) + signal text

*Assignment card (if assigned):*
- Investigator name + status (assigned/accepted)
- Assigned at timestamp

*Orbit report card (if available):*
- Colour code badge (Red/Amber/Green)
- Summary text (truncated, "Read full report" link)
- "Documents analysed" list

### API calls
- GET /api/v1/cases/{case_id} — full detail with timeline, documents, flags, etc.
- Action buttons call the respective POST endpoints
- After each action, refetch the case detail

### Hooks
- src/hooks/useCaseDetail.ts — useCaseDetail(caseId)
- src/hooks/useCaseActions.ts — useSubmitForScoring(), useInvestigationDecision(),
  useAcceptAssignment(), useRejectAssignment(), usePutOnHold(), useResumeCase()

### Styling
- Two-column layout on desktop, stacked on mobile
- Cards have white background, subtle shadow, rounded corners
- Timeline has a vertical teal line connecting events
- Action buttons are prominent — primary action in teal, secondary in gray outline
- Fraud flags have colored left border matching severity
```

---

## Prompt 8: Find Case / Search Page

**Attach:** specs/case-api.md (search section)

```
Build the Find Case page — a simple search interface.

### Page: src/pages/FindCase.tsx

Route: /find

**Layout:**
- Large search input at top: "Search by case ID, claimant name, policy number, or hospital"
- Search icon on the left, clear button on the right
- Search triggers on Enter key or after 500ms debounce

**Results area:**
- Shows matching cases in the same table format as Case Queue
- Columns: Case ID, Claimant, Hospital, Claim type, Status, Created date
- Clicking a row navigates to /cases/{id}
- "No results" state: "No cases found for '[query]'"
- "Start typing" state: "Search across all your cases"

### API
- GET /api/v1/cases/search?q={query}
- Use TanStack Query with enabled: query.length >= 2

### Hook
- src/hooks/useSearch.ts — useCaseSearch(query)

This is a simple page — keep it clean, don't over-engineer.
```

---

## Prompt 9: Investigator Workbench

**Attach:** specs/investigator-workbench.md, specs/case-api.md

```
Build the Investigator Workbench — the workspace where an investigator
reviews documents, requests more evidence, logs follow-ups, and
uploads findings.

### Page: src/pages/InvestigatorWorkbench.tsx

Route: /cases/:caseId/investigate (or rendered within CaseDetail when
user is the assigned investigator and case is under_investigation)

**Document review section:**
- Header: "Review the TPA document set"
- List of documents as cards:
  - Document type badge (KYC, Claim form, Lab report, etc.)
  - Filename
  - Source: "Received from TPA" / "Uploaded by claimant" / "Your upload"
  - "Open" button → opens presigned download URL in new tab

**"Why this case came to you" card:**
- Shows fraud flags that triggered investigation
- Each: flag name + signal text + severity badge

**Right sidebar:**
- TAT clock card: "Reimbursement clock — Day 4 of 10-12"
- Action card: "Do you need more documents?"
  - "Yes, request documents" button → opens request modal
  - "No, upload findings" button → opens findings modal

**Request Documents Modal:**
- "Who do we ask?" — Checkboxes: Claimant, Hospital
- "How do we send it?" — Checkboxes: SMS, Email
- "Contact" — input field (email or phone)
- "Which documents do you need?" — Textarea
- "Send request" button
- Calls POST /api/v1/cases/{case_id}/request-documents

**Pending requests section (below documents):**
- Shows existing document requests
- Each: recipient type + channel + status (Waiting / Received) + requested date
- From GET /api/v1/cases/{case_id}/document-requests

**Log Follow-up section:**
- "What did you do?" — Radio: Phone call / Hospital visit
- "What was said or found?" — Textarea
- "Log follow-up" button
- Calls POST /api/v1/cases/{case_id}/follow-ups

**Upload Findings Modal:**
- "Investigation summary" — Large textarea
- "Attach documents" — File upload (reuse the upload component from Upload Claim)
- "Submit findings" button
- Calls POST /api/v1/cases/{case_id}/upload-findings
- After success: show toast "Findings submitted. Orbit report will be generated."

### Styling
- Clean, focused layout — this is a work tool used on mobile too
- Modals for request documents and upload findings (don't navigate away)
- Cards with clear visual hierarchy
- Mobile responsive — single column, large touch targets
```

---

## Prompt 10: Decision + Closure Pages

**Attach:** specs/decision-closure.md, specs/case-api.md

```
Build the decision flow — 3 connected screens that a Claims User 
goes through to approve or repudiate a claim.

### Screen 1: Fraud & Orbit Review (src/pages/FraudReview.tsx)

Route: /cases/:caseId/review

**Two-column layout:**

*Left column — Fraud Score card:*
- Header: "Fraud score" with "Fraud model" badge
- List of fraud flags from the case:
  - Each: severity badge (High/Medium/Low) + signal text
  - e.g., "Two bills cover the same days at different hospitals"
- "Reasons the model gave" subheader

*Right column — Orbit Report card:*
- Header: "Investigation report" with "Orbit" badge
- Colour code badge (Red/Amber/Green) — large, prominent
- "What Orbit found" — summary text
- "Documents it read" — list of document types analysed
- "View full report" link (opens PDF via presigned URL)

*If no Orbit report (escalated case):*
- Show "Escalated — no report" badge
- "What happened" explanation card
- "Reminders sent" confirmation

**Bottom:** "Continue to decision →" button + "Back to case" link

### Screen 2: Final Decision (src/pages/FinalDecision.tsx)

Route: /cases/:caseId/decide

**Header:** "Is the claim genuine?"
**Subheader:** Case display ID, claimant name, claim type

**Decision options (radio cards, large):**
- "Yes, approve" — "We inform the TPA and the claim is settled."
  Green left border, green radio
- "No, repudiate and close" — "We inform the TPA and the claimant."
  Red left border, red radio

**Reason textarea:** "Reason for your decision" (required, min 20 chars)
- Helper text: "We keep this with the case and share the outcome with the fraud model."

**"Send decision" button (teal, prominent) + Cancel**

**Right sidebar — "What we hold":**
- TPA: Document set ✓
- Fraud model: Score and reasons ✓
- Orbit: Investigation report ✓ (or ✗ if escalated)
- Clock: "Stops when you send the decision"

Calls POST /api/v1/cases/{case_id}/final-decision

### Screen 3: Outcome Recorded (src/pages/OutcomeRecorded.tsx)

Route: /cases/:caseId/outcome (shown after successful decision)

**Header:** "Outcome recorded" with green checkmark

**Message:** "PA-2026-11820, Rajesh Iyer is closed. We stopped the
clock and told the people who need to know."

**Right sidebar — "What we did":**
- Decision: Approved ✓ (or Repudiated)
- Reimbursement clock: Stopped on day 6 ✓
- TPA: Informed, claim settled ✓
- Fraud model: Outcome sent back ✓

**Actions:** "Open case queue" button + "See overview" link

### Navigation flow
FraudReview → FinalDecision → OutcomeRecorded
Back buttons on each step. Can also navigate directly if case is in
the right status.
```

---

## Prompt 11: Dashboard Page

**Attach:** specs/dashboard.md

```
Build the Overview Dashboard — the KPI and monitoring view.

### Page: src/pages/Dashboard.tsx

Route: /dashboard

**Date range selector (top right):**
- Preset buttons: Today | 7 days | 30 days | 90 days | Custom
- Default: 30 days

**KPI tiles row (4 cards, equal width):**

1. "Claims received" — Large number + breakdown below
   "5 claims — 2 cashless, 3 reimbursement"
   
2. "Clocks at risk" — Large number in orange/red
   "2 — Both on the 2 hour cashless clock"
   
3. "Sent for investigation" — Ratio
   "1 of 5" with a mini progress bar
   
4. "Cases waiting" — Large number
   "1 case with no eligible investigator"

**TAT Watchlist (main area, ~65% width):**
- Table sorted by TAT urgency (least time remaining first)
- Columns: Case, Claim type, Waiting on, Time remaining
- Time remaining color-coded: green (> 50%), orange (< 50%), red (< 20%)
- Clicking a row navigates to /cases/{id}
- Max 20 rows

**Investigator Workload (right sidebar, ~35% width):**
- Horizontal bar chart or stacked bar list
- Each investigator: name + bar showing active cases vs max caseload
- Sorted by caseload (highest first)
- Bar color: teal if under 70% capacity, orange if 70-90%, red if > 90%

**KPI numbers should be large (28-32px), bold, with a small trend
indicator if possible (↑ or ↓ vs previous period).**

### API calls
- GET /api/v1/dashboard/kpis?date_from=...&date_to=...
- GET /api/v1/dashboard/tat-watchlist?limit=20
- GET /api/v1/dashboard/investigator-workload
- Refetch when date range changes

### Hooks
- src/hooks/useDashboard.ts — useKPIs(dateRange), useTatWatchlist(), useInvestigatorWorkload()

### Styling
- KPI tiles: white cards with subtle shadow, number is large and bold
- Use a simple chart library (recharts) for the workload bars if installed,
  otherwise use styled divs for horizontal bars
- Dashboard should feel data-dense but not cluttered
- Responsive: KPI tiles wrap to 2x2 on tablet, stack on mobile
```

---

## Prompt 12: Notifications Page

**Attach:** specs/notifications.md

```
Build the Notifications page and enhance the notification bell.

### Notification Bell (update src/components/AppShell.tsx)

- Bell icon in top bar with red badge showing unread count
- Clicking the bell opens a dropdown panel (not a new page):
  - Header: "Notifications" + "Mark all as read" link
  - List of recent 5 notifications (most recent first)
  - Each: icon + title + message preview (truncated) + time ago
  - Unread: white background, bold title
  - Read: light gray background
  - Clicking a notification: marks as read + navigates to the case
  - Footer: "View all notifications" link → /notifications

### Notifications Page (src/pages/Notifications.tsx)

Route: /notifications

- Full list of notifications with pagination
- Filter tabs: All | Unread
- Each notification card:
  - Event type icon (same as timeline icons)
  - Title (bold if unread)
  - Full message
  - Case display ID link
  - Relative timestamp ("2 hours ago", "Yesterday")
  - "Mark as read" button (if unread)
- "Mark all as read" button at top
- Empty state: "No notifications" with bell icon

### API calls
- GET /api/v1/notifications?is_read=false → bell badge count
- GET /api/v1/notifications?limit=5 → bell dropdown
- GET /api/v1/notifications?limit=25&cursor=... → full page
- POST /api/v1/notifications/{id}/read
- POST /api/v1/notifications/read-all

### Hook
- Update src/hooks/useNotifications.ts with useNotifications(filters),
  useMarkRead(), useMarkAllRead()
```

---

## Prompt 13: Admin Pages

**Attach:** specs/case-api.md (Users and TPAs sections)

```
Build the admin pages — User Management and TPA Management.
These are only visible to users with role "admin".

### User Management (src/pages/AdminUsers.tsx)

Route: /admin/users

**User list table:**
- Columns: Name, Email, Role (badge), TPAs assigned, Status (Active/Inactive), Actions
- Role badges: TPA User (blue), Investigator (purple), Claims User (teal), Admin (red)
- Actions: Edit, Deactivate

**"Add user" button → opens modal:**
- Display name (text input)
- Email (text input)
- Azure AD OID (text input, with helper text "From Entra ID")
- Role (dropdown: TPA User, Investigator, Claims User, Admin)
- TPA assignments (multi-select checkboxes, from GET /tpas)
- If Investigator role, show extra fields:
  - Max caseload (number, default 10)
  - Location (text input)
- "Save" button

**Edit user modal:** Same form, pre-filled

**Deactivate:** Confirmation dialog → soft delete

### TPA Management (src/pages/AdminTPAs.tsx)

Route: /admin/tpas

**TPA list table:**
- Columns: Name, Code, Status (Active/Inactive), Users assigned, Actions
- Actions: Edit

**"Add TPA" button → modal:**
- TPA name (text input)
- Code (text input, uppercase, e.g., "PARA")
- "Save" button

### Navigation
- Add "Admin" section to sidebar (only visible for admin role)
- Sub-links: Users, TPAs
- Guard these routes — redirect non-admins to case queue

### API calls
- GET/POST/PATCH/DELETE /api/v1/users
- GET/POST/PATCH /api/v1/tpas
```

---

## Prompt 14: External Upload Page

**Attach:** specs/external-upload.md

```
Build the External Upload page — a minimal, no-login page for
claimants and hospitals to upload requested documents.

### Page: src/pages/ExternalUpload.tsx

Route: /upload/:token (NOT protected by auth — no login required)

**This page does NOT use the AppShell.** It has its own minimal layout:
- White background, centered content, max-width 600px
- Zuno logo at top (small)

**Flow:**
1. On mount: GET /api/v1/external/upload/{token}
   - If valid: show upload form with case display ID
   - If invalid/expired: show "This link has expired" message with
     "Contact your insurer for a new link" text

2. **Upload form:**
   - Header: "Send the documents we asked for"
   - Subtext: "We need a few more papers to finish your claim. You can send them here."
   - Case reference card: "Your claim — PA-2026-11820" (pink/rose card)
   - "Who is sending these?" — Radio: Claimant / Hospital
   - File upload slots:
     - "Document 1" file input
     - "Document 2" file input
     - "+ Add another document" link (adds more slots, max 10)
   - Helper: "Photos and PDFs both work."
   - "Send documents" button (teal, full width)

3. On submit:
   - POST /api/v1/external/upload/{token} with file metadata
   - Upload files to presigned URLs
   - Show success message: "Documents received. Thank you."

**Styling:**
- Very simple, friendly, non-technical — claimants may not be tech-savvy
- Large text, big buttons, clear instructions
- Mobile-first (most claimants will open the SMS link on their phone)
- No sidebar, no navigation, no login prompt
- Badge at top: "For claimants and hospitals"
```

---

## Prompt 15: Frontend Tests

**Attach:** none needed, Kiro reads existing code

```
Add Vitest + MSW test infrastructure and write component tests for
the main pages.

### Setup
1. Install: vitest, @testing-library/react, @testing-library/jest-dom,
   @testing-library/user-event, msw
2. Configure Vitest in vite.config.ts
3. Create src/test/setup.ts with testing-library matchers
4. Create src/test/msw/handlers.ts with mock API handlers for all endpoints
   - Use the sample data format from the actual API responses
5. Create src/test/msw/server.ts — MSW server setup

### Mock handlers (src/test/msw/handlers.ts)
Return realistic sample data matching our seed data:
- GET /users/me → Meena, TPA User
- GET /cases → 5 sample cases with varied statuses
- GET /cases/:id → full case detail with timeline, documents, flags
- GET /tpas → 3 TPAs
- GET /notifications → 3 unread notifications
- GET /dashboard/kpis → sample KPI numbers
- POST /auth/dev-login → mock JWT
- POST /cases → created case
- POST /cases/:id/documents/upload-url → mock presigned URL

### Tests to write (one file per page)

src/pages/__tests__/LoginPage.test.tsx:
- Renders login form with email and password inputs
- Renders all 5 role chips
- Clicking a role chip selects it (visual change)
- Submitting calls POST /auth/dev-login with selected role
- Redirects to /upload-claim on success

src/pages/__tests__/CaseQueue.test.tsx:
- Renders filter tabs with counts
- Renders case table with sample data
- Clicking a tab filters the list
- Clicking a row shows preview sidebar
- "Open this case" button navigates to case detail

src/pages/__tests__/CaseDetail.test.tsx:
- Renders case header with status and TAT
- Renders timeline events
- Renders documents list
- Shows correct action buttons based on status
- Renders fraud flags when present

src/pages/__tests__/UploadClaim.test.tsx:
- Renders step 1 with form fields
- Validates required fields
- Step navigation works
- File upload shows progress

src/pages/__tests__/Dashboard.test.tsx:
- Renders 4 KPI tiles with numbers
- Renders TAT watchlist table
- Renders investigator workload bars

Aim for ~80% coverage on the main pages. Don't test styling,
test behavior and data rendering.
```

---

## Prompt 16: Backend Tests (pytest)

**Attach:** specs/case-api.md, schemas/database.sql

```
Write comprehensive pytest tests for all backend endpoints.

### Test infrastructure (if not already set up)
- tests/conftest.py with:
  - Async test client using httpx.AsyncClient
  - Test PostgreSQL database (use testcontainers or SQLite for speed)
  - Test user fixtures (one per role: tpa_user, investigator, claims_user, admin)
  - Auth helper: generate_test_token(user) → JWT
  - Database seed helper: create sample TPA, users, cases

### Test files

tests/test_auth.py:
- Dev login with valid role returns JWT
- Dev login with invalid role returns 422
- GET /users/me with valid token returns user profile
- GET /users/me without token returns 401

tests/test_cases.py:
- Create case returns 201 with display_id
- Create case without tpa_id returns 422
- List cases returns only user's TPA cases (scoping test)
- List cases with status filter works
- Get case detail returns full payload with documents and timeline
- Update draft case works
- Update non-draft case returns 409
- Submit draft transitions to created status

tests/test_documents.py:
- Get upload URL returns presigned URL
- Get upload URL for non-existent case returns 404
- Delete document soft-deletes

tests/test_assignments.py:
- Assign investigator creates assignment record
- Accept assignment transitions to under_investigation
- Accept by wrong investigator returns 403
- Reject triggers re-routing
- Put on hold pauses TAT
- Resume restarts TAT

tests/test_investigation.py:
- Request documents creates record with upload token
- Log follow-up creates case note
- Upload findings transitions to pending_orbit_report

tests/test_decisions.py:
- Final decision approved closes case
- Final decision repudiated closes case
- Decision on wrong status returns 409
- Decision creates feedback record

tests/test_dashboard.py:
- KPIs returns correct counts from seed data
- TAT watchlist sorted by urgency
- Investigator workload returns all investigators
- Excel export returns xlsx content type

tests/test_admin.py:
- List users (admin) returns all users
- List users (non-admin) returns 403
- Create user works
- Deactivate user soft-deletes

tests/test_external.py:
- Valid upload token returns case display ID
- Expired token returns 401
- Upload with valid token returns presigned URLs

Aim for every endpoint having at least: happy path, auth check,
and one business rule validation test.
```
