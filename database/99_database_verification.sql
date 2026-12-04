-- 1. Verify Row Level Security
SELECT
    tablename,
    rowsecurity AS rls_enabled
FROM pg_tables
WHERE schemaname = 'public'
AND tablename IN (
    'profiles',
    'tickets',
    'ticket_messages',
    'appointments',
    'notifications'
)
ORDER BY tablename;

-- 2. Verify database triggers
SELECT
    event_object_table AS table_name,
    trigger_name,
    action_timing,
    event_manipulation
FROM information_schema.triggers
WHERE trigger_schema = 'public'
ORDER BY event_object_table, trigger_name;