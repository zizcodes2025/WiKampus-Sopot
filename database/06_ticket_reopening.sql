
-- ==========================================
-- WiKampus Sɔpɔt
-- SECURE TICKET REOPEN REQUEST
-- ==========================================

CREATE OR REPLACE FUNCTION public.request_ticket_reopen(
    target_ticket_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    UPDATE public.tickets
    SET
        status = 'reopen_requested',
        updated_at = NOW()
    WHERE id = target_ticket_id
      AND user_id = (SELECT auth.uid())
      AND status = 'resolved';

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Ticket not found, not owned by you, or not resolved';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.request_ticket_reopen(UUID)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.request_ticket_reopen(UUID)
TO authenticated;


