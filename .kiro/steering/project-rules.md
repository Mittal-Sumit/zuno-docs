# Project Rules

These rules apply to all code generation and must not be violated.

## Security

- Role-based access is enforced SERVER-SIDE in the Case API, never client-only
- TPA-level data scoping is enforced server-side — a Claims User assigned to TPA-A must never see TPA-B cases, even if the frontend is bypassed
- All S3 access from the browser uses presigned URLs issued by the Case API after an access check — never expose bucket credentials to the frontend
- Presigned URLs expire after 15 minutes (upload) or 60 minutes (download)
- Azure AD tokens are validated on every API request by the Lambda authorizer
- No PII in log messages — mask claim numbers, names, and document content
- All data at rest encrypted with KMS customer-managed keys
- All data in transit over TLS 1.2+
- Never store secrets in code, environment variables, or config files — use Secrets Manager or SSM Parameter Store

## Architecture

- The Case API (FastAPI) is the ONLY writer of Aurora — no direct DB access from Lambda, frontend, or other services
- External services (Fraud Model, OrbitAI) are accessed ONLY through adapter Lambdas with stub mode + feature flag (SSM parameter)
- The pipeline never overwrites a field whose origin is "human" — human corrections always win
- Every write to the database emits an audit event (who, what, when, old value, new value)
- Every state transition follows the case lifecycle state machine — invalid transitions are rejected
- Use the naming convention `zuno-claims-<env>-<purpose>` for ALL AWS resources
- Tags on every resource: `Project=zuno-claims`, `Env`, `Owner=ganit`, `ManagedBy=terraform`

## Development

- Every new API endpoint requires: implementation + test + OpenAPI documentation
- Every new React page requires: component + test + route registration
- Tests run in CI on every push — broken tests block merge
- No endpoint without input validation (Pydantic models)
- No endpoint without authentication check (except health check and external upload)
- Database schema changes go through Alembic migrations — never modify the database directly
- Feature flags for incomplete features — never deploy half-finished work behind a broken route

## API Design

- All API responses use a consistent envelope: `{"data": ..., "error": null, "meta": {"request_id": "...", "timestamp": "..."}}`
- Error responses: `{"data": null, "error": {"code": "CASE_NOT_FOUND", "message": "Case with ID X not found"}, "meta": {...}}`
- Pagination: cursor-based for lists (`?cursor=...&limit=25`)
- Filtering: query parameters (`?status=in_progress&tpa=tpa_a`)
- All dates in ISO 8601 UTC (`2027-01-15T10:30:00Z`)
- All IDs are UUIDs (v4), displayed as `CASE-XXXX` format to users

## GenAI Team Interface

- The GenAI team's pipeline calls ONE endpoint: `POST /api/v1/cases/{case_id}/pipeline-results`
- This endpoint accepts OCR results, extracted fields, consistency-check flags
- The pipeline identifies itself with a service token (not a user token)
- The endpoint validates the payload, applies the "never overwrite human" rule, and writes to Aurora
- Pipeline results are versioned — a re-run creates a new version, keeps the prior one
