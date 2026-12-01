# CHRONOS

CHRONOS is a cross-platform Flutter time, task, and schedule application.

## Architecture

- `lib/main.dart` owns application themes and the named-route table.
- `lib/route_names.dart` defines the canonical route names.
- `lib/theme_controller.dart` exposes the app-wide theme mode.
- `lib/app_store.dart` contains task, event, alarm, user, settings, and chat
  models, plus the local persistence store.
- `lib/notification_service.dart` manages platform notification setup and
  scheduling.
- `lib/copilot_service.dart` communicates with the local Copilot service in
  `copilot-service/`.

## Current data and account behavior

Tasks, events, alarms, profile settings, theme selection, countdown state, and
assistant conversation history are persisted on the device with
`shared_preferences`. This is local app storage, not a cloud database or
encrypted credential store. It does not sync between devices.

The login and signup screens currently provide validated UI flows only. They
do not authenticate users or create secure accounts. The saved profile is a
local profile, not an authenticated user identity.

Task completion timestamps are stored for future productivity reporting.
Analytics charts and several productivity metrics still use demonstration
data; they should not be treated as measured user history.

## Copilot assistant

The assistant connects to the Node service in `copilot-service/`. Start that
service separately and authenticate Copilot through its supported local
authentication flow. The app does not bundle Copilot credentials. CHRONOS data
is included in requests only when AI Suggestions is enabled; the assistant
provides advice and cannot modify tasks or events.

## Notifications and platform limits

Local notifications are configured through the Flutter notification plugin.
Delivery and exact-alarm behavior depend on OS permissions and platform
restrictions. Web reminders can run only while the app tab is open; browser
background delivery after closing the tab is not supported by the current
implementation.

## Run and verify

```sh
flutter pub get
flutter analyze
flutter test
```

The Vercel deployment serves the prebuilt Flutter web bundle from `build/web`.
After changing the app, run `flutter build web --release` before pushing so the
hosted preview includes the updated UI.

Native release builds and notification behavior should be validated on the
target Android/iOS devices with the required platform toolchains and
permissions.
