# Sprint 1 Kiro Prompts — Login + Upload Claim

## What to attach with each prompt

| Prompt | Attach these files | Attach images |
|---|---|---|
| Prompt 1 (Backend) | specs/case-api.md, specs/auth.md, specs/intake.md, schemas/database.sql, schemas/openapi.yaml | None |
| Prompt 2 (Login page) | specs/auth.md | Login mockup screenshot |
| Prompt 3 (Upload Claim page) | specs/intake.md, specs/case-api.md | Upload Claim mockup screenshot |
| Prompt 4 (Postman) | schemas/openapi.yaml | None |

Kiro auto-reads .kiro/ files — don't attach those manually.

---

## Prompt 1: Backend APIs + Sample Data

**Attach:** specs/case-api.md, specs/auth.md, specs/intake.md, schemas/database.sql, schemas/openapi.yaml

```
I need you to build the FastAPI backend for a claims investigation platform. 
Read all the attached spec files for full context.

### Project setup

Create the backend in a `backend/` folder with this structure:
backend/
├── app/
│   ├── main.py              # FastAPI app with CORS, JSON logging
│   ├── config.py             # Settings from env vars (DATABASE_URL, etc.)
│   ├── db/
│   │   ├── session.py        # Async SQLAlchemy engine + session
│   │   └── seed.py           # Sample data seeder (run with: python -m app.db.seed)
│   ├── models/               # SQLAlchemy ORM models
│   │   ├── base.py
│   │   ├── user.py           # users, tpas, user_tpa_assignments
│   │   └── case.py           # cases, documents, notifications, audit_events
│   ├── schemas/              # Pydantic request/response models
│   │   ├── common.py         # Envelope, PaginatedResponse
│   │   ├── auth.py           # LoginRequest, UserProfile
│   │   ├── case.py           # CaseCreate, CaseSummary, CaseDetail
│   │   ├── document.py       # UploadUrlRequest, UploadUrlResponse
│   │   └── tpa.py            # TPA schema
│   ├── routers/
│   │   ├── auth.py           # POST /auth/dev-login, GET /users/me
│   │   ├── cases.py          # POST /cases, GET /cases, GET /cases/{id}, PATCH /cases/{id}
│   │   ├── documents.py      # POST /cases/{id}/documents/upload-url
│   │   ├── tpas.py           # GET /tpas
│   │   └── notifications.py  # GET /notifications (just count for bell badge)
│   ├── services/
│   │   ├── case_service.py   # Case CRUD + display_id generation
│   │   └── document_service.py  # Presigned URL generation (mock S3 for local dev)
│   └── auth/
│       ├── dependencies.py   # get_current_user dependency (reads JWT or dev token)
│       └── dev_auth.py       # Dev-mode: issue a JWT with selected role, skip Azure AD
├── requirements.txt
├── Dockerfile
└── docker-compose.yml        # PostgreSQL 15 + app

### Endpoints to implement (only what these two pages need)

1. **POST /api/v1/auth/dev-login** — Dev-mode login (not for production)
   - Request: { "email": "string", "role": "tpa_user|investigator|claims_user|admin" }
   - Response: { "access_token": "jwt_string", "user": { id, email, display_name, role, tpa_name } }
   - Creates a JWT with the user's info. No Azure AD needed for dev.

2. **GET /api/v1/users/me** — Current user profile
   - Auth: Bearer token
   - Response: { data: { id, email, display_name, role, tpa: { id, name }, permissions: [...] } }

3. **GET /api/v1/tpas** — List TPAs
   - Auth: Any authenticated user
   - Response: { data: [ { id, name, code } ] }

4. **POST /api/v1/cases** — Create a case (draft)
   - Auth: Claims User / TPA User
   - Request: { tpa_id, policy_number, tpa_claim_reference, claim_type, claimant_name, hospital_name, claimed_amount, status: "draft" }
   - Response: 201 with the created case including generated display_id (format: PA-YYYY-NNNNN)
   - Business rules from specs/case-api.md

5. **PATCH /api/v1/cases/{case_id}** — Update draft case
   - Auth: Owner only
   - Allowed only when status = "draft" or "created"

6. **POST /api/v1/cases/{case_id}/submit** — Submit the draft
   - Transitions status from "draft" → "created" → triggers pipeline (mocked)
   - Returns the updated case

7. **POST /api/v1/cases/{case_id}/documents/upload-url** — Get presigned URL
   - Request: { filename, content_type, document_type }
   - Response: { upload_url, document_id, expires_in_seconds }
   - For local dev: return a mock URL pointing to localhost

8. **GET /api/v1/cases** — List my submissions
   - Query params: created_by=me, limit, status
   - Response: paginated list of CaseSummary

9. **GET /api/v1/notifications** — Notification count
   - Query: is_read=false, count_only=true
   - Response: { data: [], meta: { total_count: 3 } }

### Sample data seeder (app/db/seed.py)

Create a seed script that populates the database with:

**TPAs (3):**
- Paramount TPA (code: PARA)
- Medi Assist (code: MEDI)  
- Health India (code: HLTH)

**Users (4):**
- Meena Sharma (meena@zuno.com, role: tpa_user, TPA: Paramount)
- Rajiv Kulkarni (rajiv@zuno.com, role: investigator)
- Priya Desai (priya@zuno.com, role: claims_user)
- Admin User (admin@zuno.com, role: admin)

**Cases (4, all by Meena):**
- PA-2026-11820: Rajesh Iyer, KIMS Hyderabad, ₹1,86,400, Reimbursement, status: draft
- PA-2026-11801: Sunita Reddy, Apollo Chennai, ₹3,42,000, Cashless, status: under_investigation
- PA-2026-11790: Amit Patel, Fortis Mumbai, ₹95,000, Reimbursement, status: closed_approved
- PA-2026-11744: Deepa Nair, Manipal Bangalore, ₹2,10,000, Cashless, status: closed_repudiated

**Hospitals reference list (5):**
- KIMS, Hyderabad
- Apollo, Chennai
- Fortis, Mumbai
- Manipal, Bangalore
- Max, Delhi

**3 notifications for Meena (unread)**

### Response format

All responses must use the envelope: { "data": ..., "meta": { "request_id": "uuid", "timestamp": "ISO-8601" } }
Errors: { "error": { "code": "string", "message": "string" } }

### Docker Compose

Include docker-compose.yml with:
- PostgreSQL 15 on port 5432
- Backend on port 8000 with auto-reload
- Seed command: docker compose exec backend python -m app.db.seed

### Important

- Use SQLAlchemy 2.0 async with asyncpg
- Use Pydantic v2 (model_validator, ConfigDict)
- Python 3.12
- Amount fields stored as integers (paise), displayed as rupees
- All IDs are UUID v4
- Display IDs format: PA-YYYY-NNNNN (e.g., PA-2026-11820)
```

