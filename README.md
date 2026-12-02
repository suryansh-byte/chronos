# CHRONOS

### An AI-Powered Personal Time Management & Productivity System
**Developed by Suryansh Sahu**

CHRONOS is an intelligent time-management application designed to transform
the way people organize their schedules, manage tasks, and utilize their time.
By combining clock utilities, smart scheduling, task management, productivity
analytics, and an intelligent AI assistant into one unified platform, CHRONOS
aims to go beyond traditional productivity applications. Its vision is to
build a personal AI companion that understands users' priorities, helps them
plan their days, optimizes their schedules, and adapts to their changing
routines — making time management smarter, more organized, and effortless.

## Deployment

Try the live app: [https://chronos-tau-seven.vercel.app/](https://chronos-tau-seven.vercel.app/)

## Architecture

- `lib/main.dart` owns application themes and the named-route table.
- `lib/route_names.dart` defines the canonical route names.
- `lib/theme_controller.dart` exposes the app-wide theme mode.
- `lib/app_store.dart` contains task, event, alarm, user, settings, and chat
  models, plus the local persistence store.
- `lib/chronos_ai.dart` provides private, on-device task prioritization,
  deadline handling, productivity summaries, and schedule planning.
- `lib/notification_service.dart` manages platform notification setup and
  scheduling.

## Current data and account behavior

Tasks (including estimated durations), events, alarms, profile settings, theme
selection, countdown state, focus sessions, and assistant conversation history
are persisted on the device with `shared_preferences`. When signed in with
Google, the app syncs these records to the authenticated user's Firestore
account. Records are account-scoped; the first sign-in seeds an empty cloud
account from local data.

Google sign-in is configured through Firebase Authentication. Task, schedule,
and focus analytics use saved activity rather than demonstration records.

## CHRONOS AI

The assistant runs locally in the app; it does not require an AI account,
network service, API key, or separate backend. It can save tasks from supported
natural-language reminders, prioritize saved tasks by deadline and importance,
show today's open tasks, and propose a day plan around saved events and task
duration estimates. Schedule plans are suggestions and do not silently change
calendar events.

The planning engine is deterministic application logic, not a general-purpose
language model. It does not answer arbitrary questions, browse the web, process
voice, or infer unrecorded commitments. Enable Personalized AI Planning in
Profile to let it inspect tasks, events, and focus records on this device;
these records are not sent to an AI service.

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
