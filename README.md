# Rise Relay

**One wake-up time. A whole relay of reminders.**

Rise Relay is a playful alarm clock for anyone who wants a gentler, more configurable way to wake up. Set the time you need to be up and the app automatically schedules a sequence of nudges around it. Each reminder passes the baton to the next until your main alarm.

## How the relay works

Ever open your clock app and set **5:45, 5:50, 5:55, and 6:00** one by one because a single alarm doesn’t feel like enough? That familiar night-before routine means creating and checking four separate alarms just to get up at six. Rise Relay lets you set the wake-up time once and builds the reminders for you.

Need to wake up at **6:00 AM**? Choose three nudges, five minutes apart, before the main alarm:

**5:45 → 5:50 → 5:55 → 6:00**

Put nudges before the main alarm, after it as backups, or on both sides. Pick the number of nudges and the minutes between them. Alarms can run once or repeat on selected days, and each one can have its own friendly label.

## Features

- Create, edit, enable, disable, and delete multiple alarms
- Configure a relay before, after, or on both sides of the main wake-up time
- Choose the number and spacing of nudges, with a live sequence preview
- Repeat on any weekdays, weekends, every day, or once
- Set sound, vibration, and snooze length per alarm
- Optional quick-tap and mental-math wake-up challenges
- A skippable, replayable 30-second first-run tour
- Four colorful looks: Lime Light, Peach Sunrise, Blue Sky, and Dream Pop
- Save alarm plans and appearance on the device
- A test alarm and a visible warning when Android alert permissions can affect timing
- Schedule local alarms that remain available after the app closes; Android scheduling is restored after device restart
- Show alarm reminders on the Android lock screen when system permission allows
- Use Apple AlarmKit for eligible alarms on iOS 26 and later, with notification scheduling on older iOS releases
- Offer a notification fallback when Android exact-alarm access is unavailable

## Platform notes

Mobile alarm reminders are scheduled locally on the device. Android can use exact alarms when the user grants the system access; otherwise Rise Relay schedules an inexact notification and shows a timing warning. iOS 26 and later can use AlarmKit for standard sound-enabled alarms; alarms with a wake challenge or muted sound use scheduled notifications. Older iOS releases use scheduled notifications and follow the system's alert, sound, Focus, and lock-screen settings. iPhone vibration follows system alarm settings.

The web build is useful for trying the interface and saving plans in that browser, but browsers do not provide the same dependable background alarm scheduling as the mobile apps. Use Android or iOS for alarms that need to ring when Rise Relay is closed.

## Run locally

Install Flutter, then run:

```sh
flutter pub get
flutter run
```

The relay sequence and alarm settings are in `lib/alarm_plan.dart`, notification scheduling is in `lib/alarm_notifications.dart`, local storage is in `lib/alarm_repository.dart`, and the app interface is in `lib/main.dart`.

## Project status

Rise Relay is an early Flutter app for Android, iOS, and web. Before a store release, the AlarmKit Live Activity widget target must be added to the iOS Xcode project, then native alarm flows should be exercised on current Android and iPhone devices. The app also needs final store artwork, privacy details, and release signing setup.
