
CREATE OR REPLACE FUNCTION public.reschedule_appointment(
    target_appointment_id UUID,
    new_appointment_date TIMESTAMPTZ
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    -- Verify that the requester is a technician.
    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id = auth.uid()
        AND role = 'technician'
    ) THEN
        RAISE EXCEPTION 'Only technicians can reschedule appointments.';
    END IF;

    -- Validate the new appointment date.
    IF new_appointment_date <= NOW() THEN
        RAISE EXCEPTION 'The new appointment date must be in the future.';
    END IF;

    -- Update only appointments assigned to this technician.
    UPDATE public.appointments
    SET
        appointment_date = new_appointment_date,
        updated_at = NOW()
    WHERE
        id = target_appointment_id
        AND technician_id = auth.uid()
        AND status = 'confirmed';

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Appointment cannot be rescheduled. Check its assignment and status.';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION
public.reschedule_appointment(UUID, TIMESTAMPTZ)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.reschedule_appointment(UUID, TIMESTAMPTZ)
TO authenticated;
