
-- ==========================================
-- WiKampus Sɔpɔt
-- 19: STAFF REGISTRATION APPROVAL
-- ==========================================
-- Order: run AFTER 18_privilege_hardening.sql. Safe to re-run.
--
-- Written for the verified live schema:
-- * public.profiles.staff_approval_status already exists as TEXT
--   NOT NULL, with profiles_staff_approval_status_check allowing
--   'not_applicable', 'pending', 'approved' and 'rejected'.
--   This script reuses that column and constraint. It adds no column.
-- * profiles_role_check allows 'student', 'staff' and 'technician'.
--   This script replaces it to also allow 'pending_staff'.
-- * The live handle_new_user() creates every user as 'student' and
--   sets staff_approval_status to 'pending' for staff sign-ups.
--
-- Resulting model:
--   Student sign-up    -> role 'student',       status 'not_applicable'
--   Staff sign-up      -> role 'pending_staff', status 'pending'
--   Admin approves     -> role 'staff',         status 'approved'
--   Admin rejects      -> role 'pending_staff', status 'rejected'
--   Sign-up can never produce 'staff' or 'technician'.
--
-- Access for pending_staff (pending or rejected), enforced by the
-- database rather than the app:
--   * may sign in and read their own profile
--   * no rows from tickets, ticket_messages, appointments or
--     notifications (read or write), even rows they owned while their
--     account was a student
--   * may not edit their profile
--   * may not use the requester or technician workflow functions
--
-- The script stops (and changes nothing) if the live schema does not
-- match these expectations. See section 0.
-- ==========================================

BEGIN;

-- ------------------------------------------
-- 0. Preconditions. Fail closed instead of guessing.
-- ------------------------------------------
DO $$
DECLARE
    status_type TEXT;
    status_nullable TEXT;
    status_check TEXT;
    other_role_checks TEXT;
    unexpected_roles TEXT;
BEGIN
    SELECT data_type, is_nullable
    INTO status_type, status_nullable
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'profiles'
      AND column_name = 'staff_approval_status';

    IF status_type IS NULL THEN
        RAISE EXCEPTION
            'public.profiles.staff_approval_status is missing. '
            'This script expects the existing live column. Aborting.';
    END IF;

    IF status_type <> 'text' OR status_nullable <> 'NO' THEN
        RAISE EXCEPTION
            'public.profiles.staff_approval_status must be TEXT NOT NULL '
            '(found %, nullable = %). Aborting.',
            status_type, status_nullable;
    END IF;

    SELECT pg_catalog.pg_get_constraintdef(oid)
    INTO status_check
    FROM pg_catalog.pg_constraint
    WHERE conrelid = 'public.profiles'::regclass
      AND conname = 'profiles_staff_approval_status_check';

    IF status_check IS NULL
       OR status_check NOT LIKE '%''not_applicable''%'
       OR status_check NOT LIKE '%''pending''%'
       OR status_check NOT LIKE '%''approved''%'
       OR status_check NOT LIKE '%''rejected''%'
    THEN
        RAISE EXCEPTION
            'profiles_staff_approval_status_check is missing or does not '
            'allow not_applicable, pending, approved and rejected '
            '(found: %). Aborting.',
            COALESCE(status_check, 'none');
    END IF;

    -- Any other CHECK constraint on the role column would still reject
    -- 'pending_staff' after the replacement below. Stop instead of
    -- silently leaving it in place.
    SELECT string_agg(con.conname, ', ')
    INTO other_role_checks
    FROM pg_catalog.pg_constraint AS con
    WHERE con.conrelid = 'public.profiles'::regclass
      AND con.contype = 'c'
      AND con.conname NOT IN (
          'profiles_role_check',
          'profiles_pending_staff_status_check'
      )
      AND con.conkey @> ARRAY[(
          SELECT attnum
          FROM pg_catalog.pg_attribute
          WHERE attrelid = 'public.profiles'::regclass
            AND attname = 'role'
      )];

    IF other_role_checks IS NOT NULL THEN
        RAISE EXCEPTION
            'Unexpected CHECK constraint(s) on profiles.role: %. '
            'Review them before running this script. Aborting.',
            other_role_checks;
    END IF;

    SELECT string_agg(DISTINCT role, ', ')
    INTO unexpected_roles
    FROM public.profiles
    WHERE role NOT IN ('student', 'staff', 'technician', 'pending_staff');

    IF unexpected_roles IS NOT NULL THEN
        RAISE EXCEPTION
            'Profiles contain unexpected role value(s): %. Aborting.',
            unexpected_roles;
    END IF;
