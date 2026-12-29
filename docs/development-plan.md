# AI-Assisted Development Plan: Zuno Claims Investigation Platform

## Context
- Solo full-stack dev + 1 data science person (GenAI pipeline)
- Day one, no code. Primary tool: **AWS Kiro IDE** (1000 credits/month). No Claude Code on client laptop.
- Stack: React SPA, FastAPI on ECS Fargate, Aurora PostgreSQL, S3, OpenSearch, SQS/SNS/SES, Terraform
- Production target: Mar 1, 2027 (~14 weeks)

---

## The Core Idea: Spec-Driven Development with Kiro

Kiro works best when you give it **structured context** — spec files, requirements, schemas, design docs. The more precise your `.md` and `.yaml` files are, the better the generated code. Your first week is about building this "AI coding infrastructure" — the files that make every future Kiro interaction productive.

---

## Phase 0: Build the AI Coding Infrastructure (Week 0-1)

This is the most important phase. You write almost no application code — you write the **specs and context files** that Kiro will use to generate code for the next 13 weeks.

### Step 1: Project Skeleton + Kiro Context Files

Create the monorepo and immediately populate it with context:

```
zuno-claims/
├── .kiro/                        # Kiro project context
│   ├── product-spec.md           # Full product spec (derived from BRD)
│   ├── design-decisions.md       # Key architecture decisions (from HLD)
│   └── steering/                 # Kiro steering docs
│       ├── coding-standards.md   # Your coding conventions
│       └── project-rules.md     # Rules Kiro must follow
├── specs/                        # Feature specs (Kiro reads these)
│   ├── auth.md                   # Azure AD SSO + RBAC spec
│   ├── case-api.md               # Case API endpoints spec
│   ├── case-lifecycle.md         # State machine + TAT rules
│   ├── intake.md                 # Claim intake (API, email, upload)
│   ├── routing.md                # Investigator routing algorithm
│   ├── investigator-workbench.md # Workbench feature spec
│   ├── notifications.md          # Notification events catalog
│   ├── decision-closure.md       # Final decision + closure flow
│   ├── dashboard.md              # KPI dashboard spec
│   ├── external-upload.md        # No-login presigned URL flow
│   └── pipeline-contract.md      # Interface contract with GenAI team
├── schemas/
│   ├── openapi.yaml              # Full OpenAPI spec for Case API
│   ├── database.sql              # PostgreSQL schema (DDL)
│   └── events.md                 # Event catalog (SQS/SNS messages)
├── frontend/                     # React SPA (Vite + TypeScript)
├── backend/                      # FastAPI (Python)
├── infra/                        # Terraform modules
├── lambdas/                      # Lambda adapters
├── tests/                        # Shared e2e tests, fixtures
└── docs/                         # ADRs, runbooks
```

### Step 2: Write the Spec Files (what goes in each)

**`specs/case-api.md`** — This is your most important file. For every endpoint, write:
- HTTP method + path
- Request/response JSON shapes (with field descriptions)
- Auth: which roles can call it
- Business rules (e.g. "pipeline never overwrites a field whose origin is human")
- Error cases
- Link to the BRD section it implements

**`specs/case-lifecycle.md`** — The state machine:
- All case statuses: Created, Consistency_Check, Pending_Review, Under_Investigation, On_Hold, Pending_Decision, Closed_Approved, Closed_Repudiated
- Valid transitions (which role can trigger which)
- TAT clock rules: start, pause, resume, stop; working-day aware; cashless = 2hrs, reimbursement = 10-12 days
- Escalation triggers

**`specs/routing.md`** — From BRD:
- Routing algorithm inputs: required TAT, caseload, location, leave status
- Assignment flow: auto-assign -> investigator accepts/rejects -> reassignment rules
- Edge case: no eligible investigator -> supervisor alert

**`specs/pipeline-contract.md`** — The boundary with the GenAI person:
- Exact JSON schema for pipeline write-back (OCR results, extracted fields, consistency flags)
- The API endpoint they call: `POST /api/cases/{id}/pipeline-results`
- Versioning rule: pipeline can fill empty fields but never overwrite human corrections

**`.kiro/product-spec.md`** — Distill the BRD into a Kiro-friendly format:
- Product name, users, roles
- Feature list with acceptance criteria
- Out of scope items
- Glossary (TPA, TAT, Cashless, Reimbursement, Orbit, etc.)

**`.kiro/steering/coding-standards.md`** — Rules Kiro must follow:
- Python: FastAPI, Pydantic v2, SQLAlchemy 2.0 async, Alembic, Python 3.12
- TypeScript: React 18, Vite, TanStack Query, Zustand, Tailwind CSS
- All API responses use a consistent envelope (`{data, error, meta}`)
- Every endpoint must have input validation via Pydantic
- Every DB write must emit an audit event
- All S3 access via presigned URLs only (never direct bucket access from frontend)
- Tests: pytest (backend), Vitest (frontend), Playwright (e2e)

**`.kiro/steering/project-rules.md`** — Guard rails:
- Never hardcode secrets — use AWS Secrets Manager or SSM
- All external service calls go through adapter pattern (stub + real + feature flag)
- Every new endpoint needs: implementation, test, OpenAPI doc
- Role-based access is enforced server-side, never client-only
- Use the naming convention: `zuno-claims-<env>-<purpose>`

