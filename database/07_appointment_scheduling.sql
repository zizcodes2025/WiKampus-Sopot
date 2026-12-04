-- 1. Add appointment duration (30 minutes by default)
ALTER TABLE public.appointments
ADD COLUMN IF NOT EXISTS duration_minutes INTEGER
NOT NULL DEFAULT 30
CHECK (duration_minutes BETWEEN 15 AND 120);

-- 2. Remove the previous exclusion constraint if it exists
ALTER TABLE public.appointments
DROP CONSTRAINT IF EXISTS prevent_technician_appointment_overlap;

-- 3. Create the overlap-prevention function
CREATE OR REPLACE FUNCTION public.prevent_technician_appointment_overlap()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF NEW.status = 'confirmed'
       AND NEW.technician_id IS NOT NULL THEN

        -- Lock this technician's booking checks
        PERFORM pg_catalog.pg_advisory_xact_lock(
            pg_catalog.hashtextextended(NEW.technician_id::TEXT, 0)
        );

        -- Check for an overlapping confirmed appointment
        IF EXISTS (
            SELECT 1
            FROM public.appointments AS a
            WHERE a.technician_id = NEW.technician_id
              AND a.status = 'confirmed'
              AND a.id IS DISTINCT FROM NEW.id
              AND a.appointment_date <
                  NEW.appointment_date +
                  (NEW.duration_minutes * INTERVAL '1 minute')
              AND NEW.appointment_date <
                  a.appointment_date +
                  (a.duration_minutes * INTERVAL '1 minute')
        ) THEN
            RAISE EXCEPTION
                'This technician already has an appointment during that time.'
                USING ERRCODE = '23P01';
        END IF;

    END IF;

    RETURN NEW;
END;
$$;

-- 4. Recreate the trigger
DROP TRIGGER IF EXISTS check_technician_appointment_overlap
ON public.appointments;

CREATE TRIGGER check_technician_appointment_overlap
BEFORE INSERT OR UPDATE OF
    technician_id,
    appointment_date,
    duration_minutes,
    status
ON public.appointments
FOR EACH ROW
EXECUTE FUNCTION public.prevent_technician_appointment_overlap();