# WiKampus Sɔpɔt

**University IT Helpdesk and Support System**

WiKampus Sɔpɔt is a university-focused IT Helpdesk and Support System being developed for Limkokwing University of Creative Technology, Sierra Leone. The system is designed to streamline IT support requests, improve communication between users and technicians, and provide a structured process for managing technical issues and in-person support appointments.

## Project Overview

The application aims to provide a centralised platform where students and staff can report technical problems, track support requests, communicate with IT technicians, and book in-person appointments at the university's IT Support Office.

The system is being developed as an academic Software Engineering project using Flutter for the mobile application and PostgreSQL through Supabase for database management and backend operations.

## User Roles

The system supports three primary user roles:

- **Students:** Register, submit support tickets, track ticket progress, communicate with technicians, and book in-person appointments.
- **Staff:** Access IT support services, submit and manage their own support requests, and book appointments.
- **Technicians:** Manage the shared support queue, claim tickets, update ticket progress, provide resolution notes, and manage appointment requests.

The initial system design supports two technicians with equal permissions while allowing additional technicians to be accommodated.

## Core Features

### IT Support Ticket Management
- Submit and track IT support tickets.
- Categorise issues by network, hardware, software, account access, printer, and other.
- Assign priorities: low, medium, high, and urgent.
- Manage ticket statuses through a structured workflow.
- Allow users to request reopening of resolved tickets.
- Support technician assignment and resolution notes.

### In-Person Appointment Management
- Book appointments at the university's IT Support Office.
- Allow technicians to confirm or reject appointment requests.
- Support appointment cancellation and rescheduling.
- Record appointment completion.
- Prevent overlapping confirmed appointments assigned to the same technician.

### Notifications
- Notify technicians of new support requests.
- Notify users about ticket updates.
- Notify relevant users and technicians about appointment events.

### Access Control and Security
- Role-based access control.
- PostgreSQL Row Level Security (RLS).
- Database functions for controlled ticket and appointment operations.
- User-specific access to tickets and notifications.

## Technology Stack

| Technology | Purpose |
|---|---|
| Flutter | Mobile application development |
| Dart | Application programming language |
| Supabase | Backend platform and authentication |
| PostgreSQL | Relational database |
| SQL | Database schema, functions, policies, and triggers |
| Git and GitHub | Version control and project hosting |
| Android Studio | Development environment |

## Database Structure

The `database/` directory contains the SQL scripts used to create and manage the backend database.

It includes:

- Initial database schema.
- User profile registration.
- Security helper functions.
- Row Level Security policies.
- Role provisioning.
- Ticket management and reopening workflows.
- Appointment scheduling and management.
- Notification triggers.
- Database verification queries.

The scripts are numbered to indicate their intended execution order. The final verification script checks database security settings and trigger configuration.

## Project Structure

```text
wikampus_sopot/
│
├── android/
├── ios/
├── lib/
├── test/
│
├── database/
│   ├── 01_initial_database_schema.sql
│   ├── 02_user_profile_registration.sql
│   ├── 03_security_helpers.sql
│   ├── 04_rls_policies.sql
│   ├── 05_role_provisioning.sql
│   ├── 06_ticket_reopening.sql
│   ├── 07_appointment_scheduling.sql
│   ├── 08_appointment_cancellation.sql
│   ├── 09_appointment_booking_validation.sql
│   ├── 10_appointment_confirmation_rules.sql
│   ├── 11_technician_appointment_decisions.sql
│   ├── 12_appointment_completion.sql
│   ├── 13_appointment_rescheduling.sql
│   ├── 14_appointment_notifications.sql
│   ├── 15_ticket_notifications.sql
│   ├── 16_ticket_management_security.sql
│   ├── 17_ticket_reopening_workflow.sql
│   └── 99_database_verification.sql
│
├── .gitignore
├── analysis_options.yaml
├── pubspec.lock
├── pubspec.yaml
└── README.md
```

## Development Status

The PostgreSQL database schema, authentication integration foundation, ticket workflows, appointment workflows, notification triggers, and key database security restrictions have been implemented and tested through Supabase SQL Editor.

The Flutter application interface and its integration with the Supabase backend are still under development.

This project is an academic prototype and is not intended for production deployment in its current development stage.

## Getting Started

### Prerequisites

- Flutter SDK
- Dart SDK
- Android Studio
- A Supabase project

### Setup

1. Clone this repository.
2. Open the project directory in Android Studio.
3. Install Flutter dependencies:

```bash
flutter pub get
```

4. Configure the Supabase project connection when backend integration is implemented.
5. Run the application on a connected Android device or emulator:

```bash
flutter run
```

Database scripts are provided in the `database/` directory. Execute them in their numbered order using the Supabase SQL Editor when setting up the database.

## Academic Project

**Programme:** Bachelor (Hons) in Software Engineering with Multimedia

**Institution:** Limkokwing University of Creative Technology, Sierra Leone

**Project:** WiKampus Sɔpɔt — University IT Helpdesk and Support System
