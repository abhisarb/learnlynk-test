-- LearnLynk Technical Test - Section 1: Supabase Schema
-- Tables: leads, applications, tasks
-- All tables include: id, tenant_id, created_at, updated_at

-- ============================================
-- 1. LEADS TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS leads (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL,
    owner_id UUID NOT NULL,
    stage VARCHAR(50) NOT NULL,
    name VARCHAR(255) NOT NULL,
    email VARCHAR(255),
    phone VARCHAR(50),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Indexes for common queries on leads
CREATE INDEX idx_leads_owner_id ON leads(owner_id);
CREATE INDEX idx_leads_stage ON leads(stage);
CREATE INDEX idx_leads_created_at ON leads(created_at DESC);
CREATE INDEX idx_leads_tenant_id ON leads(tenant_id);
-- Composite index for filtering by owner and stage together
CREATE INDEX idx_leads_owner_stage ON leads(owner_id, stage);

-- ============================================
-- 2. APPLICATIONS TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS applications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL,
    lead_id UUID NOT NULL,
    status VARCHAR(50) NOT NULL,
    program VARCHAR(255),
    application_date DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    
    -- Foreign key constraint
    CONSTRAINT fk_applications_lead
        FOREIGN KEY (lead_id)
        REFERENCES leads(id)
        ON DELETE CASCADE
);

-- Indexes for common queries on applications
CREATE INDEX idx_applications_lead_id ON applications(lead_id);
CREATE INDEX idx_applications_tenant_id ON applications(tenant_id);
CREATE INDEX idx_applications_status ON applications(status);

-- ============================================
-- 3. TASKS TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS tasks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL,
    related_id UUID NOT NULL,
    type VARCHAR(20) NOT NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    status VARCHAR(50) NOT NULL DEFAULT 'pending',
    due_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    
    -- Foreign key constraint
    CONSTRAINT fk_tasks_application
        FOREIGN KEY (related_id)
        REFERENCES applications(id)
        ON DELETE CASCADE,
    
    -- Check constraint: task type must be one of the allowed values
    CONSTRAINT chk_task_type
        CHECK (type IN ('call', 'email', 'review')),
    
    -- Check constraint: due_at must be >= created_at
    CONSTRAINT chk_due_at_after_created
        CHECK (due_at >= created_at)
);

-- Indexes for common queries on tasks
CREATE INDEX idx_tasks_related_id ON tasks(related_id);
CREATE INDEX idx_tasks_tenant_id ON tasks(tenant_id);
CREATE INDEX idx_tasks_status ON tasks(status);
-- Index for fetching tasks due today (optimized for date range queries)
CREATE INDEX idx_tasks_due_at ON tasks(due_at);
-- Composite index for filtering tasks due today by status
CREATE INDEX idx_tasks_due_status ON tasks(due_at, status);

-- ============================================
-- TRIGGERS FOR UPDATED_AT
-- ============================================
-- Function to automatically update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger for leads table
CREATE TRIGGER update_leads_updated_at
    BEFORE UPDATE ON leads
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Trigger for applications table
CREATE TRIGGER update_applications_updated_at
    BEFORE UPDATE ON applications
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Trigger for tasks table
CREATE TRIGGER update_tasks_updated_at
    BEFORE UPDATE ON tasks
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ============================================
-- COMMENTS FOR DOCUMENTATION
-- ============================================
COMMENT ON TABLE leads IS 'Stores lead information for potential students';
COMMENT ON TABLE applications IS 'Stores application records linked to leads';
COMMENT ON TABLE tasks IS 'Stores tasks related to applications (calls, emails, reviews)';

COMMENT ON CONSTRAINT chk_task_type ON tasks IS 'Ensures task type is one of: call, email, review';
COMMENT ON CONSTRAINT chk_due_at_after_created ON tasks IS 'Ensures due date is not before creation date';
