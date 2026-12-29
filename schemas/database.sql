-- Zuno GI Claims Investigation Platform — PostgreSQL Schema
-- Aurora Serverless v2 (PostgreSQL 15+)
-- This is the baseline DDL. Managed via Alembic migrations.

-- Extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- =============================================================================
-- ENUMS
-- =============================================================================

CREATE TYPE case_status AS ENUM (
    'created',
    'processing',
    'consistency_check',
    'pending_review',
    'pending_scoring',
    'scored',
    'pending_assignment',
    'assigned',
    'under_investigation',
    'on_hold',
    'pending_orbit_report',
    'pending_decision',
    'closed_approved',
    'closed_repudiated',
    'escalated'
);

CREATE TYPE claim_type AS ENUM ('cashless', 'reimbursement');

CREATE TYPE user_role AS ENUM ('claims_user', 'investigator', 'admin');

CREATE TYPE assignment_status AS ENUM ('assigned', 'accepted', 'rejected', 'reassigned', 'timed_out');

CREATE TYPE document_source AS ENUM ('tpa_upload', 'manual_upload', 'email_intake', 'claimant_upload', 'hospital_upload', 'pipeline_separated', 'investigator_upload');

CREATE TYPE field_origin AS ENUM ('pipeline', 'human');

CREATE TYPE notification_event_type AS ENUM (
    'case_created', 'pipeline_completed', 'pipeline_failed',
    'case_on_hold', 'orbit_report_ready', 'documents_received',
    'over_tat_warning', 'over_tat_breach', 'reassignment_needed',
    'case_rejected_by_investigator', 'case_assigned', 'case_reassigned_away',
    'case_resumed', 'reassignment_escalation', 'email_send_failure',
    'system_alert'
);

-- =============================================================================
-- USERS & TPAS
-- =============================================================================

CREATE TABLE tpas (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(200) NOT NULL,
    code VARCHAR(50) NOT NULL UNIQUE,
    api_key_hash VARCHAR(256),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    azure_ad_oid VARCHAR(100) UNIQUE NOT NULL,
    email VARCHAR(255) NOT NULL,
    display_name VARCHAR(200) NOT NULL,
    role user_role NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    -- Investigator-specific fields (null for non-investigators)
    max_caseload INTEGER DEFAULT 10,
    location VARCHAR(200),
    is_available BOOLEAN DEFAULT TRUE,
    leave_start DATE,
    leave_end DATE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE user_tpa_assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    tpa_id UUID NOT NULL REFERENCES tpas(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(user_id, tpa_id)
);

CREATE TABLE user_claim_type_specialisations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    claim_type claim_type NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(user_id, claim_type)
);

-- =============================================================================
-- CASES
-- =============================================================================

CREATE TABLE cases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    display_id VARCHAR(20) NOT NULL UNIQUE,
    tpa_id UUID NOT NULL REFERENCES tpas(id),
    tpa_claim_reference VARCHAR(200),
    status case_status NOT NULL DEFAULT 'created',
    claim_type claim_type,
    -- Claimant info
    claimant_name VARCHAR(300),
    policy_number VARCHAR(100),
    hospital_name VARCHAR(300),
    -- Extracted fields (JSONB for flexibility, typed fields above for key data)
    extracted_fields JSONB DEFAULT '{}',
    -- TAT tracking
    tat_started_at TIMESTAMPTZ,
    tat_deadline TIMESTAMPTZ,
    tat_paused_at TIMESTAMPTZ,
    tat_total_paused_seconds INTEGER DEFAULT 0,
    is_over_tat BOOLEAN DEFAULT FALSE,
    -- Consistency check results
    consistency_check_status VARCHAR(30) DEFAULT 'pending',
    consistency_flags JSONB DEFAULT '[]',
    mandatory_documents_met BOOLEAN,
    mandatory_documents_missing JSONB DEFAULT '[]',
    -- Fraud scoring
    fraud_scored BOOLEAN DEFAULT FALSE,
    fraud_flags JSONB DEFAULT '[]',
    fraud_model_version VARCHAR(50),
    -- Investigation decision
    investigation_decision VARCHAR(30),
    investigation_decision_reason TEXT,
    investigation_decided_by UUID REFERENCES users(id),
    investigation_decided_at TIMESTAMPTZ,
    -- Pipeline tracking
    latest_pipeline_run_id UUID,
    pipeline_error JSONB,
    -- Metadata
    created_by UUID REFERENCES users(id),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE SEQUENCE case_display_id_seq START 1000;

CREATE INDEX idx_cases_status ON cases(status);
CREATE INDEX idx_cases_tpa ON cases(tpa_id);
CREATE INDEX idx_cases_claim_type ON cases(claim_type);
CREATE INDEX idx_cases_created_at ON cases(created_at DESC);
CREATE INDEX idx_cases_tat_deadline ON cases(tat_deadline) WHERE status NOT IN ('closed_approved', 'closed_repudiated');
CREATE INDEX idx_cases_over_tat ON cases(is_over_tat) WHERE is_over_tat = TRUE;
CREATE INDEX idx_cases_display_id ON cases(display_id);

-- =============================================================================
-- DOCUMENTS
-- =============================================================================

CREATE TABLE documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id) ON DELETE CASCADE,
    filename VARCHAR(500) NOT NULL,
    s3_key VARCHAR(1000) NOT NULL,
    content_type VARCHAR(100),
    file_size_bytes BIGINT,
    document_type VARCHAR(100),
    language VARCHAR(10),
    source document_source NOT NULL,
    uploaded_by UUID REFERENCES users(id),
    -- Pipeline metadata
    ocr_text_s3_key VARCHAR(1000),
    classification_confidence FLOAT,
    page_count INTEGER,
    -- Soft delete
    is_deleted BOOLEAN DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_documents_case ON documents(case_id) WHERE is_deleted = FALSE;

