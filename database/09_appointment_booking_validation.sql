
CREATE OR REPLACE FUNCTION public.validate_appointment_booking()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    requester_role TEXT;
BEGIN
    -- Ensure the appointment is scheduled in the future.
    IF NEW.appointment_date <= NOW() THEN
        RAISE EXCEPTION
            'Appointment date must be in the future.';
    END IF;

    -- Identify the authenticated user's role.
    SELECT role
    INTO requester_role
    FROM public.profiles
    WHERE id = auth.uid();

    -- Only students and staff can request appointments.
    IF requester_role NOT IN ('student', 'staff') THEN
        RAISE EXCEPTION
            'Only students and staff can request appointments.';
    END IF;

    -- Prevent users from booking appointments for other accounts.
    IF NEW.user_id <> auth.uid() THEN
        RAISE EXCEPTION
            'You can only book appointments for your own account.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER validate_appointment_booking_before_insert
BEFORE INSERT ON public.appointments
FOR EACH ROW
EXECUTE FUNCTION public.validate_appointment_booking();
