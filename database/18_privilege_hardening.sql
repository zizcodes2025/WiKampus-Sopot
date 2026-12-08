
-- ==========================================
-- WiKampus Sɔpɔt
-- 18: PRIVILEGE HARDENING
-- ==========================================
-- Order: run after 01–17 and BEFORE 19. Safe to re-run.
--
-- Live findings this script responds to:
-- * anon and authenticated hold broad table-level privileges on
--   public.profiles (including INSERT, UPDATE and DELETE). With the
--   "Users update own profile" policy, any signed-in user could change
--   their own role, for example to 'technician'.
-- * authenticated also holds separately granted column-level UPDATE
--   privileges on profiles (department, full_name, student_id).
--
-- What this script does:
-- 1. Revokes ALL table-level privileges from anon and authenticated on
--    the five application tables.
-- 2. Revokes every remaining column-level privilege those two roles
--    hold on the same tables, found from the catalog rather than a
--    hard-coded list. Table and column privileges are stored separately
--    (pg_class.relacl and pg_attribute.attacl), so both are cleared
--    explicitly.
-- 3. Grants back only the minimum privileges the app needs.
-- 4. Adds a trigger that stops app users from inserting profiles or
--    changing protected profile columns, regardless of grants.
--
-- What this script deliberately does NOT touch:
-- * postgres, service_role, supabase_auth_admin and other system roles.
-- * EXECUTE on functions. The workflow functions, notification triggers
--   and handle_new_user() are SECURITY DEFINER and run as their owner,
--   so removing table privileges from app roles does not affect them.
-- * RLS policies. Script 19 handles access for pending staff.
-- ==========================================

BEGIN;

-- ------------------------------------------
-- 1. Table-level privileges: remove everything from the app roles.
--    REVOKE ALL also covers TRUNCATE, REFERENCES, TRIGGER and, on
--    PostgreSQL 17, MAINTAIN.
-- ------------------------------------------
REVOKE ALL ON TABLE
    public.profiles,
    public.tickets,
    public.ticket_messages,
    public.appointments,
    public.notifications
FROM anon, authenticated;

-- ------------------------------------------
-- 2. Column-level privileges: remove any that remain.
--    Reads pg_attribute.attacl directly, so it finds every column grant
--    that exists on the live database, including ones not created by
--    these scripts. Values come from the system catalog, and identifiers
--    are quoted with %I.
-- ------------------------------------------
DO $$
DECLARE
    column_grant RECORD;
BEGIN
    FOR column_grant IN
        SELECT
            c.relname AS table_name,
            a.attname AS column_name,
            acl.privilege_type,
            r.rolname AS grantee
        FROM pg_catalog.pg_attribute AS a
        JOIN pg_catalog.pg_class AS c
            ON c.oid = a.attrelid
        JOIN pg_catalog.pg_namespace AS n
            ON n.oid = c.relnamespace
        CROSS JOIN LATERAL pg_catalog.aclexplode(a.attacl) AS acl
        JOIN pg_catalog.pg_roles AS r
            ON r.oid = acl.grantee
        WHERE n.nspname = 'public'
          AND c.relname IN (
              'profiles',
              'tickets',
              'ticket_messages',
              'appointments',
              'notifications'
          )
          AND a.attnum > 0
          AND NOT a.attisdropped
          AND r.rolname IN ('anon', 'authenticated')
    LOOP
        EXECUTE format(
            'REVOKE %s (%I) ON TABLE public.%I FROM %I',
            column_grant.privilege_type,
            column_grant.column_name,
            column_grant.table_name,
            column_grant.grantee
        );
    END LOOP;
END;
$$;

-- ------------------------------------------
-- 3. Minimum privileges for the app (authenticated only).
--    anon gets nothing: every policy is TO authenticated, and signed-out
--    users only use Supabase Auth, which needs no table access.
--    RLS policies still decide which rows each user can see or change.
-- ------------------------------------------

-- SELECT is required for RLS-filtered reads on all five tables.
GRANT SELECT ON TABLE
    public.profiles,
    public.tickets,
    public.ticket_messages,
    public.appointments,
    public.notifications
TO authenticated;

-- profiles: users may edit only these fields of their own row.
-- No INSERT or DELETE: handle_new_user() creates profiles at sign-up.
-- id, email, role, staff_approval_status and created_at stay
-- protected (see also the trigger in section 4).
GRANT UPDATE (full_name, student_id, department)
ON public.profiles TO authenticated;

-- tickets: requesters create tickets ("Users submit own tickets").
-- status, assigned_technician_id and resolution_notes are NOT granted;
-- they change only through assign_ticket_to_self(),
-- update_ticket_status() and request_ticket_reopen().
GRANT INSERT (user_id, title, description, category, priority)
ON public.tickets TO authenticated;

-- tickets: technicians may correct ticket details while triaging. The
-- "Technicians manage tickets" policy limits UPDATE to technicians.
GRANT UPDATE (title, description, category, priority, updated_at)
ON public.tickets TO authenticated;

