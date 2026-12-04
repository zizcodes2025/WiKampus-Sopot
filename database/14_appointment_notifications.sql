
CREATE OR REPLACE FUNCTION public.handle_appointment_notifications()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    -- A new appointment request enters the shared technician queue.
    IF TG_OP = 'INSERT' THEN

        INSERT INTO public.notifications (
            user_id,
            title,
            message,
            type,
            appointment_id
        )
        SELECT
            id,
            'New appointment request',
            'A new appointment request has been submitted and needs your review.',
            'appointment_update',
            NEW.id
        FROM public.profiles
        WHERE role = 'technician';

        RETURN NEW;
    END IF;

    -- Ignore updates unrelated to appointment status or scheduling.
    IF OLD.status IS NOT DISTINCT FROM NEW.status
       AND OLD.appointment_date IS NOT DISTINCT FROM NEW.appointment_date
    THEN
        RETURN NEW;
    END IF;

    -- If the requester cancels, notify both technicians.
    IF auth.uid() = NEW.user_id
       AND NEW.status = 'cancelled'
    THEN

        INSERT INTO public.notifications (
            user_id,
            title,
            message,
            type,
            appointment_id
        )
        SELECT
            id,
            'Appointment cancelled',
            'A requester has cancelled an appointment.',
            'appointment_update',
            NEW.id
        FROM public.profiles
        WHERE role = 'technician';

    ELSE
        -- Notify the requester about technician-side changes.
        INSERT INTO public.notifications (
            user_id,
            title,
            message,
            type,
            appointment_id
        )
        VALUES (
            NEW.user_id,
            CASE
                WHEN NEW.status IS DISTINCT FROM OLD.status
                    THEN 'Appointment status updated'
                ELSE 'Appointment rescheduled'
            END,
            CASE
                WHEN NEW.status = 'confirmed'
                    THEN 'Your appointment has been confirmed.'
                WHEN NEW.status = 'rejected'
                    THEN 'Your appointment request has been rejected.'
                WHEN NEW.status = 'completed'
                    THEN 'Your appointment has been marked as completed.'
                WHEN NEW.status = 'cancelled'
                    THEN 'Your appointment has been cancelled.'
                ELSE 'Your appointment schedule has been updated.'
            END,
            'appointment_update',
            NEW.id
        );
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS appointment_notifications_trigger
ON public.appointments;

CREATE TRIGGER appointment_notifications_trigger
AFTER INSERT OR UPDATE ON public.appointments
FOR EACH ROW
EXECUTE FUNCTION public.handle_appointment_notifications();
