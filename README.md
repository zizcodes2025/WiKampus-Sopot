# WiKampus Sɔpɔt

**University IT Helpdesk and Support System**

WiKampus Sɔpɔt is a mobile IT helpdesk for Limkokwing University of Creative Technology, Sierra Leone. Students and staff report IT problems, follow their progress, message IT Support and book in-person appointments at the IT Support Office. Technicians work from a shared queue, claim tickets, record how each problem was fixed and manage appointment requests.

The app is built with Flutter and backed by Supabase (PostgreSQL, Authentication and Row Level Security). Every rule that matters for security is enforced in the database, not only in the app.

## User Roles

| Role | How the account is created | What it can do |
|---|---|---|
| **Student** | Self-registration with a student ID | Submit and track tickets, message IT Support, request reopening, book and cancel appointments |
| **Staff** | Self-registration with a department, **then approved by an administrator** | Same as a student once approved |
| **Pending staff** | Any staff sign-up before approval | Sees only a "waiting for approval" screen; no access to tickets, messages or appointments |
| **Technician** | Assigned only by an administrator in the database | Work the ticket queue, reply and add private notes, resolve tickets, manage appointments |

Users can never give themselves the technician role or approve their own staff account. Both are blocked by the database, not just hidden in the app.

## Features

### Students and staff
- **Dashboard:** open, in-progress and resolved ticket counts, the next appointment, recent tickets and an unread-notification bell.
- **Submit a ticket:** title, category (Network & Wi-Fi, Hardware, Software, Account & login, Printing, Other), priority (Low to Urgent) and description, with input validation.
- **My Tickets:** list with All / Open / In progress / Resolved filters.
- **Ticket detail:** status explained in plain language, resolution notes, a conversation with IT Support, and **Request reopen** when a resolved problem comes back.
- **Appointments:** book a date and time (at least 30 minutes ahead, up to 90 days), optionally linked to a ticket; see upcoming and past bookings; cancel a booking that has not started.
- **Notifications:** updates about tickets and appointments, mark one or all as read.
- **Profile:** view details, edit name, sign out.
- **Self Help:** step-by-step fixes for common problems (Wi-Fi, passwords, learning portal, email, printing, software, slow computers).

### Technicians
- **Dashboard:** queue size, active work and pending appointment requests, with alerts for urgent tickets and appointments ready to complete.
- **Ticket Queue:** unassigned new tickets and reopen requests, urgent first and then oldest first, with priority and category filters and a **Claim** button.
- **My Work:** claimed tickets grouped into To start, In progress and Resolved.
- **Ticket detail:** requester details, then **Claim → Start work → Resolve**. Resolving requires notes, which the requester sees.
- **Replies and private notes:** a switch marks a message as an internal note. Requesters never receive internal notes; the database filters them out.
- **Appointments:** confirm or decline requests, reschedule confirmed appointments, and mark them completed (with optional notes) once they have started.

### Workflow

```text
Ticket:       Submitted → Assigned (claimed) → In progress → Resolved
                                                               │
              Reopen requested ← (requester) ──────────────────┘
              └─ back in the queue for any technician to claim

Appointment:  Pending → Confirmed → Completed
                 │          └→ Rescheduled (stays Confirmed)
                 ├→ Declined (technician)
                 └→ Cancelled (requester, before it starts)
```

## Security Design

- **Row Level Security on every table.** Requesters see only their own tickets, messages, appointments and notifications. Technicians see the support data they need. Internal notes are invisible to requesters.
- **Column-level privileges.** The app can only insert or update specific columns. Status, technician assignment, resolution notes and roles cannot be written directly.
- **Workflow functions.** Every status change goes through a `SECURITY DEFINER` function that checks the caller's role and that the transition is allowed: `assign_ticket_to_self`, `update_ticket_status`, `request_ticket_reopen`, `technician_appointment_decision`, `reschedule_appointment`, `complete_appointment` and `cancel_appointment`.
- **Protected profile fields.** A trigger stops users from changing their own role or approval status.
- **Staff approval.** Staff sign-ups start as `pending_staff`. Restrictive policies block pending and rejected accounts from all helpdesk data until an administrator runs `review_staff_registration`.
- **No secret keys in the app.** The app uses only the Supabase publishable key, supplied at build time and kept out of git. It refuses to start if a secret key is supplied.
- **Role-based navigation.** A route guard sends each role to its own area (`/student/...` or `/technician/...`). This guard is for usability only; the database policies are what actually protect the data.

