
ALTER TABLE public.appointments
ADD CONSTRAINT confirmed_appointment_requires_technician
CHECK (
    status <> 'confirmed'
    OR technician_id IS NOT NULL
);
