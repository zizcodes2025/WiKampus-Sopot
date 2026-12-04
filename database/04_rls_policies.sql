
-- ==========================================
-- WiKampus Sɔpɔt: ROW LEVEL SECURITY
-- ==========================================

-- Give authenticated users the required table access.
GRANT USAGE ON SCHEMA public TO authenticated;

GRANT SELECT ON
    public.profiles,
    public.tickets,
    public.ticket_messages,
    public.appointments,
    public.notifications
TO authenticated;

-- PROFILE PERMISSIONS
-- Users can view their own profile.
CREATE POLICY "Users view own profile"
ON public.profiles
FOR SELECT TO authenticated
USING (id = (SELECT auth.uid()));

-- Technicians can view all profiles for support management.
CREATE POLICY "Technicians view all profiles"
ON public.profiles
FOR SELECT TO authenticated
USING ((SELECT public.is_technician()));

-- Users can update their own permitted profile fields.
CREATE POLICY "Users update own profile"
ON public.profiles
FOR UPDATE TO authenticated
USING (id = (SELECT auth.uid()))
WITH CHECK (id = (SELECT auth.uid()));

GRANT UPDATE (full_name, student_id, department)
ON public.profiles TO authenticated;


-- TICKET PERMISSIONS
CREATE POLICY "Users submit own tickets"
ON public.tickets
FOR INSERT TO authenticated
WITH CHECK (
    user_id = (SELECT auth.uid())
    AND EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = (SELECT auth.uid())
          AND p.role IN ('student', 'staff')
    )
);

CREATE POLICY "Users and technicians view tickets"
ON public.tickets
FOR SELECT TO authenticated
USING (
    user_id = (SELECT auth.uid())
    OR (SELECT public.is_technician())
);

CREATE POLICY "Technicians manage tickets"
ON public.tickets
FOR UPDATE TO authenticated
USING ((SELECT public.is_technician()))
WITH CHECK ((SELECT public.is_technician()));

GRANT INSERT (
    user_id, title, description, category, priority
) ON public.tickets TO authenticated;

GRANT UPDATE (
    assigned_technician_id,
    title,
    description,
    category,
    priority,
    status,
    resolution_notes,
    updated_at
) ON public.tickets TO authenticated;


-- TICKET MESSAGE PERMISSIONS
CREATE POLICY "Users and technicians view permitted messages"
ON public.ticket_messages
FOR SELECT TO authenticated
USING (
    (
        NOT is_internal
        AND EXISTS (
            SELECT 1
            FROM public.tickets t
            WHERE t.id = ticket_id
              AND t.user_id = (SELECT auth.uid())
        )
    )
    OR (SELECT public.is_technician())
);

CREATE POLICY "Users and technicians send messages"
ON public.ticket_messages
FOR INSERT TO authenticated
WITH CHECK (
    sender_id = (SELECT auth.uid())
    AND (
        (SELECT public.is_technician())
        OR (
            NOT is_internal
            AND EXISTS (
                SELECT 1
                FROM public.tickets t
                WHERE t.id = ticket_id
                  AND t.user_id = (SELECT auth.uid())
            )
        )
    )
);

GRANT INSERT (
    ticket_id, sender_id, message, is_internal
) ON public.ticket_messages TO authenticated;


-- APPOINTMENT PERMISSIONS
CREATE POLICY "Users and technicians view appointments"
ON public.appointments
FOR SELECT TO authenticated
USING (
    user_id = (SELECT auth.uid())
    OR (SELECT public.is_technician())
);

CREATE POLICY "Users book own appointments"
ON public.appointments
FOR INSERT TO authenticated
WITH CHECK (
    user_id = (SELECT auth.uid())
    AND EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = (SELECT auth.uid())
          AND p.role IN ('student', 'staff')
    )
    AND (
        ticket_id IS NULL
        OR EXISTS (
            SELECT 1
            FROM public.tickets t
            WHERE t.id = ticket_id
              AND t.user_id = (SELECT auth.uid())
        )
    )
);

CREATE POLICY "Technicians manage appointments"
ON public.appointments
FOR UPDATE TO authenticated
USING ((SELECT public.is_technician()))
WITH CHECK ((SELECT public.is_technician()));

GRANT INSERT (
    user_id, technician_id, ticket_id,
    appointment_date, reason
) ON public.appointments TO authenticated;

GRANT UPDATE (
    technician_id, ticket_id, appointment_date,
    reason, status, notes, updated_at
) ON public.appointments TO authenticated;


-- NOTIFICATION PERMISSIONS
CREATE POLICY "Users view own notifications"
ON public.notifications
FOR SELECT TO authenticated
USING (user_id = (SELECT auth.uid()));

CREATE POLICY "Users update own notifications"
ON public.notifications
FOR UPDATE TO authenticated
USING (user_id = (SELECT auth.uid()))
WITH CHECK (user_id = (SELECT auth.uid()));

GRANT UPDATE (read_at)
ON public.notifications TO authenticated;

-- Notification creation will be handled by trusted
-- database functions, not direct client inserts.
