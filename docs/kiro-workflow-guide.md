# Kiro Workflow Guide — Day-to-Day Usage

## How Kiro + Spec Files Work Together

Kiro reads `.kiro/` automatically for project context. But it does NOT automatically read `specs/` and `schemas/` — you need to **reference them in your prompts**. The pattern is:

```
Read specs/<file>.md and implement <what you need>
```

Kiro will read the file, understand the contract, and generate code that follows it. The more precise your spec, the less you need to fix afterwards.

---

## The Golden Prompt Pattern

Every feature follows this 5-step cycle:

```
Step 1: GENERATE  → "Read specs/X.md and implement Y"
Step 2: TEST      → "Write tests for what you just created"
Step 3: REVIEW    → You read the generated code, fix issues
Step 4: INTEGRATE → "Wire this into the router/page/module"
Step 5: VERIFY    → Run tests, check in browser
```

Don't skip Step 2. Tests generated alongside code catch 80% of integration bugs later.

---

## Prompt Templates (Copy-Paste Ready)

### Backend: New Endpoint

```
Read specs/case-api.md, specifically the section on [endpoint name].
Read schemas/database.sql for the table structure.
Read .kiro/steering/coding-standards.md for conventions.

Create:
1. Pydantic request/response models in app/schemas/
2. SQLAlchemy query in app/services/
3. Route handler in app/routers/
4. Follow the business rules exactly as specified in the spec.

The response must use the standard envelope format: {data, meta}.
Add an audit event as described in the spec.
```

### Backend: Test for an Endpoint

```
Read the route handler in app/routers/[file].py and the service in app/services/[file].py.
Write pytest tests covering:
1. Happy path — valid request returns expected response
2. Auth — unauthorized role gets 403
3. Business rule violations — returns 409 or 422 with clear error
4. Edge cases mentioned in specs/case-api.md for this endpoint
Use the test fixtures from tests/conftest.py.
```

### Frontend: New Page

```
Read specs/[feature].md for the functional requirements.
Read the UI/UX mockup description in that spec.
Read specs/case-api.md for the API endpoints this page calls.

Create a React page component at src/pages/[PageName].tsx that:
1. Fetches data using TanStack Query hooks
2. Matches the layout described in the spec
3. Uses Tailwind CSS for styling
4. Handles loading, error, and empty states
5. Is responsive (the spec mentions mobile use for investigator pages)
```

### Frontend: API Hook

```
Read schemas/openapi.yaml, specifically the [endpoint] path.
Create a TanStack Query hook in src/hooks/use[Resource].ts that:
1. Calls [METHOD] /api/v1/[path]
2. Has TypeScript types matching the response schema
3. Uses the axios client from src/api/client.ts
4. Handles pagination if the endpoint supports cursor
```

### Database Migration

```
Read schemas/database.sql for the full schema.
Create an Alembic migration that adds the [table_name] table
exactly as defined in the schema, including:
- All columns with correct types
- Indexes
- Foreign key constraints
- Enum types if not already created
```

### Lambda Function

```
Read schemas/events.md for the [queue_name] message format.
Read specs/[relevant_spec].md for the business logic.

Create a Lambda handler in lambdas/[name]/handler.py that:
1. Reads messages from SQS queue [queue_name]
2. Processes according to the spec
3. Handles errors with retry logic
4. Uses structured logging
```

### Terraform Module

```
Create a Terraform module in infra/modules/[service]/ with:
1. main.tf — resource definitions
2. variables.tf — inputs with descriptions
3. outputs.tf — resource ARNs and endpoints
Follow the naming convention: zuno-claims-${var.env}-[purpose]
Tag all resources: Project=zuno-claims, Env=${var.env}, Owner=ganit
```

---

## Phase-by-Phase Execution

### Phase 0 — DONE: AI Coding Infrastructure
✅ .kiro/ context files
✅ specs/ feature specs
✅ schemas/ technical contracts
✅ docs/development-plan.md

---

### Phase 1: Backend Core + Auth (Week 1-3)

**Day 1-2: Project skeleton**

