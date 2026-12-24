# Rise Relay

A playful alarm app concept built as one Flutter project for iOS and Android.

## Current slice

- Alarm list with enable/disable controls
- Alarm editor for wake time, repeat days, and a sequence of nudges before or after the main time
- Live sequence preview (for example, 5:45 → 5:50 → 5:55 → 6:00)
- Pure Dart sequence builder in `lib/alarm_plan.dart`

This first slice is a UI prototype: alarm plans are held in memory and do not yet ring or persist after closing the app. The next implementation step is durable storage and the platform alarm adapters (Android exact alarms and iOS AlarmKit, with a notification fallback where needed).

## Run

Install Flutter, then run `flutter pub get` and `flutter run` from this folder.
