-- Helper tables for RLS policies (Section 2)
-- These tables are referenced in the RLS policies but need to be created

-- ============================================
-- USER TEAMS TABLE
-- ============================================
-- Junction table for many-to-many relationship between users and teams
CREATE TABLE IF NOT EXISTS user_teams (
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    team_id UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    
    PRIMARY KEY (user_id, team_id)
);

-- Index for team lookups
CREATE INDEX idx_user_teams_team_id ON user_teams(team_id);
CREATE INDEX idx_user_teams_user_id ON user_teams(user_id);

-- ============================================
-- TEAMS TABLE
-- ============================================
-- Basic teams table
CREATE TABLE IF NOT EXISTS teams (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(255) NOT NULL,
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Trigger for teams updated_at
CREATE TRIGGER update_teams_updated_at
    BEFORE UPDATE ON teams
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ============================================
-- COMMENTS
-- ============================================
COMMENT ON TABLE user_teams IS 'Junction table linking users to teams for RLS policies';
COMMENT ON TABLE teams IS 'Teams table for organizing users';