Prompt 1 — FastAPI scaffold:
```
Create a FastAPI project in the backend/ folder with:
- app/main.py with FastAPI app, CORS middleware, structured JSON logging
- app/config.py loading settings from environment variables
  (DATABASE_URL, AWS_REGION, S3_BUCKET, SQS_INTAKE_QUEUE_URL, etc.)
- app/db/session.py with async SQLAlchemy engine and session factory
  for Aurora PostgreSQL
- Dockerfile (Python 3.12 slim, uvicorn)
- requirements.txt (fastapi, uvicorn, sqlalchemy[asyncio], asyncpg,
  pydantic, pydantic-settings, boto3, python-jose, httpx)
- pyproject.toml with ruff and mypy config
Read .kiro/steering/coding-standards.md for conventions.
```

Prompt 2 — Health endpoint + test harness:
```
Add a health check endpoint GET /api/v1/health that returns
{"status": "healthy", "version": "1.0.0"}.
Then set up the test harness:
- tests/conftest.py with async test client, test database using
  testcontainers-python (PostgreSQL), and override for the DB dependency
- tests/test_health.py that hits the health endpoint and asserts 200
Make sure pytest-asyncio is configured.
```

Prompt 3 — Docker compose for local dev:
```
Create docker-compose.yml in the project root with:
- PostgreSQL 15 (port 5432, matches Aurora)
- LocalStack (S3, SQS, SNS — for local AWS service stubs)
- OpenSearch single-node (port 9200)
- Backend service building from backend/Dockerfile
Environment variables should match what app/config.py expects.
```

**Day 2-3: Database + Auth**

Prompt 4 — ORM models:
```
Read schemas/database.sql completely.
Create SQLAlchemy 2.0 async ORM models in app/models/ with one file
per table group:
- app/models/base.py (declarative base, common mixins)
- app/models/user.py (users, tpas, user_tpa_assignments,
  user_claim_type_specialisations)
- app/models/case.py (cases, documents, case_notes,
  document_requests)
- app/models/assignment.py (assignments)
- app/models/decision.py (decisions, orbit_reports, feedback)
- app/models/pipeline.py (pipeline_results)
- app/models/notification.py (notifications)
- app/models/audit.py (audit_events)
Match every column, type, constraint, and index from the SQL exactly.
Use mapped_column() style (SQLAlchemy 2.0).
```

Prompt 5 — First Alembic migration:
```
Set up Alembic in backend/alembic/ with async support (using asyncpg).
Generate an initial migration from the ORM models that creates all
tables. The migration should be equivalent to schemas/database.sql.
Make sure alembic.ini reads DATABASE_URL from the environment.
```

Prompt 6 — Auth middleware:
```
Read specs/auth.md completely.
Implement:
1. app/auth/jwt.py — decode and validate Azure AD JWT tokens
   (using python-jose, validating issuer, audience, expiry)
2. app/auth/dependencies.py — FastAPI dependency that extracts the
   current user from the token (role, user_id, TPA scope)
3. app/auth/rbac.py — decorator/dependency that checks if the current
   user's role is allowed for the endpoint
4. For the pipeline service token: a separate validation path that
   checks against a secret stored in config
Follow the role-permission matrix in specs/auth.md.
```

**Day 3-5: Case CRUD**

Prompt 7 — Case create + list:
```
Read specs/case-api.md sections: POST /cases and GET /cases.
Read specs/case-lifecycle.md for the initial status rules.

Create:
1. app/schemas/case.py — Pydantic models: CaseCreate, CaseSummary,
   CaseDetail, CaseListResponse (paginated with cursor)
2. app/services/case_service.py — create_case() generates display_id
   from sequence, writes to DB, puts message on SQS intake queue.
   list_cases() with TPA scoping, status/claim_type filters,
   cursor pagination, sorting.
3. app/routers/cases.py — POST /api/v1/cases and GET /api/v1/cases
4. Write tests for both endpoints.
```

Prompt 8 — Case detail (workbench payload):
```
Read specs/case-api.md section: GET /cases/{case_id}.
This is the big one — it returns the full case with:
- Case fields + extracted fields
- Documents list
- Assignment info
- Fraud flags
- Orbit report (if available)
- Timeline (from audit_events)
- Notes
Create the service that assembles this payload with eager-loaded
relationships. Test with a fixture case that has documents and
audit events.
```

