# API & Realtime Overview (Foundation Specification)

> **Status:** Foundation stage. Only `/api/v1/health` is implemented in the current phase. Feature endpoints will be added incrementally after foundation approval.

## Base URL Conventions

- **REST Base Path:** `/api/v1`
- **Android Emulator Localhost:** `http://10.0.2.2:4000/api/v1`
- **Socket.IO URL (Emulator):** `http://10.0.2.2:4000`

## Implemented Foundation Endpoint

| Method | Path | Description |
| --- | --- | --- |
| `GET` | `/api/v1/health` | Verifies Express server status and PostgreSQL database connectivity via Prisma. |

## Planned Role-Based Module Boundaries

- **Auth:** `/api/v1/auth/*` (JWT access/refresh tokens, bcrypt password verification, role claim `ADMIN` or `EMPLOYEE`)
- **Employee Operations:** `/api/v1/leads`, `/api/v1/customers`, `/api/v1/calls`, `/api/v1/follow-ups`, `/api/v1/tasks`, `/api/v1/notifications`, `/api/v1/profile`
- **Admin Operations:** `/api/v1/admin/employees`, `/api/v1/admin/leads/assign`, `/api/v1/admin/recordings`, `/api/v1/admin/reports`, `/api/v1/admin/reviews`, `/api/v1/admin/follow-ups`

## Realtime (Socket.IO)

Socket.IO attaches to the same HTTP server as Express. JWT handshake verification and role/user room subscriptions will be enabled during the Authentication and Notification modules.
