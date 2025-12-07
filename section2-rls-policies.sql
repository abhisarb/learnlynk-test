-- LearnLynk Technical Test - Section 2: RLS & Policies
-- Row Level Security policies for leads table

-- ============================================
-- ENABLE RLS ON LEADS TABLE
-- ============================================
ALTER TABLE leads ENABLE ROW LEVEL SECURITY;

-- ============================================
-- HELPER FUNCTION: Check if user is in a team
-- ============================================
CREATE OR REPLACE FUNCTION is_user_in_team(user_uuid UUID, team_uuid UUID)
RETURNS BOOLEAN AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 
        FROM user_teams 
        WHERE user_id = user_uuid 
        AND team_id = team_uuid
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- HELPER FUNCTION: Get user role from JWT
-- ============================================
CREATE OR REPLACE FUNCTION get_user_role()
RETURNS TEXT AS $$
BEGIN
    RETURN COALESCE(
        auth.jwt() ->> 'role',
        'counselor'  -- default to counselor if role not found
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- SELECT POLICY FOR LEADS
-- ============================================
-- Policy: Counselors can read leads assigned to them or their team
-- Admins can read all leads
CREATE POLICY leads_select_policy ON leads
    FOR SELECT
    USING (
        -- Admin can see all leads
        get_user_role() = 'admin'
        OR
        -- Counselor can see leads assigned to them
        owner_id = auth.uid()
        OR
        -- Counselor can see leads assigned to their team members
        EXISTS (
            SELECT 1
            FROM user_teams ut1
            INNER JOIN user_teams ut2 ON ut1.team_id = ut2.team_id
            WHERE ut1.user_id = auth.uid()  -- Current user's teams
            AND ut2.user_id = leads.owner_id  -- Lead owner's teams
        )
    );

-- ============================================
-- INSERT POLICY FOR LEADS
-- ============================================
-- Policy: Counselors can only insert leads assigned to themselves
-- Admins can insert leads assigned to anyone
CREATE POLICY leads_insert_policy ON leads
    FOR INSERT
    WITH CHECK (
        -- Admin can insert any lead
        get_user_role() = 'admin'
        OR
        -- Counselor can only insert leads assigned to themselves
        (
            get_user_role() = 'counselor'
            AND owner_id = auth.uid()
        )
    );

-- ============================================
-- UPDATE POLICY FOR LEADS (Bonus)
-- ============================================
-- Policy: Users can update leads they can read
CREATE POLICY leads_update_policy ON leads
    FOR UPDATE
    USING (
        -- Same logic as SELECT policy
        get_user_role() = 'admin'
        OR
        owner_id = auth.uid()
        OR
        EXISTS (
            SELECT 1
            FROM user_teams ut1
            INNER JOIN user_teams ut2 ON ut1.team_id = ut2.team_id
            WHERE ut1.user_id = auth.uid()
            AND ut2.user_id = leads.owner_id
        )
    )
    WITH CHECK (
        -- Admin can update to any owner
        get_user_role() = 'admin'
        OR
        -- Counselor can only update if they remain the owner or assign to team member
        (
            get_user_role() = 'counselor'
            AND (
                owner_id = auth.uid()
                OR
                EXISTS (
                    SELECT 1
                    FROM user_teams ut1
                    INNER JOIN user_teams ut2 ON ut1.team_id = ut2.team_id
                    WHERE ut1.user_id = auth.uid()
                    AND ut2.user_id = leads.owner_id
                )
            )
        )
    );

-- ============================================
-- DELETE POLICY FOR LEADS (Bonus)
-- ============================================
-- Policy: Only admins can delete leads
CREATE POLICY leads_delete_policy ON leads
    FOR DELETE
    USING (
        get_user_role() = 'admin'
    );

-- ============================================
-- COMMENTS FOR DOCUMENTATION
-- ============================================
COMMENT ON POLICY leads_select_policy ON leads IS 
'Allows admins to read all leads. Counselors can read leads assigned to them or their team members.';

COMMENT ON POLICY leads_insert_policy ON leads IS 
'Allows admins to insert any lead. Counselors can only insert leads assigned to themselves.';

COMMENT ON POLICY leads_update_policy ON leads IS 
'Allows admins to update any lead. Counselors can update leads they can read, but can only assign to themselves or team members.';

COMMENT ON POLICY leads_delete_policy ON leads IS 
'Only admins can delete leads.';
