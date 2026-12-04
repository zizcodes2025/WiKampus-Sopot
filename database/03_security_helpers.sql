
-- ==========================================
-- WiKampus Sɔpɔt: SECURITY HELPER
-- ==========================================

CREATE OR REPLACE FUNCTION public.is_technician()
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id = (SELECT auth.uid())
          AND role = 'technician'
    );
$$;

REVOKE ALL ON FUNCTION public.is_technician() FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.is_technician()
TO authenticated;