## Technology Stack

| Technology | Purpose |
|---|---|
| Flutter / Dart (Material 3) | Android mobile application |
| GoRouter | Navigation and role-based route guarding |
| Supabase Auth | Registration and sign-in |
| Supabase PostgreSQL | Data, Row Level Security, workflow functions, triggers |
| Git and GitHub | Version control |

No extra packages are used for dates or state management. Dates are formatted in-house, and state uses Flutter's own `InheritedWidget` and `ChangeNotifier`.

## Project Structure

```text
lib/
├── app/                 Router and role-based route guard
├── core/                Theme, colours, Supabase config, formatting, error messages
└── features/
    ├── auth/            Sign-in, registration, session, staff approval screen
    ├── student/         Requester screens, data access and models
    └── technician/      Technician screens, data access and workflow rules
test/                    Unit and widget tests
database/                SQL scripts, run in numbered order
```

### Database scripts

| Scripts | Purpose |
|---|---|
| `01`–`05` | Schema, profile creation on sign-up, security helpers, RLS policies, role provisioning |
| `06`, `16`, `17` | Ticket claiming, status workflow and reopening |
| `07`–`13` | Appointment booking rules, overlap prevention, decisions, cancellation, completion, rescheduling |
| `14`, `15` | Notification triggers for tickets and appointments |
| `18` | Privilege hardening: column-level grants and protected profile fields |
| `19` | Staff approval workflow and "active accounts only" policies |
| `99` | Verification queries |

## Testing

- **Automated:** 53 tests covering the route guard for every role, data models and validation, ticket and appointment workflow rules, queue ordering, and form and dialog behaviour. Run them with `flutter test`. `flutter analyze` reports no issues.
- **Database:** scripts 18 and 19 were tested on an isolated local PostgreSQL copy (67 scenario checks) before being applied to the live project.
- **Device:** full end-to-end runs on an Android tablet with student, staff, pending-staff and technician accounts: ticket lifecycle, private-note visibility, reopening, and appointment confirm, reschedule and cancel.

## Getting Started

### Prerequisites
- Flutter SDK (Dart 3.13 or later) and Android Studio
- A Supabase project with the `database/` scripts applied in numbered order

### Setup
1. Clone the repository into a folder path that uses **only plain ASCII letters and no special characters** (for example `C:\FlutterProjects\wikampus_sopot`). The Android build tools fail on paths with characters such as "ɔ".
2. On Windows, if your user folder name contains a space, point the pub cache at a path without spaces, for example by setting `PUB_CACHE=C:\Pub\Cache`.
3. Create `supabase.json` in the project root. It is git-ignored; never commit it.
   ```json
   {
     "SUPABASE_URL": "https://<your-project>.supabase.co",
     "SUPABASE_PUBLISHABLE_KEY": "<your publishable key>"
   }
   ```
4. Install packages and run:
   ```bash
   flutter pub get
   flutter run --dart-define-from-file=supabase.json
   ```
5. To build an installable APK:
   ```bash
   flutter build apk --release --dart-define-from-file=supabase.json
   ```

### Administration (Supabase SQL Editor)
- **Make a user a technician:** `SELECT public.set_user_role('<user id>', 'technician');`
- **Approve or reject a staff applicant:** `SELECT public.review_staff_registration('<user id>', true);` (use `false` to reject)

These functions cannot be called from the app.

## Known Limitations and Future Work

- Tickets stop at **Resolved**. There is no "Closed" step yet, and technicians cannot refuse a reopen request.
- Claiming a ticket sends the requester two similar notifications.
- Screens refresh on pull-down and after actions; there are no live (real-time) updates or push notifications.
- A new message from the requester does not notify the technician.
- Administration (technician roles, staff approval) is done in the Supabase SQL Editor; there is no admin screen.
- Built and tested for Android only.

## Academic Project

**Programme:** Bachelor (Hons) in Software Engineering with Multimedia

**Institution:** Limkokwing University of Creative Technology, Sierra Leone

**Project:** WiKampus Sɔpɔt — University IT Helpdesk and Support System

Licensed under the MIT License (see `LICENSE`).
