# Architecture & Design Decisions

Derived from HLD v1.1 (Oct 2026). These are locked decisions — do not revisit.

## D1: Single React SPA, No BFF

**Decision:** One internal, role-aware React SPA with client-side routing. No separate Backend-for-Frontend tier. No split TPA portal.

**Why:** The BFF was justified by external TPA logins and a streamed GenAI copilot. BRD removed TPA logins; Orbit report is an ingested artifact. The FastAPI Case API serves the role-scoped payload directly — the BFF's job.

## D2: Azure AD for Identity, Not Cognito

**Decision:** All three roles authenticate through Azure AD (Microsoft Entra ID). No external logins. The SPA carries Azure AD tokens; the Case API validates them and maps AD groups to roles.

**Why:** All users are internal Zuno staff. Cognito was only needed for external/TPA identity, which no longer exists.

## D3: Aurora Serverless v2 (PostgreSQL), Not DynamoDB

**Decision:** Aurora Serverless v2 as the system of record for workflow state. Documents, reports and model payloads stay in S3. Search in OpenSearch.

**Why:** The BRD is heavy on role-scoped analytics, filters, investigator performance, and audit — query-shaped workloads whose access patterns are still being defined. Relational fits better than fixed DynamoDB patterns.

## D4: FastAPI on ECS Fargate (BE-3 Hybrid)

**Decision:** Synchronous FastAPI Case API on ECS Fargate as the system of record, plus asynchronous Step Functions AI pipeline.

**Why:** The Case API does everything a BFF would (aggregation, role-scoping, presigned URLs) plus is the single writer of Aurora. ECS Fargate is confirmed.

## D5: Bedrock Only for OCR, Not Textract

**Decision:** Amazon Bedrock for both English and Hindi OCR, document separation, classification, and field extraction. Textract is NOT used.

**Why:** Textract does not support Hindi. Bedrock handles both languages through a single path.

## D6: Stub-First Integration for Account B Services

**Decision:** Fraud Propensity Model and OrbitAI sit in Account B, accessed via HTTPS APIs through adapter Lambdas. Each adapter has a stub mode and a feature flag. Stubs return labelled placeholder responses.

**Why:** Access to Account B may arrive late. Stub-first keeps the build testable. The switch to live is a flag change, not a rewrite.

## D7: Pipeline Never Overwrites Human Edits

**Decision:** Both the pipeline and Claims User can write claim fields. Rule: the pipeline never overwrites a field whose origin is "human". Pipeline may fill an empty field or attach a suggestion beside a human value. Human correction always wins.

**Why:** Prevents automated processes from silently reverting manual corrections.

## D8: Every Claim Scored by Fraud Model

**Decision:** Every claim goes through the Fraud Propensity Model (not just flagged ones). The model returns flags and signals (no colour-code). The Claims User decides whether to investigate — a human gate, not an automatic route.

**Why:** Platform is the front door for all claims. Human judgment gate prevents over-reliance on model output.

## D9: OrbitAI Runs Post-Investigation Only

**Decision:** OrbitAI runs AFTER the investigator uploads findings, not during intake. It produces a full report including a colour-code and metrics.

**Why:** Orbit needs investigation findings as input. The colour-code comes from Orbit, not the fraud model.

## D10: OpenSearch for Search and Analytics

**Decision:** OpenSearch domain for case/document search (Backlog, Find Case) and analytics (Dashboard KPIs). Fed from case write-back events, not from user keystrokes.

**Why:** Flexible search and aggregation queries; Aurora handles transactional workload.

## Component Stack Summary

- **Frontend:** React 18 SPA, Vite, TypeScript, S3 + CloudFront + WAF
- **Identity:** Azure AD (Entra ID) SSO, MSAL.js on frontend, JWT validation on backend
- **API:** FastAPI on ECS Fargate, behind API Gateway (REST) with Lambda authorizer
- **Pipeline:** Step Functions + Lambda + Bedrock (owned by GenAI team)
- **Database:** Aurora Serverless v2 (PostgreSQL) — system of record
- **Storage:** S3 (documents, reports, SPA, logs, artifacts)
- **Search:** OpenSearch (case search, analytics)
- **Messaging:** SQS (routing, extraction, notification queues + DLQs), SNS (case events, alerts), SES (email intake + outbound)
- **External:** Fraud Model + OrbitAI in Account B via HTTPS adapters
- **Ops:** CloudWatch (logs, metrics, alarms, dashboards), CloudTrail (audit)
- **IaC:** Terraform
- **CI/CD:** CodePipeline or GitHub Actions
