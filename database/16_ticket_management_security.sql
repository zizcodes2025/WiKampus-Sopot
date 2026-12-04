
-- Remove direct permission to change assignment and status.
REVOKE UPDATE (assigned_technician_id, status)
ON public.tickets
FROM authenticated;

-- Function: technician claims an unassigned ticket.
CREATE OR REPLACE FUNCTION public.assign_ticket_to_self(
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
        AND role = 'technician'
    ) THEN
        RAISE EXCEPTION 'Only technicians can claim tickets.';
    END IF;

    UPDATE public.tickets
    SET
        assigned_technician_id = auth.uid(),
        status = 'assigned',
        updated_at = NOW()
    WHERE
        id = target_ticket_id
        AND assigned_technician_id IS NULL
        AND status IN ('submitted', 'reopen_requested');

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Ticket cannot be claimed. It may already be assigned or unavailable.';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.assign_ticket_to_self(UUID)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.assign_ticket_to_self(UUID)
TO authenticated;

-- Function: assigned technician progresses a ticket.
CREATE OR REPLACE FUNCTION public.update_ticket_status(
    target_ticket_id UUID,
    new_status TEXT,
    technician_notes TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    current_status TEXT;
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id = auth.uid()
        AND role = 'technician'
    ) THEN
        RAISE EXCEPTION 'Only technicians can update ticket status.';
    END IF;

    SELECT status
    INTO current_status
    FROM public.tickets
    WHERE id = target_ticket_id
    AND assigned_technician_id = auth.uid()
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Ticket not found or not assigned to you.';
    END IF;

    IF current_status = 'assigned'
       AND new_status = 'in_progress' THEN

        UPDATE public.tickets
        SET status = 'in_progress',
            updated_at = NOW()
        WHERE id = target_ticket_id;

    ELSIF current_status = 'in_progress'
       AND new_status = 'resolved' THEN

        IF technician_notes IS NULL
           OR LENGTH(TRIM(technician_notes)) = 0 THEN
            RAISE EXCEPTION
                'Resolution notes are required before resolving a ticket.';
        END IF;

        UPDATE public.tickets
        SET status = 'resolved',
            resolution_notes = TRIM(technician_notes),
            updated_at = NOW()
        WHERE id = target_ticket_id;

    ELSE
        RAISE EXCEPTION
            'Invalid ticket status transition.';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION
public.update_ticket_status(UUID, TEXT, TEXT)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.update_ticket_status(UUID, TEXT, TEXT)
TO authenticated;
