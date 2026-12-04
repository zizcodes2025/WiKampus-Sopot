
CREATE OR REPLACE FUNCTION public.cancel_appointment(
    target_appointment_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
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
