
-- Prevent authenticated users from directly changing
-- appointment status or technician assignment.
REVOKE UPDATE (status, technician_id)
ON public.appointments
FROM authenticated;

-- Secure function for technician decisions.
CREATE OR REPLACE FUNCTION public.technician_appointment_decision(
    target_appointment_id UUID,
    decision TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    requester_role TEXT;
BEGIN
    -- Only accept the two supported decisions.
    IF decision NOT IN ('confirmed', 'rejected') THEN
        RAISE EXCEPTION 'Invalid appointment decision.';
    END IF;

    -- Verify the logged-in user's role.
    SELECT role
    INTO requester_role
    FROM public.profiles
    WHERE id = auth.uid();

    IF requester_role IS DISTINCT FROM 'technician' THEN
        RAISE EXCEPTION 'Only technicians can manage appointment requests.';
    END IF;

    -- Process the appointment.
    UPDATE public.appointments
    SET
        status = decision,
        technician_id = auth.uid(),
        updated_at = NOW()
    WHERE
        id = target_appointment_id
        AND status = 'pending'
        AND appointment_date > NOW();

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Appointment could not be processed. It may no longer be pending or may have already started.';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION
public.technician_appointment_decision(UUID, TEXT)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
public.technician_appointment_decision(UUID, TEXT)
TO authenticated;
