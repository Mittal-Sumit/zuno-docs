# Autonomous Sprint — Feature-Level Task List

Work through each task in order. For each task:
1. Read the referenced spec files for full context
2. Implement the code
3. Verify: backend starts without import errors, frontend builds without errors
4. Git commit with the EXACT commit message given (includes WBS workstream tag)
5. Mark the task [DONE] and move to the next immediately

Rules:
- Do NOT stop to ask questions. Use reasonable assumptions.
- Do NOT skip tasks. Complete them in order.
- Each git commit must contain ONLY that task's changes.
- JavaScript for frontend (.jsx, .js) — NOT TypeScript. No .tsx or .ts files.
- Python 3.12 for backend. Pydantic v2. SQLAlchemy 2.0 async.
- All API responses: { "data": ..., "meta": { "request_id": "uuid", "timestamp": "ISO-8601" } }
- Primary color: teal (#0D9488). Indian number formatting (₹1,86,400).
- All IDs: UUID v4. Display IDs: PA-YYYY-NNNNN.

---

## BACKEND TASKS

### Task 1: Project skeleton + health check
- **Status:** [ ]
- **Read:** .kiro/steering/coding-standards.md
- **Create:**
  - backend/app/__init__.py
  - backend/app/main.py — FastAPI app, CORS, JSON logging middleware
  - backend/app/config.py — settings from env vars (DATABASE_URL, AWS_REGION, S3_BUCKET, etc.)
  - backend/app/db/__init__.py
  - backend/app/db/session.py — async SQLAlchemy engine + session factory for PostgreSQL
  - backend/requirements.txt — fastapi, uvicorn, sqlalchemy[asyncio], asyncpg, pydantic, pydantic-settings, boto3, python-jose, httpx, openpyxl, PyJWT
  - backend/Dockerfile — Python 3.12 slim, uvicorn
  - backend/app/routers/__init__.py
  - backend/app/routers/health.py — GET /api/v1/health
- **Commit:** `feat(W2): add FastAPI project skeleton with health check endpoint`

### Task 2: Database ORM models
- **Status:** [ ]
- **Read:** schemas/database.sql
- **Create:**
  - backend/app/models/__init__.py
  - backend/app/models/base.py — declarative base, common mixins (TimestampMixin)
  - backend/app/models/user.py — User, TPA, UserTpaAssignment, UserClaimTypeSpecialisation
  - backend/app/models/case.py — Case, Document, CaseNote, DocumentRequest
  - backend/app/models/assignment.py — Assignment
  - backend/app/models/decision.py — Decision, OrbitReport, Feedback
  - backend/app/models/pipeline.py — PipelineResult
  - backend/app/models/notification.py — Notification
  - backend/app/models/audit.py — AuditEvent
- Match every column, type, constraint, index from database.sql exactly.
- **Commit:** `feat(W2): add SQLAlchemy ORM models matching database schema`

### Task 3: Alembic migrations setup
- **Status:** [ ]
- **Create:**
  - backend/alembic.ini
  - backend/alembic/env.py — async support with asyncpg
  - backend/alembic/script.py.mako
  - backend/alembic/versions/ — initial migration creating all tables
- **Commit:** `feat(W2): add Alembic migration setup with initial schema`

### Task 4: Pydantic schemas — common + auth
- **Status:** [ ]
- **Create:**
  - backend/app/schemas/__init__.py
  - backend/app/schemas/common.py — Envelope, PaginatedResponse, ErrorResponse
  - backend/app/schemas/auth.py — DevLoginRequest, UserProfile, TokenResponse
- **Commit:** `feat(W3): add common and auth Pydantic schemas`

### Task 5: Dev authentication endpoint
- **Status:** [ ]
- **Read:** specs/auth.md
- **Create:**
  - backend/app/auth/__init__.py
  - backend/app/auth/dev_auth.py — issue JWT with selected role (dev mode only)
  - backend/app/auth/dependencies.py — get_current_user FastAPI dependency
  - backend/app/auth/rbac.py — require_role() dependency
  - backend/app/routers/auth.py — POST /api/v1/auth/dev-login, GET /api/v1/users/me
- Register auth router in main.py
- **Commit:** `feat(W3): add dev authentication with JWT and role-based access`

### Task 6: TPA endpoints
- **Status:** [ ]
- **Read:** specs/case-api.md (TPA section)
- **Create:**
  - backend/app/schemas/tpa.py
  - backend/app/services/__init__.py
  - backend/app/services/tpa_service.py
  - backend/app/routers/tpas.py — GET /api/v1/tpas, POST, PATCH
- Register in main.py
- **Commit:** `feat(W4): add TPA list and management endpoints`

### Task 7: Case creation
- **Status:** [ ]
- **Read:** specs/case-api.md (POST /cases), specs/intake.md
- **Create:**
  - backend/app/schemas/case.py — CaseCreate, CaseSummary, CaseDetail
  - backend/app/services/case_service.py — create_case() with display_id generation (PA-YYYY-NNNNN)
  - backend/app/routers/cases.py — POST /api/v1/cases
- Register in main.py
- **Commit:** `feat(W4): add case creation endpoint with display ID generation`

### Task 8: Case listing with filters
- **Status:** [ ]
- **Read:** specs/case-api.md (GET /cases)
- **Update:** backend/app/services/case_service.py, backend/app/routers/cases.py
- Add: list_cases() with TPA scoping, status/claim_type/over_tat filters, cursor pagination, sorting
- **Commit:** `feat(W4): add case listing with filters, pagination, and TPA scoping`

### Task 9: Case detail (workbench payload)
- **Status:** [ ]
- **Read:** specs/case-api.md (GET /cases/{id})
- **Update:** backend/app/services/case_service.py, backend/app/routers/cases.py
- Add: get_case_detail() with eager-loaded documents, timeline, assignment, notes, flags, orbit report
- **Commit:** `feat(W4): add case detail endpoint with full workbench payload`

### Task 10: Case update + submit
- **Status:** [ ]
- **Read:** specs/case-api.md (PATCH, submit)
- **Update:** backend/app/routers/cases.py, backend/app/services/case_service.py
- Add: PATCH /api/v1/cases/{id} (draft only), POST /api/v1/cases/{id}/submit
- Mark field origin as "human" on manual edit
- **Commit:** `feat(W4): add case update and submit endpoints`

### Task 11: Case search
- **Status:** [ ]
- **Read:** specs/case-api.md (search)
- **Update:** backend/app/routers/cases.py
- Add: GET /api/v1/cases/search?q= — for now, search Aurora with ILIKE on display_id, claimant_name, policy_number (OpenSearch comes later)
- **Commit:** `feat(W4): add case search endpoint`

### Task 12: Document upload and download URLs
- **Status:** [ ]
- **Read:** specs/case-api.md (Documents section)
- **Create:**
  - backend/app/schemas/document.py
  - backend/app/services/document_service.py — presigned URL generation (mock for local dev)
  - backend/app/routers/documents.py — POST upload-url, GET download-url, DELETE
- Register in main.py
- **Commit:** `feat(W5): add document upload URL, download URL, and delete endpoints`

### Task 13: Submit for fraud scoring (mock)
- **Status:** [ ]
- **Read:** specs/case-api.md (submit-for-scoring)
- **Update:** backend/app/routers/cases.py
- Add: POST /api/v1/cases/{id}/submit-for-scoring
- Mock: immediately add sample fraud flags to case, transition status → scored
- Sample flags: overlapping_billing (high), early_claim (medium)
- **Commit:** `feat(W6): add submit for fraud scoring with mock fraud flags`

### Task 14: Investigation decision
- **Status:** [ ]
- **Read:** specs/case-api.md (investigation-decision)
- **Update:** backend/app/routers/cases.py
- Add: POST /api/v1/cases/{id}/investigation-decision
- If investigate: status → pending_assignment. If skip: status → pending_decision.
- **Commit:** `feat(W6): add investigation decision endpoint`

### Task 15: Investigator assignment + auto-routing
- **Status:** [ ]
- **Read:** specs/routing.md, specs/case-api.md (assignment section)
- **Create:**
  - backend/app/schemas/assignment.py
  - backend/app/services/assignment_service.py — auto-route (pick lowest caseload available investigator)
  - backend/app/routers/assignments.py — POST assign, POST accept, POST reject
- Register in main.py
- **Commit:** `feat(W6): add investigator assignment with auto-routing algorithm`

### Task 16: Assignment actions (hold, resume, reassign)
- **Status:** [ ]
- **Read:** specs/case-api.md, specs/case-lifecycle.md
- **Update:** backend/app/routers/assignments.py
- Add: POST hold (pauses TAT), POST resume (resumes TAT), POST reassign
- **Commit:** `feat(W6): add hold, resume, and reassign case endpoints`

### Task 17: Request documents from claimant/hospital
- **Status:** [ ]
- **Read:** specs/investigator-workbench.md, specs/case-api.md
- **Create:**
  - backend/app/schemas/investigation.py
  - backend/app/services/investigation_service.py
  - backend/app/routers/investigation.py — POST request-documents, GET document-requests
- Generate upload token (JWT, 24hr expiry) for external upload link
- Register in main.py
- **Commit:** `feat(W6): add document request endpoint with upload token generation`

### Task 18: Follow-up logging
- **Status:** [ ]
- **Read:** specs/investigator-workbench.md
- **Update:** backend/app/routers/investigation.py
- Add: POST /api/v1/cases/{id}/follow-ups (phone_call or hospital_visit)
- Creates case_note record + audit event
- **Commit:** `feat(W6): add follow-up logging endpoint for phone calls and visits`

### Task 19: Upload investigation findings
- **Status:** [ ]
- **Read:** specs/investigator-workbench.md
- **Update:** backend/app/routers/investigation.py
- Add: POST /api/v1/cases/{id}/upload-findings
- Status → pending_orbit_report. Mock: auto-create orbit report after save.
- **Commit:** `feat(W6): add investigation findings upload with mock orbit report`

### Task 20: Pipeline write-back endpoint
- **Status:** [ ]
- **Read:** specs/pipeline-contract.md
- **Create:**
  - backend/app/routers/pipeline.py — POST /api/v1/cases/{id}/pipeline-results
- Auth: service token or any authenticated user in dev
- Store versioned results, idempotent on (pipeline_run_id, stage, version)
- Update case status based on stage
- Never overwrite fields with origin "human"
- Register in main.py
- **Commit:** `feat(W7): add pipeline results write-back endpoint`

### Task 21: Final decision (approve/repudiate)
- **Status:** [ ]
- **Read:** specs/decision-closure.md
- **Create:**
  - backend/app/schemas/decision.py
  - backend/app/services/decision_service.py
- **Update:** backend/app/routers/cases.py
- Add: POST /api/v1/cases/{id}/final-decision
- Stop TAT, create decision + feedback records, transition to closed_approved/closed_repudiated
- **Commit:** `feat(W6): add final decision endpoint with TAT stop and feedback loop`

### Task 22: Notification endpoints
- **Status:** [ ]
- **Read:** specs/notifications.md
- **Create/Update:**
  - backend/app/schemas/notification.py
  - backend/app/routers/notifications.py — GET list, POST mark read, POST mark all read
- Register in main.py
- **Commit:** `feat(W8): add notification list, mark read, and mark all read endpoints`

### Task 23: Dashboard endpoints
- **Status:** [ ]
- **Read:** specs/dashboard.md
- **Create:**
  - backend/app/schemas/dashboard.py
  - backend/app/services/dashboard_service.py
  - backend/app/routers/dashboard.py — GET kpis, GET tat-watchlist, GET investigator-workload, GET export
- KPIs computed from actual DB data
- Export returns Excel using openpyxl
- Register in main.py
- **Commit:** `feat(W9): add dashboard KPI, TAT watchlist, workload, and export endpoints`

### Task 24: User admin endpoints
- **Status:** [ ]
- **Read:** specs/case-api.md (Users section)
- **Create:**
  - backend/app/routers/users.py — GET list, GET by id, POST create, PATCH update, DELETE deactivate
- All admin-only (except GET /users/me which is in auth router)
- Register in main.py
- **Commit:** `feat(W10): add user management admin endpoints`

### Task 25: External upload endpoints
- **Status:** [ ]
- **Read:** specs/external-upload.md
- **Create:**
  - backend/app/services/external_upload_service.py
  - backend/app/routers/external.py — GET validate token, POST get upload URLs
- No auth required — token in URL is the credential
- Register in main.py
- **Commit:** `feat(W11): add external document upload token validation and upload endpoints`

### Task 26: Docker Compose for local dev
- **Status:** [ ]
- **Create:**
  - docker-compose.yml — PostgreSQL 15 (port 5432) + backend (port 8000, auto-reload)
  - backend/.env.example — sample env vars
- **Commit:** `feat(W2): add Docker Compose for local development`

### Task 27: Seed data — base (TPAs, users)
- **Status:** [ ]
- **Create:** backend/app/db/seed.py
- **Seed:**
  - 3 TPAs: Paramount (PARA), Medi Assist (MEDI), Health India (HLTH)
  - 6 users: Meena Sharma (tpa_user, Paramount), Rajiv Kulkarni (investigator, Mumbai), Priya Desai (claims_user), Admin User (admin), Anita Verma (investigator, Chennai), Suresh Kumar (investigator, Delhi)
- Make idempotent (check before insert)
- Run with: python -m app.db.seed
- **Commit:** `feat(W2): add base seed data with TPAs and users`

### Task 28: Seed data — comprehensive (cases, documents, everything)
- **Status:** [ ]
- **Update:** backend/app/db/seed.py
- **Add:**
  - 15 cases across all statuses with realistic Indian names, hospitals, policy numbers, amounts
  - 3-5 documents per case
  - Audit events matching each case's status history
  - Assignments for investigation cases
  - Case notes (phone calls, hospital visits)
  - Document requests (pending and received)
  - Decisions for closed cases
  - 15 notifications (mix of read/unread for Meena and Rajiv)
  - 1 mock orbit report
  - Feedback records for closed cases
- **Commit:** `feat(W2): add comprehensive seed data for all features`

---

## FRONTEND TASKS

### Task 29: Frontend scaffold
- **Status:** [ ]
- **Create:**
  - frontend/package.json — react, react-dom, react-router-dom, @tanstack/react-query, zustand, axios, prop-types, lucide-react
  - frontend/vite.config.js
  - frontend/tailwind.config.js
  - frontend/postcss.config.js
  - frontend/index.html
  - frontend/src/main.jsx — entry point with QueryClientProvider
  - frontend/src/App.jsx — router setup
  - frontend/src/api/client.js — axios instance, baseURL from VITE_API_URL (default http://localhost:8000/api/v1), attaches Bearer token from localStorage
- All files are .jsx or .js — NO TypeScript
- **Commit:** `feat(W2): add React frontend scaffold with Vite and Tailwind`

### Task 30: Auth context + protected routes
- **Status:** [ ]
- **Create:**
  - frontend/src/auth/AuthContext.jsx — React context: user, token, isAuthenticated, login(), logout()
  - frontend/src/auth/ProtectedRoute.jsx — redirects to /login if not authenticated
- Store token + user in localStorage on login, clear on logout
- **Commit:** `feat(W3): add auth context and protected route wrapper`

### Task 31: Login page
- **Status:** [ ]
- **Read:** specs/auth.md
- **Mockup:** docs/mockups/login.png — match this design exactly
- **Create:** frontend/src/pages/LoginPage.jsx
- **Layout:** Split screen — left teal panel (branding, 5 steps), right panel (sign-in form)
- Form: email input, password input, role selector chips (TPA User, Investigator, Claims & Investigations, System Administrator, Management), "Sign in" button, "Continue with SSO" button (placeholder)
- On submit: POST /auth/dev-login → store JWT → redirect to /cases
- **Commit:** `feat(W3): add login page with role selection and dev authentication`

### Task 32: App shell (sidebar + topbar)
- **Status:** [ ]
- **Mockup:** docs/mockups/upload-claim.png — use the sidebar and topbar layout from this screen
- **Create:**
  - frontend/src/components/AppShell.jsx — sidebar + topbar + content area
  - frontend/src/components/Sidebar.jsx — logo, role badge, nav links, user info at bottom
  - frontend/src/components/Topbar.jsx — search input, notification bell placeholder, user avatar
- Sidebar: dark charcoal (#1E293B), active nav teal, role-specific nav items
- Role-based nav: Admin section only for admin role
- **Commit:** `feat(W3): add app shell with sidebar navigation and topbar`

### Task 33: Upload claim — claim details (step 1)
- **Status:** [ ]
- **Read:** specs/intake.md
- **Mockup:** docs/mockups/upload-claim.png — match this design exactly
- **Create:**
  - frontend/src/pages/UploadClaim.jsx — 3-step wizard container
  - frontend/src/components/ClaimDetailsForm.jsx — step 1 form
  - frontend/src/hooks/useCases.js — useCreateCase(), useUpdateCase()
- Stepper: 1. Claim details → 2. Document set → 3. Review & submit
- Form fields: Policy no., TPA claim ref., Claim type dropdown, Claimant name, Hospital dropdown, Claimed amount (₹ formatted)
- "Save draft" + "Next" buttons
- On save draft: POST /cases with status draft
- **Commit:** `feat(W4): add upload claim page with claim details form (step 1)`

### Task 34: Upload claim — document set (step 2)
- **Status:** [ ]
- **Read:** specs/intake.md
- **Create:**
  - frontend/src/components/DocumentUpload.jsx — drag & drop + file list with progress
  - frontend/src/hooks/useDocuments.js — useUploadDocument()
- Drag & drop zone with dashed border
- File list: filename, type dropdown (Claim form, KYC, Lab reports, Hospital details, Discharge summary, Other), upload status bar (green=done, teal=progress, red=error)
- Upload via presigned URL with XMLHttpRequest for progress tracking
- **Commit:** `feat(W5): add document upload with drag-and-drop and progress tracking (step 2)`

### Task 35: Upload claim — review & submit (step 3) + sidebar
- **Status:** [ ]
- **Create:**
  - frontend/src/components/ReviewSubmit.jsx — summary of claim + documents
  - frontend/src/components/MySubmissions.jsx — recent cases sidebar
  - frontend/src/components/WhatHappensNext.jsx — info card
- Review: read-only summary of filled details + uploaded documents
- "Submit claim" button → POST /cases/{id}/submit
- Right sidebar: "What happens next" (3 steps) + "My submissions" (GET /cases?created_by=me&limit=5)
- Submission status badges: Draft=gray, Under investigation=orange, Approved=green, Repudiated=red
- **Commit:** `feat(W4): add review and submit step with my submissions sidebar (step 3)`

### Task 36: Case queue page
- **Status:** [ ]
- **Read:** specs/dashboard.md (Backlog section)
- **Mockup:** docs/mockups/case-queue.png — match this design if available, otherwise follow the spec
- **Create:**
  - frontend/src/pages/CaseQueue.jsx
  - frontend/src/hooks/useCaseList.js
  - frontend/src/components/CasePreviewSidebar.jsx
  - frontend/src/components/StatusBadge.jsx
  - frontend/src/components/TatClock.jsx
- Filter tabs: All | Pending | In Progress | On Hold | Over TAT | Closed (with count badges)
- Table: Case ID + claimant, Claim type, Waiting on badge, Clock, Status badge
- Click row → preview sidebar (case summary + TAT + "Open this case" button)
- Cursor pagination ("Load more")
- Color-coded TAT: green > 50%, orange < 50%, red < 20%, overdue = red badge
- Set as default route after login
- **Commit:** `feat(W4): add case queue page with filter tabs and preview sidebar`

### Task 37: Case detail — header + info
- **Status:** [ ]
- **Read:** specs/case-api.md (GET /cases/{id})
- **Mockup:** docs/mockups/case-detail.png — match this design if available, otherwise follow the spec
- **Create:**
  - frontend/src/pages/CaseDetail.jsx — two-column layout
  - frontend/src/hooks/useCaseDetail.js
- Header: display ID, status badge, claim type, TAT clock, claimant, hospital, TPA, amount
- Left column placeholder for timeline + documents
- Right column placeholder for actions + flags
- Route: /cases/:caseId
- **Commit:** `feat(W4): add case detail page with header and case information`

### Task 38: Case detail — timeline
- **Status:** [ ]
- **Create:** frontend/src/components/Timeline.jsx
- Vertical timeline with teal connecting line
- Each event: icon (from lucide-react) + title + actor name + timestamp + details
- Event type → icon mapping (case_created, pipeline_completed, assigned, accepted, etc.)
- Render inside CaseDetail left column
- **Commit:** `feat(W4): add case timeline component with event icons`

### Task 39: Case detail — documents list
- **Status:** [ ]
- **Create:** frontend/src/components/DocumentList.jsx
- Documents grouped by source (TPA upload, Investigator, External)
- Each: filename, type badge, file size, "View" button (opens presigned URL)
- "Upload document" button (if status allows)
- Render inside CaseDetail left column
- **Commit:** `feat(W5): add document list component with grouped view and download`

### Task 40: Case detail — action buttons
- **Status:** [ ]
- **Read:** specs/case-lifecycle.md
- **Create:**
  - frontend/src/components/CaseActions.jsx
  - frontend/src/hooks/useCaseActions.js
- Shows different buttons based on case status and user role:
  - pending_review/scored → "Submit for scoring"
  - scored → "Send for investigation" / "Process normally"
  - assigned (investigator) → "Accept" / "Reject"
  - under_investigation → "Request docs" / "Log follow-up" / "Upload findings" / "Put on hold"
  - on_hold (claims_user) → "Resume"
  - pending_decision → "Review & decide"
  - closed → show decision card
- Each button calls the respective API, then refetches case
- Render inside CaseDetail right column
- **Commit:** `feat(W4): add context-aware case action buttons`

### Task 41: Case detail — fraud flags + assignment + orbit cards
- **Status:** [ ]
- **Create:**
  - frontend/src/components/FraudFlagsCard.jsx — severity badges + signal text
  - frontend/src/components/AssignmentCard.jsx — investigator name, status, timestamp
  - frontend/src/components/OrbitReportCard.jsx — colour code, summary, documents analysed
- Render inside CaseDetail right column (conditionally based on data)
- **Commit:** `feat(W6): add fraud flags, assignment, and orbit report cards`

### Task 42: Find case / search page
- **Status:** [ ]
- **Read:** specs/case-api.md (search)
- **Create:**
  - frontend/src/pages/FindCase.jsx
  - frontend/src/hooks/useSearch.js
- Large search input with 500ms debounce
- Results table (same columns as case queue)
- Click → navigate to /cases/{id}
- Empty + no results states
- Add to router and sidebar nav
- **Commit:** `feat(W4): add find case search page with debounced input`

### Task 43: Investigator workbench — document review
- **Status:** [ ]
- **Read:** specs/investigator-workbench.md
- **Mockup:** docs/mockups/investigator-workbench.png — match this design if available, otherwise follow the spec
- **Create:**
  - frontend/src/pages/InvestigatorWorkbench.jsx
- Document list cards with type badge + source + "Open" button
- "Why this case came to you" card showing fraud flags
- TAT clock sidebar
- "Do you need more documents?" actions
- Render within CaseDetail when user is assigned investigator
- **Commit:** `feat(W6): add investigator workbench with document review`

### Task 44: Investigator workbench — request documents modal
- **Status:** [ ]
- **Create:**
  - frontend/src/components/RequestDocumentsModal.jsx
- Modal: recipient checkboxes (Claimant/Hospital), channel checkboxes (SMS/Email), contact input, documents needed textarea
- "Send request" → POST /cases/{id}/request-documents
- Pending requests section below modal showing status (Waiting/Received)
- **Commit:** `feat(W6): add document request modal with recipient and channel selection`

### Task 45: Investigator workbench — log follow-up + upload findings
- **Status:** [ ]
- **Create:**
  - frontend/src/components/LogFollowUpForm.jsx — radio (phone/visit) + textarea + save
  - frontend/src/components/UploadFindingsModal.jsx — summary textarea + file upload + submit
- Follow-up: POST /cases/{id}/follow-ups
- Findings: POST /cases/{id}/upload-findings → toast "Orbit report will be generated"
- **Commit:** `feat(W6): add follow-up logging and findings upload components`

### Task 46: Fraud review page
- **Status:** [ ]
- **Read:** specs/decision-closure.md
- **Mockup:** docs/mockups/fraud-review.png — match this design if available, otherwise follow the spec
- **Create:** frontend/src/pages/FraudReview.jsx
- Route: /cases/:caseId/review
- Two columns: fraud flags (left, with "Fraud model" badge) + orbit report (right, with "Orbit" badge)
- Escalated variant: "No report" badge + explanation
- "Continue to decision" button
- **Commit:** `feat(W6): add fraud score and orbit report review page`

### Task 47: Final decision page
- **Status:** [ ]
- **Read:** specs/decision-closure.md
- **Mockup:** docs/mockups/final-decision.png — match this design if available, otherwise follow the spec
- **Create:** frontend/src/pages/FinalDecision.jsx
- Route: /cases/:caseId/decide
- "Is the claim genuine?" header
- Two radio cards: "Yes, approve" (green border) / "No, repudiate" (red border)
- Reason textarea (required)
- "What we hold" sidebar checklist
- "Send decision" → POST /cases/{id}/final-decision
- **Commit:** `feat(W6): add final decision page with approve and repudiate options`

### Task 48: Outcome recorded page
- **Status:** [ ]
- **Create:** frontend/src/pages/OutcomeRecorded.jsx
- Route: /cases/:caseId/outcome
- "Outcome recorded" with green checkmark
- "What we did" sidebar summary
- "Open case queue" + "See overview" buttons
- Navigate here after successful decision
- **Commit:** `feat(W6): add outcome recorded confirmation page`

### Task 49: Dashboard page
- **Status:** [ ]
- **Read:** specs/dashboard.md
- **Mockup:** docs/mockups/dashboard.png — match this design if available, otherwise follow the spec
- **Create:**
  - frontend/src/pages/Dashboard.jsx
  - frontend/src/hooks/useDashboard.js
  - frontend/src/components/KpiTile.jsx
- Date range selector: Today | 7d | 30d | 90d (default 30d)
- 4 KPI tiles: Claims received, Clocks at risk, Sent for investigation, Cases waiting
- TAT Watchlist table (65% width) sorted by urgency
- Investigator Workload sidebar (35%) with horizontal bars colored by capacity
- Add to router and sidebar nav
- **Commit:** `feat(W9): add dashboard with KPI tiles, TAT watchlist, and workload chart`

### Task 50: Notification bell dropdown
- **Status:** [ ]
- **Read:** specs/notifications.md
- **Create:**
  - frontend/src/components/NotificationBell.jsx
  - frontend/src/hooks/useNotifications.js
- **Update:** frontend/src/components/Topbar.jsx — replace placeholder with bell
- Bell icon with red unread count badge
- Click → dropdown: 5 recent notifications, "Mark all read", "View all" link
- Unread: bold, white bg. Read: gray bg.
- Click notification → mark read + go to case
- **Commit:** `feat(W8): add notification bell dropdown with unread count`

### Task 51: Notifications full page
- **Status:** [ ]
- **Create:** frontend/src/pages/Notifications.jsx
- Route: /notifications
- Filter: All | Unread tabs
- Notification cards: event icon, title, message, case link, timestamp
- "Mark as read" per notification + "Mark all as read" at top
- Pagination
- Add to router
- **Commit:** `feat(W8): add notifications page with filters and mark-read actions`

### Task 52: Admin — user management page
- **Status:** [ ]
- **Read:** specs/case-api.md (Users section)
- **Create:**
  - frontend/src/pages/AdminUsers.jsx
  - frontend/src/components/UserFormModal.jsx
- Table: Name, Email, Role badge, TPAs, Status, Actions
- "Add user" modal: name, email, AD OID, role dropdown, TPA multi-select, investigator extras (max caseload, location)
- Edit + Deactivate actions
- Admin-only route guard
- **Commit:** `feat(W10): add user management admin page`

### Task 53: Admin — TPA management page
- **Status:** [ ]
- **Create:**
  - frontend/src/pages/AdminTPAs.jsx
  - frontend/src/components/TpaFormModal.jsx
- Table: Name, Code, Status, Actions
- "Add TPA" modal: name, code
- Admin sidebar section with sub-links: Users, TPAs
- **Commit:** `feat(W10): add TPA management admin page`

### Task 54: External upload page
- **Status:** [ ]
- **Read:** specs/external-upload.md
- **Mockup:** docs/mockups/external-upload.png — match this design if available, otherwise follow the spec
- **Create:** frontend/src/pages/ExternalUpload.jsx
- Route: /upload/:token — NOT protected, does NOT use AppShell
- Minimal layout: centered, max-width 600px, Zuno logo only
- On mount: GET /external/upload/{token} → valid: show form, invalid: "Link expired"
- Form: "Who is sending?" radio, file inputs (2 + "Add another"), "Send documents" button
- Mobile-first, large buttons
- **Commit:** `feat(W11): add external document upload page for claimants and hospitals`

---

## TEST TASKS

### Task 55: Backend test infrastructure
- **Status:** [ ]
- **Create:**
  - backend/tests/__init__.py
  - backend/tests/conftest.py — async test client, test DB (SQLite for speed), auth helpers, user fixtures per role
- **Commit:** `test(W2): add backend test infrastructure with fixtures`

### Task 56: Backend — auth tests
- **Status:** [ ]
- **Create:** backend/tests/test_auth.py
- Tests: dev login, /users/me, unauthorized access, invalid role
- **Commit:** `test(W3): add authentication endpoint tests`

### Task 57: Backend — case tests
- **Status:** [ ]
- **Create:** backend/tests/test_cases.py
- Tests: create case, list with filters, detail, update draft, submit, TPA scoping, search
- **Commit:** `test(W4): add case CRUD endpoint tests`

### Task 58: Backend — assignment tests
- **Status:** [ ]
- **Create:** backend/tests/test_assignments.py
- Tests: assign, accept, reject (wrong user = 403), hold (pauses TAT), resume, reassign
- **Commit:** `test(W6): add assignment and routing endpoint tests`

### Task 59: Backend — investigation tests
- **Status:** [ ]
- **Create:** backend/tests/test_investigation.py
- Tests: request documents, follow-ups, upload findings, scoring, investigation decision
- **Commit:** `test(W6): add investigation workflow endpoint tests`

### Task 60: Backend — decision + dashboard tests
- **Status:** [ ]
- **Create:**
  - backend/tests/test_decisions.py — approve, repudiate, wrong status = 409, feedback record
  - backend/tests/test_dashboard.py — KPIs, watchlist, workload, export
- **Commit:** `test(W6): add decision and dashboard endpoint tests`

### Task 61: Backend — admin + external tests
- **Status:** [ ]
- **Create:**
  - backend/tests/test_admin.py — user CRUD (admin only = 403 for others)
  - backend/tests/test_external.py — valid token, expired token, upload
- **Commit:** `test(W10): add admin and external upload endpoint tests`

### Task 62: Frontend test infrastructure
- **Status:** [ ]
- **Install:** vitest, @testing-library/react, @testing-library/jest-dom, @testing-library/user-event, msw
- **Create:**
  - frontend/src/test/setup.js
  - frontend/src/test/msw/handlers.js — mock all API endpoints with sample data
  - frontend/src/test/msw/server.js
- **Update:** frontend/vite.config.js — add test config
- **Commit:** `test(W2): add frontend test infrastructure with MSW mock handlers`

### Task 63: Frontend — page tests
- **Status:** [ ]
- **Create:**
  - frontend/src/pages/__tests__/LoginPage.test.jsx
  - frontend/src/pages/__tests__/CaseQueue.test.jsx
  - frontend/src/pages/__tests__/CaseDetail.test.jsx
  - frontend/src/pages/__tests__/UploadClaim.test.jsx
  - frontend/src/pages/__tests__/Dashboard.test.jsx
- Each: renders with mock data, user interactions, loading/error states
- **Commit:** `test(W4): add frontend component tests for main pages`

---

## DOCS TASKS

### Task 64: Postman collection
- **Status:** [ ]
- **Read:** schemas/openapi.yaml
- **Create:** docs/postman-collection.json
- All endpoints grouped: Auth, Cases, Documents, Assignment, Investigation, Decisions, Dashboard, Users, TPAs, External, Notifications
- Collection variables: base_url, token, case_id
- Login test script saves token. Case creation saves case_id.
- Sample request bodies using seed data
- **Commit:** `docs(W2): add Postman collection for all API endpoints`