END;
$$;

-- ------------------------------------------
-- 1. Role constraint: add 'pending_staff'.
--    Uses the verified live name profiles_role_check. Section 0 has
--    already confirmed no other CHECK constraint covers role.
-- ------------------------------------------
ALTER TABLE public.profiles
DROP CONSTRAINT IF EXISTS profiles_role_check;

ALTER TABLE public.profiles
ADD CONSTRAINT profiles_role_check
CHECK (role IN ('student', 'staff', 'pending_staff', 'technician'));

-- ------------------------------------------
-- 2. Move existing staff applicants out of the student role.
--    The live handle_new_user() created staff applicants as
--    role 'student' with status 'pending'. Those accounts currently
--    have full student access. This moves them to 'pending_staff' so
--    the approval process covers them. 'rejected' applicants are moved
--    too, so rejection stays enforced.
--
--    Expected on the live database when this was written: 0 profiles
--    (five profiles, all 'not_applicable').
--
--    Pre-migration diagnostic (read-only; run separately BEFORE this
--    script, because the SQL editor may not display NOTICE messages):
--
--      SELECT id,
--             role,
--             staff_approval_status,
--             student_id IS NOT NULL AS has_student_id,
--             created_at
--      FROM public.profiles
--      WHERE role = 'student'
--        AND staff_approval_status IN ('pending', 'rejected')
--      ORDER BY created_at, id;
--
--    What this block does:
--    a. Locks and lists each matching profile in NOTICE messages
--       (profile ID and status only; no names or emails in the log),
--       then reports the total.
--    b. Aborts the whole script if any matching profile has a student
--       ID. A student ID means the account may be a genuine student
--       rather than a staff applicant, so a person must review it.
--    c. Changes ONLY the role column of the matching profiles. Every
--       other column (including updated_at) and every related ticket,
--       message, appointment and notification is left untouched.
--       Those records become hidden by the policies in section 6
--       until the account is approved.
--    d. Aborts the whole script if the number of rows changed does not
--       match the number found, if any matching profile remains, or
--       if the pending_staff total does not add up.
--    e. Reports the counts after conversion, and reports (without
--       changing) other unusual role and status combinations.
--    Any abort rolls back the entire script, because it runs in one
--    transaction.
-- ------------------------------------------
DO $$
DECLARE
    candidate RECORD;
    candidate_count INTEGER := 0;
    with_student_id_count INTEGER := 0;
    converted_count INTEGER;
    remaining_count INTEGER;
    pending_staff_before INTEGER;
    pending_staff_after INTEGER;
    unusual_count INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO pending_staff_before
    FROM public.profiles
    WHERE role = 'pending_staff';

    -- a. Pre-migration diagnostic. FOR UPDATE locks the rows so they
    --    cannot change between this check and the conversion.
    FOR candidate IN
        SELECT id, staff_approval_status, student_id
        FROM public.profiles
        WHERE role = 'student'
          AND staff_approval_status IN ('pending', 'rejected')
        ORDER BY created_at, id
        FOR UPDATE
    LOOP
        candidate_count := candidate_count + 1;

        IF candidate.student_id IS NOT NULL THEN
            with_student_id_count := with_student_id_count + 1;
        END IF;

        RAISE NOTICE
            'Pre-migration: profile % | role student | status % | student ID %',
            candidate.id,
            candidate.staff_approval_status,
            CASE WHEN candidate.student_id IS NULL
                 THEN 'absent' ELSE 'PRESENT' END;
    END LOOP;

    RAISE NOTICE
        'Pre-migration: % profile(s) with role student and status pending or rejected '
        '(expected 0 when this script was written). Existing pending_staff profiles: %.',
        candidate_count, pending_staff_before;

    -- b. Unexpected data: stop before changing anything.
    IF with_student_id_count > 0 THEN
        RAISE EXCEPTION
            '% matching profile(s) have a student ID and may be genuine '
            'students, not staff applicants. Review them before running '
            'this script. No changes were made.',
            with_student_id_count;
    END IF;

    -- c. Conversion: only the role column changes.
    UPDATE public.profiles
    SET role = 'pending_staff'
    WHERE role = 'student'
      AND staff_approval_status IN ('pending', 'rejected');

    GET DIAGNOSTICS converted_count = ROW_COUNT;

    -- d. Verification.
    SELECT COUNT(*)
    INTO remaining_count
    FROM public.profiles
    WHERE role = 'student'
      AND staff_approval_status IN ('pending', 'rejected');

    SELECT COUNT(*)
    INTO pending_staff_after
    FROM public.profiles
    WHERE role = 'pending_staff';

    IF converted_count <> candidate_count
       OR remaining_count <> 0
       OR pending_staff_after <> pending_staff_before + converted_count
    THEN
        RAISE EXCEPTION
            'Conversion check failed: found %, converted %, still '
            'matching %, pending_staff before %, after %. No changes '
            'were made.',
            candidate_count, converted_count, remaining_count,
            pending_staff_before, pending_staff_after;
    END IF;

    -- e. Post-conversion report.
    RAISE NOTICE
        'Post-migration: converted % profile(s) to pending_staff. '
        'pending_staff profiles now % (was %). Matching student profiles remaining: %.',
        converted_count, pending_staff_after, pending_staff_before,
        remaining_count;

    SELECT COUNT(*)
    INTO unusual_count
    FROM public.profiles
    WHERE (role = 'student' AND staff_approval_status = 'approved')
       OR (role IN ('staff', 'technician')
           AND staff_approval_status IN ('pending', 'rejected'));

    IF unusual_count > 0 THEN
        RAISE NOTICE
            '% profile(s) have an unusual role and status combination '
            '(student with approved, or staff/technician with pending or '
            'rejected). They were not changed; review them manually.',
            unusual_count;
    END IF;
