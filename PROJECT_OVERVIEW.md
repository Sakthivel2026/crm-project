# CRM Project Overview

> Paste-ready context for ChatGPT Codex. This overview is based on the current repository layout and source files; generated build output is intentionally excluded.

## Project at a glance

This repository is a CRM monorepo containing a TypeScript REST/realtime backend and a Flutter mobile app with separate employee and administrator experiences. The backend uses PostgreSQL through Prisma. The Android app uses role-aware navigation and feature-oriented Clean Architecture. The top-level documentation is in `docs/`.

## Repository map

```text
CRM/
├── backend/                # Express + TypeScript API and Socket.IO server
│   ├── prisma/             # Prisma schema and migrations/configuration
│   ├── src/
│   │   ├── config/         # Environment, Prisma, storage setup
│   │   ├── middleware/     # Auth, validation, rate limits, error handling
│   │   ├── modules/        # Domain modules (see below)
│   │   ├── routes/         # API v1 and health route registration
│   │   ├── scripts/        # Operational/bootstrap scripts
│   │   ├── services/       # Shared services
│   │   ├── sockets/        # Socket.IO setup/events
│   │   ├── types/ utils/   # Shared types and utilities
│   │   ├── app.ts          # Express application
│   │   └── server.ts       # HTTP/Socket.IO bootstrap and shutdown
│   ├── tests/              # Node test-runner tests
│   └── uploads/            # Local uploaded files (runtime data)
├── employee_app/           # Flutter app (Android target)
│   ├── lib/app/            # App routing and shells
│   ├── lib/core/           # Shared config/network/storage/theme/etc.
│   ├── lib/features/auth/  # Shared sign-in/session functionality
│   ├── lib/features/employee/
│   ├── lib/features/admin/
│   ├── test/               # Flutter tests
│   └── android/            # Android project/configuration
├── docs/                   # Architecture and API overview documents
├── README.md               # Setup and run instructions
└── PROJECT_OVERVIEW.md     # This file
```

## Technology and architecture

### Backend

- Node.js, TypeScript, Express 4, Socket.IO, PostgreSQL, Prisma 6.
- Authentication/security dependencies include JWT, bcrypt, Zod validation, CORS, and express-rate-limit.
- Domain modules currently present and mounted in the API v1 router: `auth`, `employees`, `customers`, `leads`, `calls`, `recordings`, `follow-ups`, `tasks`, `reviews`, `notifications`, and `dashboard`.
- Most modules use a controller / service / repository / schema / routes / types separation. Recordings also has upload handling.
- API prefix is `/api/v1`; health is registered from the top-level routes. Route implementation details should be confirmed from each module’s `*.routes.ts` and controller/service files.
- Environment configuration is in `backend/.env` (local secret; do not paste it). The safe template is `backend/.env.example`. Important settings include `DATABASE_URL`, JWT access/refresh secrets and lifetimes, `HOST`, `PORT`, CORS, bcrypt rounds, and optional initial-admin seed values.
- Backend package scripts include `dev`, `build`, `start`, `typecheck`, `test`, `seed:admin`, and Prisma generate/validate/migrate/studio commands.

### Flutter app

- Flutter / Dart, Android target. Main dependencies include Riverpod 3, GoRouter, Dio, secure storage, Socket.IO client, connectivity, file/image picking, audio playback, and URL launching.
- Shared layers: `lib/core` includes environment config, constants, shared role/domain types, errors, network, realtime, storage, and themes.
- Feature folders generally use `data`, `domain`, and `presentation` layers (datasources/models/repositories; entities/repositories/use cases; providers/screens/widgets).
- Shared auth/session routes users by role. Employee and admin have separate shells, routes, and themes.
- Employee feature areas: dashboard, leads, customers, calls, call history, follow-ups, tasks, notifications, profile, and shared screens.
- Admin feature areas: dashboard, employees, leads and lead assignment, calls and recordings, reports, reviews, follow-up monitoring, auth, and shared screens.
- Local Android emulator defaults to backend host `10.0.2.2` and port `4000`; physical-device and production URL overrides are documented in `README.md`.

## Main data and behavior areas

The CRM workflow spans employee/admin accounts, lead and customer records, calls/interactions and recordings, follow-up scheduling, tasks, notifications, reviews, and dashboard/reporting views. The app includes realtime lead synchronization and the backend attaches Socket.IO to the API server. Check current guards, event names, authorization rules, and persistence in source before changing behavior; do not assume the docs’ original planned-state notes are current.

## Local development

1. Start PostgreSQL and configure `backend/.env` using `.env.example` as a template. Keep real credentials private.
2. In `backend/`, install npm dependencies, generate Prisma client, apply migrations, then run `npm run dev` (default port 4000).
3. In `employee_app/`, run `flutter pub get`, then `flutter run`. For a physical Android device use the PC’s LAN IPv4 address via the documented `--dart-define` settings and allow inbound port 4000 in the firewall if needed.
4. Health endpoint: `GET http://127.0.0.1:4000/api/v1/health`.

## Important caveats

- `docs/api-overview.md` labels the API as foundation-only and says only health is implemented. That description appears stale: the current API router imports and mounts the domain routers listed above. Update the document when convenient, and inspect actual routes before relying on endpoint assumptions.
- The supplied `employee_app/build/android_file_picker/.../results.bin` is generated Flutter/Gradle transform output. It is not a source/configuration file and should not be used as project documentation or edited manually.
- Do not read, share, or include `backend/.env` secrets in prompts. Use `.env.example` for configuration shape only.
- Generated directories such as `employee_app/build/`, `backend/dist/`, and dependency caches are not authoritative source.

## Prompt to continue work with Codex

```text
You are helping me work on my CRM monorepo. It contains a Node.js/TypeScript Express + Socket.IO backend in `backend/` using PostgreSQL and Prisma, and a Flutter Android app in `employee_app/` with shared auth plus role-separated Employee and Admin experiences. The app uses Riverpod, GoRouter, Dio, secure storage, and Socket.IO. Backend modules include auth, employees, customers, leads, calls, recordings, follow-ups, tasks, reviews, notifications, and dashboard. The backend API base path is `/api/v1` and local port is 4000. The Flutter app uses Clean Architecture with feature-based data/domain/presentation layers. Read the relevant source and `README.md` before making changes; treat generated `build/`, `dist/`, caches, and `results.bin` as generated artifacts, not source. Do not expose secrets from `backend/.env`. Note that `docs/api-overview.md` may be outdated relative to the current mounted API modules. For my next request, first identify the relevant files and explain the smallest suitable change, then implement it while preserving existing conventions.
```
