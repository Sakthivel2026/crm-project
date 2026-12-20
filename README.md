# CRM Platform

Monorepo for the CRM system consisting of a Node.js/TypeScript backend and a unified Flutter Android application supporting both **Employee** and **Admin** roles.

## Repository Structure

```text
CRM/
├── backend/          # Node.js + Express + TypeScript + PostgreSQL + Prisma + Socket.IO
├── employee_app/     # Unified Flutter Android app (Employee & Admin interfaces)
└── docs/             # Architecture and API specifications
```

## Technology Stack

### Backend (`backend/`)
- **Runtime & Framework:** Node.js, Express.js, TypeScript
- **Database & ORM:** PostgreSQL, Prisma ORM
- **Authentication:** JWT + bcrypt
- **Real-time:** Socket.IO

### Mobile App (`employee_app/`)
- **Framework:** Flutter (Android target)
- **Architecture:** Clean Architecture + Feature-based structure
- **State Management:** Riverpod (`flutter_riverpod`)
- **Navigation:** GoRouter (`go_router`)
- **Networking & Real-time:** Dio (`dio`), Socket.IO Client (`socket_io_client`)
- **Secure Storage:** `flutter_secure_storage`

## Documentation

- [Architecture Overview](docs/architecture.md)
- [API & Realtime Overview](docs/api-overview.md)

## Quick Start

### 1. Backend (`backend/`)
The backend listens on `0.0.0.0:4000` by default (configurable via `HOST` and `PORT` in `.env`).

```powershell
cd backend
Copy-Item .env.example .env
npm install
npx prisma generate
npx prisma migrate deploy
npm run dev
```

Verify health locally:
```powershell
curl http://127.0.0.1:4000/api/v1/health
```

### 2. Flutter App (`employee_app/`)

#### Android Emulator (Default: `10.0.2.2:4000`)
```powershell
cd employee_app
flutter pub get
flutter run
```

#### Physical Android Device (Same Wi-Fi Network)
Find your Windows PC's Wi-Fi IPv4 address (`ipconfig`), then pass `API_HOST`:
```powershell
cd employee_app
flutter run --dart-define=API_HOST=<WINDOWS_PC_IPV4> --dart-define=API_PORT=4000
```
This configures:
- REST API: `http://<WINDOWS_PC_IPV4>:4000/api/v1`
- Socket.IO: `http://<WINDOWS_PC_IPV4>:4000`

*(Debug Android builds allow cleartext HTTP via `android/app/src/debug/res/xml/network_security_config.xml`; release builds enforce HTTPS via `android/app/src/main/res/xml/network_security_config.xml`.)*

#### Windows Firewall Requirement for Physical Devices
Do **not** disable Windows Defender Firewall. Instead, allow inbound TCP traffic on port `4000` from an elevated (Administrator) PowerShell:
```powershell
New-NetFirewallRule -DisplayName "CRM Backend Port 4000" -Direction Inbound -Protocol TCP -LocalPort 4000 -Action Allow
```

#### Production / HTTPS Overrides
```powershell
flutter build apk --release --dart-define=APP_ENV=production --dart-define=API_BASE_URL=https://api.example.com/api/v1 --dart-define=SOCKET_URL=https://api.example.com
```