Prompt 9 — Case state machine:
```
Read specs/case-lifecycle.md completely — all 15 statuses and
valid transitions.
Create app/services/state_machine.py that:
1. Defines all valid transitions as a dict
2. Has a transition() function that validates the transition,
   updates the case status, handles TAT clock (start/pause/stop),
   and writes an audit event
3. Raises a clear error if the transition is invalid
4. TAT logic: working-day aware (Mon-Fri), cashless = 2hrs,
   reimbursement = 10-12 days
Write thorough tests — every valid transition and several invalid ones.
```

**Day 5-7: Remaining backend endpoints**

Continue the same pattern for each group. The prompt structure is always:
```
Read specs/[relevant-spec].md section on [feature].
Read specs/case-api.md for the endpoint contract.
Create: schemas, service, router, tests.
```

Build in this order:
1. Document endpoints (upload-url, download-url, delete)
2. Case actions (submit-for-scoring, investigation-decision, final-decision)
3. Assignment (accept, reject, hold, resume, reassign)
4. Investigation (request-documents, follow-ups, upload-findings)
5. Pipeline write-back endpoint
6. Notifications (list, mark read)
7. Dashboard KPIs + export
8. Users CRUD (admin)
9. TPA CRUD (admin)
10. External upload (token validation, presigned URLs)
11. TPA intake (API key auth)
12. GET /users/me

---

### Phase 2: React Frontend (Week 2-5)

**Day 1: App shell**

Prompt 1 — Vite + MSAL setup:
```
Create a React 18 app in frontend/ using Vite with TypeScript.
Install and configure: @azure/msal-browser, @azure/msal-react,
@tanstack/react-query, zustand, tailwindcss, axios, react-router-dom.

Set up:
1. src/auth/msalConfig.ts — MSAL configuration (clientId, authority,
   redirectUri from env vars)
2. src/auth/AuthProvider.tsx — MsalProvider wrapper
3. src/auth/ProtectedRoute.tsx — redirects to login if not authenticated
4. src/api/client.ts — axios instance that attaches the MSAL access
   token to every request as Bearer header
5. src/App.tsx — router with protected routes
6. src/main.tsx — entry point with MsalProvider and QueryClientProvider

Read specs/auth.md for the MSAL PKCE flow.
The external upload route (/upload/:token) must NOT be protected.
```

Prompt 2 — Layout + nav:
```
Create the app shell layout:
1. src/components/Layout.tsx — sidebar nav + top bar + content area
2. Sidebar links: Case Queue, Upload Claim, Find Case, Dashboard,
   Admin (admin role only)
3. Top bar: user name from MSAL, notification bell with unread count,
   logout button
4. Use Tailwind CSS. Clean, professional look — white background,
   gray sidebar, Zuno brand blue (#1a56db) for primary actions.
```

**Day 2-3: Case Queue (landing page)**

```
Read specs/dashboard.md "Backlog / Case Queue" section.
Read specs/case-api.md GET /cases for the API contract.

Create src/pages/CaseQueue.tsx:
1. Filter tabs: All | Pending | In Progress | On Hold | Over TAT
   (each shows count from API)
2. Table: Case ID, Claimant, Claim type, Waiting on (badge), Clock
3. Clicking a row shows preview sidebar (case summary + TAT + "Open")
4. Cursor pagination (load more button)
5. Create src/hooks/useCases.ts — TanStack Query hook for GET /cases

This is the first page users see after login. Make it polished.
```

**Day 3-10: Remaining pages**

Build each page with the same pattern:
```
Read specs/[feature].md for requirements and UI description.
Read specs/case-api.md for the endpoints this page calls.
Create the page component, hooks, and any shared components.
```

Build order (each depends on the previous):
1. **Case Detail** — the most complex page (timeline, documents, actions)
2. **Upload Claim** — TPA dropdown + S3 presigned upload
3. **Find Case** — search input + results (uses OpenSearch endpoint)
4. **Investigator Workbench** — document review + request docs + follow-ups
5. **Decision pages** — fraud review → Orbit review → approve/repudiate
6. **Dashboard** — KPI tiles + TAT watchlist + workload chart
7. **External Upload** — minimal, no-auth, separate route
8. **Admin pages** — user management, TPA management