---

## Prompt 2: Login Page

**Attach:** specs/auth.md + the login mockup screenshot

```
Build the login page for a claims investigation platform.
I've attached the UI mockup — match this design exactly.

### Tech stack
- React 18 + TypeScript + Vite
- Tailwind CSS for styling
- React Router v6 for navigation
- Axios for API calls

### Project setup

Create the frontend in a `frontend/` folder. Set up:
- Vite with React + TypeScript
- Tailwind CSS (configured)
- React Router
- Axios client at src/api/client.ts (baseURL from env: VITE_API_URL, default http://localhost:8000/api/v1)

### Login Page (src/pages/LoginPage.tsx)

Match the attached mockup exactly. The layout is:

**Left panel (teal/dark background, ~45% width):**
- Zuno logo placeholder (dashed border box) at top
- Large heading: "Detect fraud before it's paid." (white text, bold)
- Subtext: "Claim intake, fraud scoring, investigation, Orbit reports and claim decisions in one place." (lighter text)
- 5 numbered steps in a vertical list with teal circle badges:
  1. Claims arrive by API or email / manual upload
  2. Fraud model scores and routes ~10% for investigation
  3. Investigator reviews and requests documents
  4. Orbit generates the investigation report
  5. Claims team approves or repudiates

**Right panel (light gray background, ~55% width):**
- Centered card (white background, rounded) containing:
  - "Sign in" heading (large, bold)
  - "Use your organisation account" subtext (gray)
  - Work email input (label + input field)
  - Password input (label + input field, type=password)
  - Role selector: "Your role (assigned by System Administrator)"
    - Row of pill/chip buttons: TPA User, Investigator, Claims & Investigations, System Administrator, Management
    - Selected chip has teal text + teal border, unselected has gray text + gray border
    - Default selected: "Claims & Investigations"
  - "Sign in" button (full width, teal background #0D9488, white text, rounded)
  - "Continue with SSO" button (full width, white background, teal border, teal text)

### Login logic

- On "Sign in" click: POST /api/v1/auth/dev-login with { email, role }
  - Map "TPA User" → "tpa_user", "Investigator" → "investigator", 
    "Claims & Investigations" → "claims_user", "System Administrator" → "admin", "Management" → "admin"
- On success: store the JWT in localStorage, redirect to /upload-claim
- On "Continue with SSO": for now, show a toast "SSO will be configured with Azure AD" (placeholder)

### Auth context (src/auth/AuthContext.tsx)

- Create a React context that holds: user object, token, isAuthenticated, login(), logout()
- Wrap the app in this provider
- Create ProtectedRoute component that redirects to /login if not authenticated

### Styling notes
- Teal color: #0D9488 (primary), #0F766E (hover)
- Font: system font stack (-apple-system, sans-serif)
- The left panel should have a subtle gradient or solid teal
- Responsive: on mobile, stack vertically (left panel on top, shorter)
- Input fields: light gray border, rounded, focus ring in teal
```

