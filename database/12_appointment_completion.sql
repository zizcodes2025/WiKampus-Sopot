
CREATE OR REPLACE FUNCTION public.complete_appointment(
    target_appointment_id UUID,
    completion_notes TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    -- Confirm that the logged-in user is a technician.
    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id = auth.uid()
        AND role = 'technician'
    ) THEN
        RAISE EXCEPTION 'Only technicians can complete appointments.';
    END IF;

    -- Complete only appointments assigned to this technician.
    UPDATE public.appointments
    SET
        status = 'completed',
        notes = COALESCE(completion_notes, notes),
        updated_at = NOW()
    WHERE
        id = target_appointment_id
        AND technician_id = auth.uid()
        AND status = 'confirmed'
        AND appointment_date <= NOW();

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Appointment cannot be completed. Check its assignment, status, and scheduled time.';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION
public.complete_appointment(UUID, TEXT)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.complete_appointment(UUID, TEXT)
TO authenticated;