END;
$$;

-- ------------------------------------------
-- 3. Consistency: a pending_staff account is always pending or
--    rejected. Only the new role is constrained, so existing rows
--    cannot fail this check.
-- ------------------------------------------
ALTER TABLE public.profiles
DROP CONSTRAINT IF EXISTS profiles_pending_staff_status_check;

ALTER TABLE public.profiles
ADD CONSTRAINT profiles_pending_staff_status_check
CHECK (
    role <> 'pending_staff'
    OR staff_approval_status IN ('pending', 'rejected')
);

-- ------------------------------------------
-- 4. Profile creation on sign-up.
--    Keeps the live function's secure structure: SECURITY DEFINER with
--    an empty search_path and fully qualified names.
--    account_type comes from the client, so it can only LOWER access:
--    'staff' becomes 'pending_staff', and anything else (including
--    'technician') becomes 'student'.
--    A duplicate student ID violates profiles_student_id_key and fails
--    the sign-up, so one person cannot claim another's student ID.
-- ------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    is_staff_request BOOLEAN :=
        LOWER(TRIM(COALESCE(NEW.raw_user_meta_data ->> 'account_type', '')))
        = 'staff';
BEGIN
    INSERT INTO public.profiles (
        id,
        full_name,
        email,
        role,
        student_id,
        department,
        staff_approval_status
    )
    VALUES (
        NEW.id,
        COALESCE(
            NULLIF(TRIM(NEW.raw_user_meta_data ->> 'full_name'), ''),
            SPLIT_PART(COALESCE(NEW.email, 'New User'), '@', 1)
        ),
        COALESCE(NEW.email, ''),
        CASE WHEN is_staff_request THEN 'pending_staff' ELSE 'student' END,
        CASE
            WHEN is_staff_request THEN NULL
            ELSE NULLIF(TRIM(NEW.raw_user_meta_data ->> 'student_id'), '')
        END,
        CASE
            WHEN is_staff_request
                THEN NULLIF(TRIM(NEW.raw_user_meta_data ->> 'department'), '')
            ELSE NULL
        END,
        CASE WHEN is_staff_request THEN 'pending' ELSE 'not_applicable' END
    )
    ON CONFLICT (id) DO NOTHING;

    RETURN NEW;
END;
$$;

