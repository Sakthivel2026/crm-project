# System Architecture

## 1. Overview

This CRM workspace is structured as a two-part system:
1. **`backend/`**: A TypeScript Express.js REST + Socket.IO server backed by PostgreSQL via Prisma ORM.
2. **`employee_app/`**: A single Flutter Android application serving both **Employee** and **Admin** experiences using role-based authentication and routing.

---

## 2. Backend Architecture (`backend/`)

```text
backend/src/
├── config/       # Environment validation, Prisma client singleton
├── middleware/   # Error handling, 404 handling, upcoming JWT/RBAC guards
├── modules/      # Domain modules (auth, employees, leads, customers, calls, followups, tasks, notifications, reports, reviews)
├── routes/       # Top-level route registration & health checks
├── sockets/      # Socket.IO initialization and event namespaces
├── app.ts        # Express application configuration
└── server.ts     # HTTP server + Socket.IO bootstrap + graceful shutdown
```

---

## 3. Flutter Clean Architecture (`employee_app/lib/`)

The Flutter app combines **Clean Architecture** (Data / Domain / Presentation separation) with a **Feature-first** layout split by shared core infrastructure and role-specific modules:

```text
lib/
├── main.dart                     # Application entrypoint + ProviderScope
├── app/                          # App shell, GoRouter setup, route constants
├── core/
│   ├── config/                   # Compile-time environment configuration
│   ├── constants/                # API endpoint and storage key constants
│   ├── domain/                   # Cross-cutting domain primitives (e.g., UserRole)
│   ├── error/                    # AppException and Failure types
│   ├── network/                  # Dio client and auth interceptor foundation
│   ├── realtime/                 # Socket.IO client service
│   ├── storage/                  # FlutterSecureStorage wrapper
│   └── theme/                    # Distinct Employee and Admin Material 3 themes
└── features/
    ├── auth/                     # Shared authentication & active session state
    ├── employee/                 # Employee modules (dashboard, leads, customers, calls, call_history, follow_ups, tasks, notifications, profile)
    └── admin/                    # Admin modules (auth, dashboard, employees, leads, lead_assignment, calls, call_recordings, reports, reviews, follow_up_monitoring)
```

### Role-Based Navigation & Theming
- **Unauthenticated:** Routed to `/auth` (or `/admin/login` for Admin login entry).
- **Employee (`UserRole.employee`):** Uses `EmployeeTheme` and routes under `/employee/*`.
- **Admin (`UserRole.admin`):** Uses `AdminTheme` and routes under `/admin/*`.
