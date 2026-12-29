# Authentication & Authorization Spec

## Overview

All internal users authenticate through Azure AD (Microsoft Entra ID) SSO. The React SPA uses MSAL.js to obtain tokens. The API Gateway Lambda authorizer validates tokens on every request and maps AD groups to platform roles.

## Authentication Flow

1. User opens the SPA → redirected to Azure AD login
2. Azure AD returns an ID token + access token to the SPA (MSAL.js handles PKCE flow)
3. SPA sends the access token in `Authorization: Bearer <token>` header on every API call
4. API Gateway invokes the Lambda authorizer
5. Lambda authorizer:
   - Validates the JWT signature against Azure AD's JWKS endpoint (cached)
   - Checks `aud` (audience) matches our app registration client ID
   - Checks `iss` (issuer) matches our Azure AD tenant
   - Checks token expiry
   - Extracts group claims from the token
   - Maps AD groups to platform roles (Claims User, Investigator, System Administrator)
   - Returns an IAM policy allowing/denying the request, with role in the context
6. Case API reads the role and user identity from the API Gateway request context

## Roles & Permissions

### Claims User
- View cases assigned to their TPA(s)
- Edit claim fields and documents at ingestion and on hold
- Review consistency-check flags
- Submit claims to fraud scoring (after mandatory document check passes)
- Decide whether to investigate
- Review Orbit AI report and colour-code
- Make final decision (approve / repudiate)
- View their own KPIs

### Investigator
- View cases assigned to them
- Accept / reject assigned cases (with reason)
- Review and download documents
- Request documents from claimant / hospital
- Put case on hold
- Log follow-up activities (phone call, hospital visit)
- Upload investigation findings
- View their own KPIs

### System Administrator
- Manage users: create, update, deactivate, assign roles and TPA scope
- Manage business rules: routing parameters, escalation thresholds, retention settings
- View analytics across ALL cases (filterable by TPA, date, status)
- View system health and audit logs

## TPA-Level Data Scoping

- Each Claims User and Investigator is mapped to one or more TPAs
- The Case API enforces TPA scoping on every query — a user sees only cases from their assigned TPA(s)
- System Administrators see all TPAs
- TPA assignment is stored in the users table and checked in every query's WHERE clause
- This is NOT a frontend filter — it is enforced in the SQL query

## External Access (No Login)

- Claimants and hospitals access the document upload page via a presigned URL
- No authentication required — the URL itself is the credential
- The URL is single-purpose, time-limited (24 hours), and scoped to one case
- The upload page is a separate minimal React route, not behind the auth guard

## Service-to-Service Auth

- The GenAI pipeline (Step Functions / Lambda) authenticates to the Case API using a service token
- This is a separate mechanism from user auth — the Lambda authorizer recognises the service token and assigns a "pipeline" role
- The pipeline role can only call `POST /api/v1/cases/{id}/pipeline-results`

## Implementation Details

### Frontend (MSAL.js)
- Library: `@azure/msal-browser` + `@azure/msal-react`
- Auth flow: Authorization Code with PKCE (SPA)
- Token caching: MSAL handles in-browser token cache
- Silent token renewal: MSAL handles automatically
- Redirect URI: `https://<app-domain>/auth/callback`
- Scopes: `api://<client-id>/Cases.ReadWrite`

### Lambda Authorizer
- Runtime: Python 3.12 on ARM64
- Caches JWKS keys for 24 hours
- Returns a cached IAM policy for repeat tokens (5-minute cache with token hash as key)
- Timeout: 5 seconds
- Memory: 256 MB

### Azure AD Configuration (Zuno provides)
- App registration with client ID and client secret
- Redirect URIs for each environment
- Group claims enabled in token
- Three AD groups mapped to three platform roles