For each page, after generation:
```
Write Vitest tests for [PageName].tsx covering:
1. Renders correctly with mock data
2. Loading and error states
3. User interactions (clicks, form submissions)
Use MSW to mock the API responses.
```

---

### Phase 3: Integrations (Week 4-7)

**Lambda functions — one at a time:**

```
Read schemas/events.md for the [queue-name] message format.
Read specs/[relevant].md for the business rules.

Create lambdas/[name]/handler.py:
- Entry point: def handler(event, context)
- Parse SQS records from event
- Process each message
- Handle errors, log structured JSON
- Requirements in lambdas/[name]/requirements.txt

Also create lambdas/[name]/test_handler.py with unit tests.
```

Build order:
1. **authorizer/** — JWT validation (most critical, blocks all API calls)
2. **notification/** — SES/SNS sends (needed for assignment + doc requests)
3. **email-intake/** — parse inbound emails
4. **opensearch-sync/** — index cases on status change
5. **tat-monitor/** — periodic TAT deadline check
6. **assignment-timeout/** — expire unaccepted assignments
7. **fraud-adapter/** — stub that returns fixture data (feature-flagged)

**Adapter pattern for Account B services:**

```
Read .kiro/steering/project-rules.md about the adapter pattern.
Read specs/pipeline-contract.md "Stage 4: Fraud Scoring".

Create app/adapters/fraud_model.py with:
1. FraudModelAdapter (abstract base)
2. StubFraudModelAdapter — returns fixture fraud flags (default)
3. RealFraudModelAdapter — calls Account B HTTPS endpoint
4. Feature flag in config to switch between them
5. Tests for the stub adapter
```

---

### Phase 4: Testing + Hardening + Deploy (Week 7-14)

**E2E tests:**
```
Create a Playwright test in tests/e2e/test_claim_lifecycle.ts that:
1. Logs in as Claims User via Azure AD (use test account)
2. Uploads a claim for TPA X
3. Waits for pipeline processing (mock or stub)
4. Reviews fraud flags
5. Sends case for investigation
6. Switches to Investigator user
7. Accepts the assignment
8. Requests documents, logs a follow-up
9. Uploads findings
10. Switches back to Claims User
11. Reviews Orbit report
12. Makes final decision (approve)
13. Verifies case is closed
This tests the entire happy path end-to-end.
```

**Terraform:**
```
Read the AWS resource doc for naming and tagging conventions.
Create infra/modules/[service]/ one module at a time.
Start with: networking → aurora → s3 → ecs → api-gateway.
Then: sqs → sns → ses → lambda → opensearch → cloudfront.
Each module should have variables.tf, main.tf, outputs.tf.
Create infra/envs/dev/main.tf that wires all modules together.
```

---

## Credit-Saving Tips

1. **Don't regenerate entire files.** When fixing a bug, point Kiro to
   the specific function: "Fix the pagination logic in
   app/services/case_service.py list_cases() — cursor should encode
   the last case's created_at, not its ID"

2. **Batch related work.** Instead of 5 separate prompts for 5 endpoints
   in the same router, do them in 1-2 prompts: "Implement all endpoints
   in the Assignment section of specs/case-api.md"

3. **Use inline completions** for repetitive patterns. After Kiro sees
   2-3 similar endpoint handlers, it will auto-complete the rest.

4. **Don't ask Kiro to explain code.** Read it yourself — save credits
   for generation and testing.

5. **Front-load spec references.** The more context in one prompt, the
   fewer follow-up corrections.

---

## Common Pitfalls

**"Kiro generated code that doesn't match the spec"**
→ You probably gave it a vague prompt. Always say "Read specs/X.md" explicitly.

**"The generated tests are shallow / just test the happy path"**
→ List the edge cases you want tested. Reference the business rules section of the spec.

**"Kiro changed my existing code when I asked for something new"**
→ Be specific about which files to create vs. modify. Say "Create a new file" or "Add to the existing router."

**"I ran out of credits mid-month"**
→ Use Kiro's inline completions (cheaper) for boilerplate. Save full chat prompts for complex logic.

**"The frontend and backend don't agree on the API shape"**
→ Both should reference schemas/openapi.yaml. If you change an endpoint, update the OpenAPI spec first, then update both sides.