---

## Prompt 3: Upload Claim Page + App Shell

**Attach:** specs/intake.md, specs/case-api.md + the Upload Claim mockup screenshot

```
Build the Upload Claim page and the app shell (sidebar + top bar) for the claims investigation platform. The login page already exists and stores a JWT + user object in AuthContext. I've attached the UI mockup — match this design exactly.

### App Shell (src/components/AppShell.tsx)

Wraps all authenticated pages. Match the mockup layout:

**Left sidebar (dark, ~220px wide):**
- Top: Zuno logo + "Claims Investigation" title + "Fraud platform" subtitle
- Role badge pill: shows current user's role (e.g., "TPA USER") in a small teal-outlined badge
- Nav links (icons + labels):
  - Upload claim (highlighted when active — teal background)
  - My submissions
  - Help
- Bottom: User avatar circle + display name + TPA name + role
  Example: "ME" circle, "Meena · Paramount", "TPA User"

**Top bar (full width above content):**
- Search input: "Search case ID, claim ID, policy no., hospital..."
  (placeholder only for now — no backend wired yet)
- Right side: notification bell icon with red badge showing unread count (from GET /notifications?is_read=false&count_only=true), user avatar "ME"

**Content area:** renders child routes

### Upload Claim Page (src/pages/UploadClaim.tsx)

This is a 3-step wizard form. Match the mockup exactly.

**Stepper bar at top:**
- Step 1: "Claim details" (green check when complete)
- Step 2: "Document set" (highlighted when active, teal circle with "2")
- Step 3: "Review & submit" (gray, upcoming)

**Top right buttons:** "Save draft" (gray outline) + "Submit claim" (teal solid)

**Step 1 — Claim Details (form fields in a card):**
- Policy no. (text input)
- TPA claim ref. (text input)
- Claim type (dropdown: Cashless, Reimbursement)
- Claimant name (text input)
- Hospital (dropdown — populated from a static list for now: KIMS Hyderabad, Apollo Chennai, Fortis Mumbai, Manipal Bangalore, Max Delhi)
- Claimed amount (number input, formatted as ₹ with commas: ₹1,86,400)
- "Next" button to go to step 2

**Step 2 — Document Set (shown in the mockup):**
- Header: "Document set"
- Subtext: "KYC, lab reports and hospital details – PDF, JPG, PNG or ZIP up to 25 MB"
- Drag & drop zone: dashed border area with text "Drag & drop files here – or browse Or forward the claim email to claims-intake@company.com"
- File list below: for each uploaded file show:
  - Filename
  - Type dropdown (Claim form, KYC, Lab reports, Hospital details & bill, Discharge summary, Other)
  - Upload status: "Uploaded" (green text + full green progress bar), "Uploading 64%" (teal text + partial progress bar), "Error · password-protected PDF" (red text + red progress bar stub)
  - Each file is in its own card row with subtle border

**Step 3 — Review & Submit:**
- Summary of claim details + document list
- "Submit claim" button

**Right sidebar (always visible):**
- "What happens next" card:
  1. Data is extracted and a case ID is created
  2. Fraud model scores the claim
  3. ~10% are investigated; the rest are processed normally
- "My submissions" card:
  - Lists recent cases by this user (from GET /api/v1/cases?created_by=me&limit=5)
  - Each row: display_id (teal link) + status badge
  - Status badges: "Draft" (gray), "Under investigation" (orange), "Approved · settled" (green), "Repudiated" (red)

### API Integration

1. On page load: GET /api/v1/cases?created_by=me&limit=5 → populate "My submissions"
2. On page load: GET /api/v1/notifications?is_read=false → notification count
3. On "Save draft" click:
   - If new case: POST /api/v1/cases with form data + status "draft"
   - If existing draft: PATCH /api/v1/cases/{case_id}
4. On file drop/select:
   - POST /api/v1/cases/{case_id}/documents/upload-url → get presigned URL
   - PUT to the presigned URL with the file (show progress bar)
   - On success: show "Uploaded" status
   - On error: show error message
5. On "Submit claim": POST /api/v1/cases/{case_id}/submit

### Hooks to create
- src/hooks/useCases.ts — useMySubmissions(limit), useCreateCase(), useUpdateCase()
- src/hooks/useDocuments.ts — useUploadDocument(caseId)
- src/hooks/useNotifications.ts — useUnreadCount()

### Styling notes
- Match the mockup colors exactly:
  - Sidebar: dark charcoal (#1E293B)
  - Active nav: teal (#0D9488)
  - Status badges: Draft=gray, Under investigation=orange (#F97316), Approved=green (#10B981), Repudiated=red (#EF4444)
  - Upload progress: teal bar for in-progress, green bar for complete, red stub for error
  - Card backgrounds: white with subtle gray border
  - "Submit claim" button: teal solid, rounded
  - "Save draft" button: gray outline, rounded
- Amount formatting: Indian number system (₹1,86,400 not ₹186,400)
```

