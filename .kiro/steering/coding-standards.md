# Coding Standards

## Python (Backend + Lambdas)

- **Runtime:** Python 3.12, ARM64 (Graviton) for Lambda and ECS
- **Framework:** FastAPI with async endpoints
- **Models:** Pydantic v2 for request/response validation
- **ORM:** SQLAlchemy 2.0 with async engine (`asyncpg`)
- **Migrations:** Alembic (auto-generate from SQLAlchemy models)
- **Testing:** pytest + pytest-asyncio + httpx (AsyncClient for FastAPI TestClient)
- **Linting:** ruff (format + lint), mypy for type checking
- **Dependency management:** Poetry or pip-tools with pinned versions

### Python Conventions
- Use `snake_case` for functions, variables, modules
- Use `PascalCase` for classes and Pydantic models
- Group imports: stdlib, third-party, local (ruff handles this)
- Every endpoint returns a consistent envelope: `{"data": ..., "error": null, "meta": {...}}`
- Every DB model has `created_at`, `updated_at` (auto-managed), and `created_by`
- Use dependency injection for database sessions, current user, and config
- Async everywhere — no synchronous DB calls in request handlers
- Log structured JSON (use `structlog` or Python `logging` with JSON formatter)

## JavaScript (Frontend)

- **Runtime:** Node 20+
- **Framework:** React 18 with functional components and hooks only
- **Build:** Vite
- **Language:** JavaScript (ES2022+, JSX)
- **Styling:** Tailwind CSS (utility-first)
- **State management:**
  - Server state: TanStack Query (React Query v5) — all API calls go through query/mutation hooks
  - Client/UI state: Zustand (minimal stores)
- **Routing:** React Router v6 with lazy-loaded routes
- **Auth:** MSAL.js (@azure/msal-browser + @azure/msal-react)
- **Testing:** Vitest + React Testing Library + MSW (Mock Service Worker)
- **Linting:** ESLint + Prettier

### JavaScript Conventions
- Use `camelCase` for variables and functions
- Use `PascalCase` for components
- One component per file, file name matches component name
- Co-locate component tests: `CaseQueue.jsx` + `CaseQueue.test.jsx`
- API calls in `src/api/` with JSDoc comments for request/response shapes
- Pages in `src/pages/`, reusable components in `src/components/`
- Use PropTypes for component prop validation
- Prefer `const` over `let`; never use `var`
- File extensions: `.jsx` for React components, `.js` for utilities/hooks

## Terraform (Infrastructure)

- **Version:** Terraform 1.6+
- **Backend:** S3 + DynamoDB state locking
- **Structure:** One module per service group (network, data, compute, edge, messaging, observability)
- **Naming:** `zuno-claims-<env>-<purpose>` for all resources
- **Tagging:** Every resource gets `Project=zuno-claims`, `Env=<env>`, `Owner=ganit`, `ManagedBy=terraform`
- **Variables:** Environment-specific values in `environments/<env>.tfvars`
- **Outputs:** Export ARNs, endpoints, and security group IDs needed by other modules

## General Rules

- No secrets in code — use AWS Secrets Manager or SSM Parameter Store
- No `console.log` in production frontend code — use a logger
- No `print()` in production Python code — use structured logging
- Every new file needs a purpose — no empty placeholder files
- Keep functions under 50 lines; extract when longer
- Prefer composition over inheritance
- API error responses include a machine-readable `error_code` and a human-readable `message`
