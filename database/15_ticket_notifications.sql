
CREATE OR REPLACE FUNCTION public.handle_ticket_notifications()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    -- Notify all technicians when a new ticket is submitted.
    IF TG_OP = 'INSERT' THEN

        INSERT INTO public.notifications (
            user_id,
            title,
            message,
            type,
            ticket_id
        )
        SELECT
            id,
            'New support ticket',
            'A new support ticket has been submitted and needs attention.',
            'ticket_update',
            NEW.id
        FROM public.profiles
        WHERE role = 'technician';

        RETURN NEW;
    END IF;

    -- Notify the requester when the ticket status changes.
    IF OLD.status IS DISTINCT FROM NEW.status THEN

        INSERT INTO public.notifications (
            user_id,
            title,
            message,
            type,
            ticket_id
        )
        VALUES (
            NEW.user_id,
            'Ticket status updated',
            CASE NEW.status
                WHEN 'assigned' THEN 'A technician has been assigned to your ticket.'
                WHEN 'in_progress' THEN 'Work has started on your ticket.'
                WHEN 'resolved' THEN 'Your ticket has been marked as resolved.'
                WHEN 'reopen_requested' THEN 'Your ticket reopening request has been recorded.'
                WHEN 'closed' THEN 'Your ticket has been closed.'
                ELSE 'Your ticket status has changed to ' || NEW.status || '.'
            END,
            'ticket_update',
            NEW.id
        );

        -- Notify technicians when a ticket is reopened.
        IF NEW.status = 'reopen_requested' THEN

            INSERT INTO public.notifications (
                user_id,
                title,
                message,
                type,
                ticket_id
            )
            SELECT
                id,
                'Ticket reopening requested',
                'A user has requested that a resolved ticket be reopened.',
                'ticket_update',
                NEW.id
            FROM public.profiles
            WHERE role = 'technician';

        END IF;
    END IF;

    -- Notify the ticket owner when a technician is assigned.
    IF OLD.assigned_technician_id IS DISTINCT FROM NEW.assigned_technician_id
       AND NEW.assigned_technician_id IS NOT NULL
    THEN

        INSERT INTO public.notifications (
            user_id,
            title,
            message,
            type,
            ticket_id
        )
        VALUES (
            NEW.user_id,
            'Technician assigned',
            'A technician has been assigned to your support ticket.',
            'ticket_update',
            NEW.id
        );

    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS ticket_notifications_trigger
ON public.tickets;

CREATE TRIGGER ticket_notifications_trigger
AFTER INSERT OR UPDATE ON public.tickets
FOR EACH ROW
EXECUTE FUNCTION public.handle_ticket_notifications();