---

## Prompt 4: Postman Collection

**Attach:** schemas/openapi.yaml

```
Read the attached OpenAPI spec (schemas/openapi.yaml).

Generate a Postman collection JSON file (v2.1 format) saved at 
docs/postman-collection.json that covers these endpoints:

### Auth
1. POST /api/v1/auth/dev-login — Login as TPA User (meena@zuno.com, role: tpa_user)
2. POST /api/v1/auth/dev-login — Login as Claims User (priya@zuno.com, role: claims_user)
3. POST /api/v1/auth/dev-login — Login as Investigator (rajiv@zuno.com, role: investigator)
4. POST /api/v1/auth/dev-login — Login as Admin (admin@zuno.com, role: admin)
5. GET /api/v1/users/me

### TPAs
6. GET /api/v1/tpas

### Cases
7. POST /api/v1/cases — Create a draft case (use sample data: Rajesh Iyer, KIMS Hyderabad, ₹186400, Reimbursement)
8. GET /api/v1/cases — List my submissions
9. GET /api/v1/cases — List all cases (as admin)
10. GET /api/v1/cases/{case_id} — Get case detail
11. PATCH /api/v1/cases/{case_id} — Update draft (change claimant name)
12. POST /api/v1/cases/{case_id}/submit — Submit draft

### Documents
13. POST /api/v1/cases/{case_id}/documents/upload-url — Get upload URL for claim_form.pdf
14. POST /api/v1/cases/{case_id}/documents/upload-url — Get upload URL for kyc_aadhaar.jpg

### Notifications
15. GET /api/v1/notifications — Get unread notifications

### Collection setup
- Base URL variable: {{base_url}} = http://localhost:8000/api/v1
- Auth: use a collection variable {{token}} set by the login request's test script
- For login requests, add this test script:
  pm.test("Save token", function () {
    var json = pm.response.json();
    pm.collectionVariables.set("token", json.data.access_token);
  });
- For case creation, save case_id:
  pm.test("Save case_id", function () {
    var json = pm.response.json();
    pm.collectionVariables.set("case_id", json.data.id);
  });
- All other requests use: Authorization: Bearer {{token}}
- Group requests into folders: Auth, TPAs, Cases, Documents, Notifications
- Include example response bodies using the sample data
```

---

Here's a summary of the 4 prompts and what they achieve:

| Prompt | What it builds | Credits (est.) | Attach |
|---|---|---|---|
| **1 — Backend** | 9 API endpoints + ORM + seed data + Docker | ~80-100 | 5 spec/schema files |
| **2 — Login page** | Frontend scaffold + login page + auth context | ~50-60 | specs/auth.md + mockup image |
| **3 — Upload Claim** | App shell + 3-step wizard + API hooks | ~80-100 | specs/intake.md, case-api.md + mockup image |
| **4 — Postman** | 15-request collection with auto-token | ~20-30 | schemas/openapi.yaml |
| **Total** | | **~230-290 credits** | |

**Execution order matters:** Run Prompt 1 first, verify the backend works (`docker compose up`, hit health check), then run Prompts 2 and 3 for frontend, then Prompt 4 for Postman.

After each prompt, review what Kiro generated before moving to the next. If something is wrong, fix it with a small follow-up prompt ("Fix the amount formatting in CaseCreate schema — store as integer paise, display as ₹X,XX,XXX") rather than regenerating the whole thing.