-- =============================================================================
-- ASSIGNMENTS
-- =============================================================================

CREATE TABLE assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id),
    investigator_id UUID NOT NULL REFERENCES users(id),
    status assignment_status NOT NULL DEFAULT 'assigned',
    routing_score FLOAT,
    is_manual BOOLEAN DEFAULT FALSE,
    assigned_by UUID REFERENCES users(id),
    assigned_at TIMESTAMPTZ DEFAULT NOW(),
    accepted_at TIMESTAMPTZ,
    rejected_at TIMESTAMPTZ,
    rejection_reason TEXT,
    response_deadline TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_assignments_case ON assignments(case_id);
CREATE INDEX idx_assignments_investigator ON assignments(investigator_id, status);
CREATE INDEX idx_assignments_active ON assignments(investigator_id) WHERE status IN ('assigned', 'accepted');

-- =============================================================================
-- DECISIONS
-- =============================================================================

CREATE TABLE decisions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id) UNIQUE,
    decision VARCHAR(20) NOT NULL CHECK (decision IN ('approved', 'repudiated')),
    reason TEXT NOT NULL,
    decided_by UUID NOT NULL REFERENCES users(id),
    decided_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    fraud_flags_snapshot JSONB,
    orbit_colour_code VARCHAR(20),
    orbit_report_version INTEGER,
    is_escalated BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================================================
-- ORBIT REPORTS
-- =============================================================================

CREATE TABLE orbit_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id),
    version INTEGER NOT NULL DEFAULT 1,
    colour_code VARCHAR(20),
    summary TEXT,
    report_s3_key VARCHAR(1000) NOT NULL,
    documents_analysed JSONB DEFAULT '[]',
    metrics JSONB DEFAULT '{}',
    model_version VARCHAR(50),
    generated_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(case_id, version)
);

-- =============================================================================
-- PIPELINE RESULTS (versioned)
-- =============================================================================

CREATE TABLE pipeline_results (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id),
    pipeline_run_id UUID NOT NULL,
    stage VARCHAR(50) NOT NULL,
    version INTEGER NOT NULL DEFAULT 1,
    results JSONB NOT NULL,
    error JSONB,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(pipeline_run_id, stage, version)
);

CREATE INDEX idx_pipeline_results_case ON pipeline_results(case_id);

-- =============================================================================
-- CASE NOTES (follow-ups, comments)
-- =============================================================================

CREATE TABLE case_notes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id),
    author_id UUID NOT NULL REFERENCES users(id),
    note_type VARCHAR(30) NOT NULL CHECK (note_type IN ('phone_call', 'hospital_visit', 'comment', 'hold_reason', 'rejection_reason')),
    content TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_case_notes_case ON case_notes(case_id);

-- =============================================================================
-- DOCUMENT REQUESTS (to claimant/hospital)
-- =============================================================================

CREATE TABLE document_requests (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id),
    requested_by UUID NOT NULL REFERENCES users(id),
    recipient_type VARCHAR(20) NOT NULL CHECK (recipient_type IN ('claimant', 'hospital')),
    channel VARCHAR(10) NOT NULL CHECK (channel IN ('email', 'sms')),
    contact VARCHAR(300) NOT NULL,
    documents_needed TEXT NOT NULL,
    upload_token TEXT NOT NULL,
    token_expires_at TIMESTAMPTZ NOT NULL,
    documents_received BOOLEAN DEFAULT FALSE,
    received_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_document_requests_case ON document_requests(case_id);
CREATE INDEX idx_document_requests_token ON document_requests(upload_token);

-- =============================================================================
-- NOTIFICATIONS
-- =============================================================================

CREATE TABLE notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id),
    event_type notification_event_type NOT NULL,
    title VARCHAR(200) NOT NULL,
    message TEXT NOT NULL,
    case_id UUID REFERENCES cases(id),
    is_read BOOLEAN DEFAULT FALSE,
    read_at TIMESTAMPTZ,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_notifications_user_unread ON notifications(user_id, is_read) WHERE is_read = FALSE;
CREATE INDEX idx_notifications_user_created ON notifications(user_id, created_at DESC);

-- =============================================================================
-- AUDIT EVENTS (immutable log)
-- =============================================================================

CREATE TABLE audit_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID REFERENCES cases(id),
    event_type VARCHAR(50) NOT NULL,
    actor_id UUID,
    actor_type VARCHAR(20) NOT NULL CHECK (actor_type IN ('claims_user', 'investigator', 'admin', 'system', 'pipeline')),
    old_value JSONB,
    new_value JSONB,
    details TEXT,
    ip_address INET,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_audit_events_case ON audit_events(case_id);
CREATE INDEX idx_audit_events_created ON audit_events(created_at DESC);
CREATE INDEX idx_audit_events_type ON audit_events(event_type);

-- =============================================================================
-- FEEDBACK (quality loop for fraud model)
-- =============================================================================

CREATE TABLE feedback (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    case_id UUID NOT NULL REFERENCES cases(id) UNIQUE,
    fraud_flags_snapshot JSONB,
    orbit_colour_code VARCHAR(20),
    orbit_evidence_cited JSONB,
    human_decision VARCHAR(20) NOT NULL,
    decision_reason TEXT,
    summary_was_edited BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- =============================================================================
-- UPDATED_AT TRIGGER
-- =============================================================================

CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER cases_updated_at BEFORE UPDATE ON cases FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER users_updated_at BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tpas_updated_at BEFORE UPDATE ON tpas FOR EACH ROW EXECUTE FUNCTION update_updated_at();