### Step 3: OpenAPI Spec + Database Schema

**`schemas/openapi.yaml`** — Write the full API contract before coding:
- Groups: Cases, Documents, Assignments, Decisions, Notifications, Users, Dashboard
- ~30-40 endpoints total
- Include request/response schemas, auth requirements, error codes
- Kiro can generate FastAPI route stubs directly from this

**`schemas/database.sql`** — The DDL for Aurora PostgreSQL:
- Tables: cases, documents, case_documents, users, assignments, decisions, audit_events, notifications, consistency_checks, fraud_flags, orbit_reports
- Indexes for common queries (case by status, by assignee, by TPA, over-TAT)
- Use Alembic to manage migrations from this baseline

### Step 4: Test Infrastructure

Before writing any feature code, set up the test harness:
- Backend: `pytest` + `conftest.py` with test database factory (Docker PostgreSQL)
- Frontend: Vitest + MSW handlers that return mock API responses
- E2E: Playwright config pointing at local dev server
- Write ONE test per layer to prove the harness works (health-check test, component render test, login e2e test)

---

## How to Use Kiro Day-to-Day (Phases 1-4)

### The Workflow for Each Feature

1. **Write/update the spec** in `specs/<feature>.md` with acceptance criteria
2. **Ask Kiro to generate a story** from the spec — it produces tasks + implementation plan
3. **Let Kiro generate the code** — route handler, Pydantic model, DB query, React component
4. **Ask Kiro to generate tests** for what it just wrote
5. **Review, adjust, commit** — Kiro's output is a draft, not final

### Kiro Features to Lean On

- **Spec-to-Story:** Paste a spec section, Kiro produces a task breakdown with code plan
- **Code Generation:** From specs/stories, generates implementation files
- **Auto-Test Generation:** After writing code, Kiro generates matching tests
- **Inline Chat:** Ask questions about your codebase, debug errors, refactor
- **Hooks:** Configure post-save hooks to auto-run linting, tests

### Credit Budget (1000/month)

- Spec-to-code generation: ~350/month (heavy in months 1-2)
- Test generation: ~200/month (continuous)
- Inline completions + chat: ~300/month (continuous)
- Debugging + refactoring: ~150/month (heavier in months 2-3)

---

## Phase 1: Backend Core + Auth (Week 1-3)

Build order (each is a Kiro story derived from a spec file):
1. FastAPI skeleton with health check, middleware, structured logging
2. Azure AD JWT validation Lambda (from `specs/auth.md`)
3. RBAC middleware — role extraction from token, permission enforcement
4. Case CRUD — create, read, update, list with filters (from `specs/case-api.md`)
5. Case state machine — status transitions with validation (from `specs/case-lifecycle.md`)
6. Document endpoints — metadata CRUD, presigned URL generation
7. TAT clock service — working-day aware start/pause/stop
8. Assignment + routing — auto-assign, accept/reject, reassign (from `specs/routing.md`)
9. Pipeline write-back endpoint — for GenAI team (from `specs/pipeline-contract.md`)

For each: write spec -> Kiro generates code -> Kiro generates tests -> review -> commit.

---

## Phase 2: React Frontend (Week 2-5)

Build order (reference the UI/UX PDF mockups):
1. App shell — layout, nav, Azure AD login via MSAL.js
2. Case Queue page — filterable table + preview sidebar
3. Case Detail page — vertical timeline + TAT clock + actions
4. Upload Claim page — TPA selector + S3 presigned upload
5. Find Case — search + results list
6. Investigator Workbench — document viewer + request documents + follow-up log
7. Decision pages — fraud score review, Orbit report, approve/repudiate
8. Overview Dashboard — KPI tiles, TAT watchlist, workload chart
9. Admin Settings — user management, routing config
10. External Upload — minimal no-auth page

For each screen: reference the mockup image + spec file -> Kiro generates component -> add tests.

---

## Phase 3: Integrations (Week 4-7)

- Stub adapters for Fraud Model + OrbitAI (feature-flagged, return fixture data)
- SES notification Lambda (assignment, document request, TAT alert, escalation)
- OpenSearch sync (case data for search + analytics)
- Presigned URL flow for external document upload (claimant/hospital)
- WebSocket or polling for in-app notifications

---

## Phase 4: Testing + Hardening + Deploy (Week 7-14)

- Integration tests hitting real Aurora + S3
- Full E2E Playwright scenarios (complete claim lifecycle)
- Load testing (Locust, target 200 req/s)
- Security scan (OWASP ZAP, RBAC bypass checks)
- Terraform for UAT + Prod environments
- CI/CD pipeline (CodePipeline or GitHub Actions)
- UAT with business users, defect fixes, sign-off
- Production deployment + hypercare

---

## First-Week Checklist

1. Create monorepo with the directory structure above
2. Write all spec files in `specs/` and `.kiro/`
3. Write `schemas/openapi.yaml` (full Case API contract)
4. Write `schemas/database.sql` (PostgreSQL DDL)
5. Write `specs/pipeline-contract.md` and share with GenAI team member
6. Set up test harnesses (pytest, Vitest, Playwright) with one passing test each
7. Terraform dev environment (VPC + Aurora + S3 + ECR)
8. FastAPI skeleton deployed to dev ECS with health check passing
9. React app with Azure AD login rendering empty case queue