-- ticket_messages: send messages. Policies limit who can send and
-- whether a message may be internal.
GRANT INSERT (ticket_id, sender_id, message, is_internal)
ON public.ticket_messages TO authenticated;

-- appointments: requesters book appointments. technician_id and status
-- are NOT granted; technician_appointment_decision() sets them.
GRANT INSERT (user_id, ticket_id, appointment_date, reason)
ON public.appointments TO authenticated;

-- appointments: NO direct UPDATE for app users. This matches the live
-- database, where authenticated has no UPDATE on appointments. Every
-- change goes through a SECURITY DEFINER function that enforces the
-- rules: technician_appointment_decision(), reschedule_appointment(),
-- complete_appointment() (which also records notes) and
-- cancel_appointment().

-- notifications: users mark their own notifications as read.
-- No INSERT: notifications come from SECURITY DEFINER triggers.
GRANT UPDATE (read_at)
ON public.notifications TO authenticated;

-- ------------------------------------------
-- 4. Protected profile columns (defence in depth).
--    Not SECURITY DEFINER, so current_user is the role making the
--    change. App requests through the Data API run as 'authenticated'
--    (or 'anon'). These are blocked from:
--      * inserting profiles at all
--      * changing any column outside the editable list
--    The editable list is an allowlist, so columns added later are
--    protected automatically. SQL-editor sessions (postgres),
--    service_role and SECURITY DEFINER functions such as
--    handle_new_user() run as other roles and are not blocked.
--    EXECUTE is left at its default: a trigger function cannot be
--    called directly, and revoking it adds no protection.
-- ------------------------------------------
CREATE OR REPLACE FUNCTION public.protect_profile_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE
    editable_columns CONSTANT TEXT[] :=
        ARRAY['full_name', 'student_id', 'department', 'updated_at'];
BEGIN
    IF current_user NOT IN ('anon', 'authenticated') THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'INSERT' THEN
        RAISE EXCEPTION
            'Profiles are created automatically at registration.'
            USING ERRCODE = '42501';
    END IF;

    IF (pg_catalog.to_jsonb(NEW) - editable_columns)
       IS DISTINCT FROM
       (pg_catalog.to_jsonb(OLD) - editable_columns)
    THEN
        RAISE EXCEPTION
            'You are not allowed to change protected profile fields.'
            USING ERRCODE = '42501';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS protect_profile_columns_trigger
ON public.profiles;

CREATE TRIGGER protect_profile_columns_trigger
BEFORE INSERT OR UPDATE ON public.profiles
FOR EACH ROW
EXECUTE FUNCTION public.protect_profile_columns();

-- ------------------------------------------
-- 5. Make sure RLS is on (no-op if already enabled).
-- ------------------------------------------
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tickets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ticket_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

COMMIT;

-- ==========================================
-- READ-ONLY VERIFICATION (run separately, after the script)
-- ==========================================
-- Expected: authenticated has only SELECT; anon has nothing.
--
-- SELECT table_name, grantee, privilege_type
-- FROM information_schema.role_table_grants
-- WHERE table_schema = 'public'
--   AND table_name IN ('profiles', 'tickets', 'ticket_messages',
--                      'appointments', 'notifications')
--   AND grantee IN ('anon', 'authenticated')
-- ORDER BY 1, 2, 3;
--
-- Expected column grants (authenticated only):
--   profiles        UPDATE  full_name, student_id, department
--   tickets         INSERT  user_id, title, description, category, priority
--   tickets         UPDATE  title, description, category, priority, updated_at
--   ticket_messages INSERT  ticket_id, sender_id, message, is_internal
--   appointments    INSERT  user_id, ticket_id, appointment_date, reason
--   notifications   UPDATE  read_at
--   (no UPDATE on appointments)
--
-- SELECT c.relname, a.attname, acl.privilege_type, r.rolname
-- FROM pg_attribute a
-- JOIN pg_class c ON c.oid = a.attrelid
-- JOIN pg_namespace n ON n.oid = c.relnamespace
-- CROSS JOIN LATERAL aclexplode(a.attacl) acl
-- JOIN pg_roles r ON r.oid = acl.grantee
-- WHERE n.nspname = 'public'
--   AND r.rolname IN ('anon', 'authenticated')
-- ORDER BY 1, 3, 2;
--
-- ==========================================
-- ROLLBACK NOTES
-- ==========================================
-- * Before running, save the output of both queries above as a record
--   of the previous grants.
-- * To undo the trigger:
--     DROP TRIGGER IF EXISTS protect_profile_columns_trigger
--       ON public.profiles;
--     DROP FUNCTION IF EXISTS public.protect_profile_columns();
-- * Do NOT restore table-level INSERT, UPDATE or DELETE on profiles
--   for anon or authenticated. That reopens self-promotion to
--   technician.
-- * Removed privileges that are genuinely needed can be re-granted
--   individually at column level.
