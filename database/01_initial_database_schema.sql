
-- ==========================================
-- WiKampus Sɔpɔt
-- Initial Database Schema
-- ==========================================

-- 1. USER PROFILES
CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    email TEXT NOT NULL,
    role TEXT NOT NULL DEFAULT 'student'
        CHECK (role IN ('student', 'staff', 'technician')),
    student_id TEXT UNIQUE,
    department TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. SUPPORT TICKETS
CREATE TABLE public.tickets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_number TEXT NOT NULL UNIQUE
        DEFAULT (
            'TKT-' || UPPER(
                SUBSTRING(REPLACE(gen_random_uuid()::TEXT, '-', '') FROM 1 FOR 8)
            )
        ),
    user_id UUID NOT NULL REFERENCES public.profiles(id),
    assigned_technician_id UUID REFERENCES public.profiles(id)
        ON DELETE SET NULL,
    title TEXT NOT NULL,
    description TEXT NOT NULL,
    category TEXT NOT NULL CHECK (
        category IN (
            'network',
            'hardware',
            'software',
            'account',
            'printer',
            'other'
        )
    ),
    priority TEXT NOT NULL DEFAULT 'medium'
        CHECK (priority IN ('low', 'medium', 'high', 'urgent')),
    status TEXT NOT NULL DEFAULT 'submitted'
        CHECK (
            status IN (
                'submitted',
                'assigned',
                'in_progress',
                'resolved',
                'reopen_requested',
                'closed'
            )
        ),
    resolution_notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. TICKET MESSAGES
CREATE TABLE public.ticket_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_id UUID NOT NULL REFERENCES public.tickets(id)
        ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES public.profiles(id),
    message TEXT NOT NULL CHECK (LENGTH(TRIM(message)) > 0),
    is_internal BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. APPOINTMENTS
CREATE TABLE public.appointments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id),
    technician_id UUID REFERENCES public.profiles(id)
        ON DELETE SET NULL,
    ticket_id UUID REFERENCES public.tickets(id)
        ON DELETE SET NULL,
    appointment_date TIMESTAMPTZ NOT NULL,
    reason TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (
            status IN (
                'pending',
                'confirmed',
                'completed',
                'cancelled',
                'rejected'
            )
        ),
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 5. NOTIFICATIONS
CREATE TABLE public.notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id)
        ON DELETE CASCADE,
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    type TEXT NOT NULL CHECK (
        type IN (
            'ticket_update',
            'appointment_update',
            'general'
        )
    ),
    ticket_id UUID REFERENCES public.tickets(id)
        ON DELETE SET NULL,
    appointment_id UUID REFERENCES public.appointments(id)
        ON DELETE SET NULL,
    read_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ==========================================
-- INDEXES
-- ==========================================

CREATE INDEX idx_tickets_user_id
    ON public.tickets(user_id);

CREATE INDEX idx_tickets_assigned_technician
    ON public.tickets(assigned_technician_id);

CREATE INDEX idx_tickets_status
    ON public.tickets(status);

CREATE INDEX idx_ticket_messages_ticket_id
    ON public.ticket_messages(ticket_id);

CREATE INDEX idx_appointments_user_id
    ON public.appointments(user_id);

CREATE INDEX idx_appointments_technician_id
    ON public.appointments(technician_id);

CREATE INDEX idx_appointments_date
    ON public.appointments(appointment_date);

CREATE INDEX idx_notifications_user_id
    ON public.notifications(user_id);

-- ==========================================
-- ENABLE ROW LEVEL SECURITY
-- ==========================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tickets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ticket_messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