-- Only the auth trigger may run this, never an app user.
REVOKE EXECUTE ON FUNCTION public.handle_new_user()
FROM PUBLIC, anon, authenticated;

-- ------------------------------------------
-- 5. Active-account helper for RLS.
--    True only for 'student', 'staff' and 'technician'. False for
--    'pending_staff', for any future role, and when no profile exists.
--    SECURITY DEFINER so it can read the caller's role without being
--    affected by profiles RLS (same pattern as is_technician()).
--    authenticated needs EXECUTE because RLS policies call it as the
--    querying user. It only reveals a yes or no about the caller.
-- ------------------------------------------
CREATE OR REPLACE FUNCTION public.has_active_access()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id = (SELECT auth.uid())
          AND role IN ('student', 'staff', 'technician')
    );
$$;

REVOKE ALL ON FUNCTION public.has_active_access() FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.has_active_access() TO authenticated;

-- ------------------------------------------
-- 6. RLS: restrictive "active accounts only" policies.
--    PostgreSQL combines permissive policies with OR and restrictive
--    policies with AND. Adding one RESTRICTIVE policy per table blocks
--    pending_staff no matter which permissive policies exist, including
--    ownership-based ones such as "user_id = auth.uid()". The existing
--    permissive policies stay unchanged, so students, approved staff
--    and technicians keep exactly the access they have today.
--    FOR ALL with USING and WITH CHECK covers SELECT, INSERT, UPDATE
--    and DELETE.
--    The function call is wrapped in (SELECT ...) so it runs once per
--    statement, not once per row.
-- ------------------------------------------
DROP POLICY IF EXISTS "Active accounts only" ON public.tickets;
CREATE POLICY "Active accounts only"
ON public.tickets
AS RESTRICTIVE
FOR ALL TO authenticated
USING ((SELECT public.has_active_access()))
WITH CHECK ((SELECT public.has_active_access()));

DROP POLICY IF EXISTS "Active accounts only" ON public.ticket_messages;
CREATE POLICY "Active accounts only"
ON public.ticket_messages
AS RESTRICTIVE
FOR ALL TO authenticated
USING ((SELECT public.has_active_access()))
WITH CHECK ((SELECT public.has_active_access()));

DROP POLICY IF EXISTS "Active accounts only" ON public.appointments;
CREATE POLICY "Active accounts only"
ON public.appointments
AS RESTRICTIVE
FOR ALL TO authenticated
USING ((SELECT public.has_active_access()))
WITH CHECK ((SELECT public.has_active_access()));

DROP POLICY IF EXISTS "Active accounts only" ON public.notifications;
CREATE POLICY "Active accounts only"
ON public.notifications
AS RESTRICTIVE
FOR ALL TO authenticated
USING ((SELECT public.has_active_access()))
WITH CHECK ((SELECT public.has_active_access()));

-- profiles: pending staff must still READ their own profile (the app
-- needs it to show the pending screen), so only UPDATE is restricted.
-- INSERT and DELETE have no permissive policy and no grant, so they
-- are already denied.
DROP POLICY IF EXISTS "Active accounts only (update)" ON public.profiles;
CREATE POLICY "Active accounts only (update)"
ON public.profiles
AS RESTRICTIVE
FOR UPDATE TO authenticated
USING ((SELECT public.has_active_access()))
WITH CHECK ((SELECT public.has_active_access()));

-- ------------------------------------------
-- 7. Requester workflow functions.
--    These SECURITY DEFINER functions bypass RLS and checked ownership
--    only, so a pending_staff account that still owns tickets or
--    appointments (from before section 2) could call them. They are
--    re-created with an active-requester check. Everything else is
--    unchanged from scripts 17 and 08.
--    Technician functions (11, 12, 13, 16) already require
--    role = 'technician' and need no change.
-- ------------------------------------------
CREATE OR REPLACE FUNCTION public.request_ticket_reopen(
    target_ticket_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id = auth.uid()
          AND role IN ('student', 'staff')
    ) THEN
        RAISE EXCEPTION 'Your account cannot reopen tickets.'
            USING ERRCODE = '42501';
    END IF;

    UPDATE public.tickets
    SET
        status = 'reopen_requested',
        assigned_technician_id = NULL,
        updated_at = NOW()
    WHERE
        id = target_ticket_id
        AND user_id = auth.uid()
        AND status = 'resolved';

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Ticket cannot be reopened. It may not belong to you or may not be resolved.';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.request_ticket_reopen(UUID)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.request_ticket_reopen(UUID)
TO authenticated;

