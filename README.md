# Rise Relay

**One wake-up time. A whole relay of reminders.**

Rise Relay is a playful alarm clock for people who want a little more help getting up. Set the time you actually need to wake up, and the app builds a configurable sequence of alarms around it. Each reminder hands off to the next until the main alarm time arrives.

## The idea

Say you need to be up at **6:00 AM**. Set three nudges, five minutes apart, before the main alarm and Rise Relay lays out:

**5:45 → 5:50 → 5:55 → 6:00**

You can place nudges before the main alarm, after it as backups, or on both sides. Choose how many reminders to add and how far apart they should be. Set an alarm once or repeat it on selected days.

The goal is to make waking up feel a little more encouraging and a little less like a battle. Alarms can have friendly names and a colorful sequence preview, with room for more personality as the app grows.

## Product direction

The full app is intended to include the familiar alarm-clock essentials alongside the relay feature:

- Multiple alarms with custom labels and repeat days
- Configurable snooze, sound, and vibration
- Reliable scheduling that survives app closure and device restart
- Clear permission guidance and a useful fallback when precise scheduling is unavailable
- Optional wake-up challenges and playful themes

The alarm sequence is the heart of Rise Relay. Each alarm stays easy to understand and quick to edit, while the app handles the extra reminders for you.

## Current status

This repository contains the first Flutter UI prototype for iOS, Android, and web. It currently supports:

- Viewing, adding, editing, enabling, and disabling alarm plans
- Choosing a wake time and repeat days
- Setting nudges before or after the main time, with configurable spacing and count
- Previewing the resulting sequence as you edit it

Alarm plans are currently held in memory. They do not yet persist after the app closes, and the prototype does not schedule alarms or play sounds. Persistent storage and native alarm scheduling are the next implementation steps: Android exact alarms and Apple AlarmKit, with a notification fallback where appropriate.

## Run locally

Install Flutter, then run:

```sh
flutter pub get
flutter run
```

The sequence rules live in `lib/alarm_plan.dart`; the current app interface is in `lib/main.dart`.
