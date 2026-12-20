# CRM Android App

Single Flutter Android app for CRM employees and administrators. Role-based
navigation uses the authenticated account role; the app does not provide a
separate web or admin application.

## Employee screens

- Dashboard with live metrics, recent leads, quick actions and notifications.
- Leads list and lead details, including call logging and lead history.
- Calls and call history, including dialer launch and outcome logging.
- Customers, follow-ups, tasks, notifications and profile.

## Admin screens

- Dashboard and management navigation.
- Employee management, including employee creation and activation.
- Lead management and employee assignment.
- Call activity and recording upload, playback and deletion.
- Reports, reviews and follow-up monitoring.

All data screens use the authenticated backend API and show loading, empty and
error states. Call recording selection uses Android's system file picker; the
app does not request microphone or broad storage permissions.

## Run on a physical Android device

From the CRM workspace, get the laptop's Wi-Fi IPv4 address with `ipconfig`.
The phone and laptop must be on the same network, and the backend must be
reachable on port 4000.

```powershell
cd employee_app
flutter pub get
flutter run -d <DEVICE_ID> --dart-define=API_HOST=<LAPTOP_WIFI_IPV4> --dart-define=API_PORT=4000
```

For emulator use, omit `API_HOST`; the default `10.0.2.2` targets the
development computer from the Android emulator.

## Validation

```powershell
flutter analyze
flutter test
flutter build apk --debug
```