CREATE OR REPLACE FUNCTION public.cancel_appointment(
    target_appointment_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id = auth.uid()
          AND role IN ('student', 'staff')
    ) THEN
        RAISE EXCEPTION 'Your account cannot cancel appointments.'
            USING ERRCODE = '42501';
    END IF;

    UPDATE public.appointments
    SET
        status = 'cancelled',
        updated_at = NOW()
    WHERE
        id = target_appointment_id
        AND user_id = auth.uid()
        AND status IN ('pending', 'confirmed')
        AND appointment_date > NOW();

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Appointment cannot be cancelled. It may not belong to you, may already have started, or may no longer be cancellable.';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.cancel_appointment(UUID)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.cancel_appointment(UUID)
TO authenticated;

-- ------------------------------------------
-- 8. Administrator review of a staff registration.
--    SECURITY INVOKER: it runs with the caller's own privileges.
--    EXECUTE is revoked from PUBLIC, anon and authenticated, so app
--    users cannot call it through the API. Even if they could, they
--    lack UPDATE on role and staff_approval_status, and the trigger
--    from script 18 would block the change.
--    Trusted use: the Supabase SQL editor (postgres), or a server-side
--    process using the service role. The service-role key must never
--    be placed in the Flutter app.
--      SELECT public.review_staff_registration('<user uuid>', TRUE);   -- approve
--      SELECT public.review_staff_registration('<user uuid>', FALSE);  -- reject
-- ------------------------------------------
CREATE OR REPLACE FUNCTION public.review_staff_registration(
    target_user_id UUID,
    approve BOOLEAN
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
    IF approve IS NULL THEN
        RAISE EXCEPTION 'Approval decision is required.';
    END IF;

    UPDATE public.profiles
    SET
        role = CASE WHEN approve THEN 'staff' ELSE 'pending_staff' END,
        staff_approval_status =
            CASE WHEN approve THEN 'approved' ELSE 'rejected' END,
        updated_at = NOW()
    WHERE id = target_user_id
      AND role = 'pending_staff';

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'No pending or rejected staff registration found for this user.';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.review_staff_registration(UUID, BOOLEAN)
FROM PUBLIC, anon, authenticated;

COMMIT;

-- ==========================================
-- READ-ONLY VERIFICATION (run separately, after the script)
-- ==========================================
-- Role and approval combinations:
--
-- SELECT role, staff_approval_status, COUNT(*)
-- FROM public.profiles
-- GROUP BY 1, 2
-- ORDER BY 1, 2;
--
-- Staff registrations awaiting review:
--
-- SELECT id, full_name, email, department, staff_approval_status, created_at
-- FROM public.profiles
-- WHERE role = 'pending_staff'
-- ORDER BY created_at;
--
-- All policies on the five tables (expect one RESTRICTIVE
-- "Active accounts only" policy on each, plus the existing ones):
--
-- SELECT tablename, policyname, permissive, cmd, roles
-- FROM pg_policies
-- WHERE schemaname = 'public'
-- ORDER BY tablename, policyname;
--
-- ==========================================
-- ROLLBACK NOTES
-- ==========================================
-- * Before running, save:
--     SELECT pg_get_functiondef('public.handle_new_user'::regproc);
--     SELECT id, role, staff_approval_status FROM public.profiles
--     WHERE staff_approval_status IN ('pending', 'rejected');
-- * To undo:
--     1. Restore the saved handle_new_user() definition.
--     2. Move pending_staff rows back (role = 'student') using the
--        saved list; their staff_approval_status is unchanged.
--     3. DROP CONSTRAINT profiles_pending_staff_status_check, then
--        restore profiles_role_check to ('student', 'staff',
--        'technician').
--     4. DROP the "Active accounts only" policies and
--        public.has_active_access().
--     5. Re-create request_ticket_reopen() and cancel_appointment()
--        from scripts 17 and 08.
--     6. DROP FUNCTION public.review_staff_registration(UUID, BOOLEAN).
-- * Never drop staff_approval_status or its check constraint. They
--   existed before this script.
