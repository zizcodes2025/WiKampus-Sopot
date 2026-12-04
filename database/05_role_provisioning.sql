
-- ==========================================
-- WiKampus Sɔpɔt
-- CONTROLLED ROLE PROVISIONING
-- ==========================================

CREATE OR REPLACE FUNCTION public.set_user_role(
    target_user_id UUID,
    new_role TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
    IF new_role NOT IN ('student', 'staff', 'technician') THEN
        RAISE EXCEPTION 'Invalid user role';
    END IF;

    UPDATE public.profiles
    SET
        role = new_role,
        updated_at = NOW()
    WHERE id = target_user_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'User profile not found';
    END IF;
END;
$$;

-- No application user can execute this function.
REVOKE ALL ON FUNCTION public.set_user_role(UUID, TEXT)
FROM PUBLIC, anon, authenticated;
