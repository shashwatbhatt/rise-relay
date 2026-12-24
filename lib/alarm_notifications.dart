import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter/services.dart';
import 'package:flutter_alarmkit/flutter_alarmkit.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'alarm_plan.dart';

typedef AlarmTapHandler =
    void Function(String alarmId, WakeChallenge challenge);

class AlarmNotifications {
  AlarmNotifications._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static final FlutterAlarmkit _alarmKit = FlutterAlarmkit();
  static AlarmTapHandler? _onAlarmTap;
  static String? _launchPayload;
  static String? _launchActionId;
  static bool _initialized = false;
  static final Map<String, AlarmPlan> _alarmsById = {};

  static void setTapHandler(AlarmTapHandler handler) => _onAlarmTap = handler;

  static String? takeLaunchPayload() {
    final payload = _launchPayload;
    _launchPayload = null;
    return payload;
  }

  static String? takeLaunchActionId() {
    final actionId = _launchActionId;
    _launchActionId = null;
    return actionId;
  }

  static Future<void> initialize() async {
    if (kIsWeb || _initialized) return;
    tz_data.initializeTimeZones();
    try {
      final timezone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('UTC'));
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    final darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: [
        DarwinNotificationCategory(
          'rise_relay_alarm',
          actions: [
            DarwinNotificationAction.plain(
              'snooze',
              'Snooze',
              options: {DarwinNotificationActionOption.foreground},
            ),
            DarwinNotificationAction.plain('awake', "I'm up"),
          ],
        ),
      ],
    );
    await _plugin.initialize(
      settings: InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      ),
      onDidReceiveNotificationResponse: _handleResponse,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _launchPayload = launch?.notificationResponse?.payload;
      _launchActionId = launch?.notificationResponse?.actionId;
    }
    _initialized = true;
  }

  static Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    await initialize();
    var notificationsAllowed = true;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      notificationsAllowed =
          await android.requestNotificationsPermission() ?? true;
      await android.requestExactAlarmsPermission();
      await android.requestFullScreenIntentPermission();
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      try {
        notificationsAllowed = await _alarmKit.requestAuthorization();
      } on PlatformException {
        notificationsAllowed = false;
      }
      final notificationPermission =
          await ios.requestPermissions(
            alert: true,
            sound: true,
            badge: false,
          ) ??
          false;
      notificationsAllowed = notificationsAllowed || notificationPermission;
    }
    return notificationsAllowed;
  }

  static Future<String?> sync(
    List<AlarmPlan> alarms, {
    List<AlarmPlan>? previousAlarms,
  }) async {
    if (kIsWeb) return null;
    await initialize();
    final active = alarms.where((item) => item.enabled).toList();
    final previous = previousAlarms ?? const <AlarmPlan>[];
    _alarmsById
      ..clear()
      ..addEntries(alarms.map((alarm) => MapEntry(alarm.id, alarm)));
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        await _trySyncWithAlarmKit(active, previous)) {
      return null;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final pendingCount = active.fold<int>(0, (count, alarm) {
        final sequence = buildRelaySequence(
          mainTime: alarm.time,
          direction: alarm.direction,
          intervalMinutes: alarm.intervalMinutes,
          reminderCount: alarm.reminderCount,
        );
        return count +
            sequence.length * (alarm.days.isEmpty ? 1 : alarm.days.length);
      });
      if (pendingCount > 64) {
        return 'iOS supports up to 64 scheduled notifications. Reduce the number of active alarms or nudges.';
      }
    }
    final currentById = {for (final alarm in alarms) alarm.id: alarm};
    final previousById = {for (final alarm in previous) alarm.id: alarm};
    for (final oldAlarm in previous) {
      final newAlarm = currentById[oldAlarm.id];
      if (newAlarm == null ||
          !newAlarm.enabled ||
          !_samePlan(oldAlarm, newAlarm)) {
        await _cancelPlan(oldAlarm);
      }
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final exactAllowed =
        await android?.canScheduleExactNotifications() ?? false;
    final scheduleMode = exactAllowed
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    for (final alarm in active) {
      final oldAlarm = previousById[alarm.id];
      if (oldAlarm == null ||
          !oldAlarm.enabled ||
          !_samePlan(oldAlarm, alarm)) {
        await _scheduleAlarm(alarm, scheduleMode);
      }
    }
    if (defaultTargetPlatform == TargetPlatform.android && !exactAllowed) {
      return 'Android exact alarm access is off. Rise Relay can still alert you, but the time may be less precise.';
    }
    return null;
  }

  static Future<String?> deliveryNotice() async {
    if (kIsWeb) return null;
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final enabled = await android.areNotificationsEnabled();
      if (enabled == false) {
        return 'Notifications are off. Your alarms are saved but cannot alert you.';
      }
      final exact = await android.canScheduleExactNotifications() ?? false;
      if (!exact) {
        return 'Exact alarm access is off. Your alarms may ring later than scheduled.';
      }
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      final permissions = await ios.checkPermissions();
      if (permissions?.isEnabled == false) {
        return 'Notifications are off. Challenge and muted alarms may not alert; allow notifications to enable every alarm type.';
      }
      try {
        final version = await _alarmKit.getPlatformVersion();
        final major = int.tryParse((version ?? '').split('.').first) ?? 0;
        if (major >= 26 &&
            await _alarmKit.getAuthorizationState() ==
                AlarmAuthorizationState.authorized) {
          return null;
        }
      } on PlatformException {
        // Older iOS releases use the local notification permission below.
      }
    }
    return null;
  }

  static Future<void> testAlarm() async {
    if (kIsWeb) return;
    await initialize();
    final when = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 12));
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final exact = await android?.canScheduleExactNotifications() ?? false;
    await _plugin.zonedSchedule(
      id: _stableId('test:${DateTime.now().microsecondsSinceEpoch}'),
      title: 'Rise Relay test',
      body: 'Your alarm sound and notification are working.',
      scheduledDate: when,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'rise_relay_test',
          'Rise Relay test alarms',
          channelDescription: 'One-time alarm setup checks',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
        ),
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  static Future<bool> _trySyncWithAlarmKit(
    List<AlarmPlan> active,
    List<AlarmPlan> previous,
  ) async {
    try {
      final version = await _alarmKit.getPlatformVersion();
      final major = int.tryParse((version ?? '').split('.').first) ?? 0;
      if (major < 26 ||
          await _alarmKit.getAuthorizationState() !=
              AlarmAuthorizationState.authorized) {
        return false;
      }

      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString('rise_relay_alarmkit_ids');
      final ids = stored == null
          ? <String, String>{}
          : Map<String, String>.from(jsonDecode(stored) as Map);
      final currentById = {for (final alarm in active) alarm.id: alarm};
      final previousById = {for (final alarm in previous) alarm.id: alarm};
      for (final oldAlarm in previous) {
        final newAlarm = currentById[oldAlarm.id];
        if (newAlarm == null || !_samePlan(oldAlarm, newAlarm)) {
          await _cancelAlarmKitPlan(oldAlarm, ids);
          await _cancelPlan(oldAlarm);
        }
      }

      for (final alarm in active) {
        final oldAlarm = previousById[alarm.id];
        if (oldAlarm != null && _samePlan(oldAlarm, alarm)) continue;
        if (!_canUseAlarmKit(alarm)) {
          await _scheduleAlarm(
            alarm,
            AndroidScheduleMode.inexactAllowWhileIdle,
          );
          continue;
        }
        await _scheduleWithAlarmKit(alarm, ids);
      }
      await prefs.setString('rise_relay_alarmkit_ids', jsonEncode(ids));
      return true;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static bool _canUseAlarmKit(AlarmPlan alarm) =>
      alarm.challenge == WakeChallenge.none && alarm.soundEnabled;

  static Future<void> _cancelAlarmKitPlan(
    AlarmPlan alarm,
    Map<String, String> ids,
  ) async {
    final keys = ids.keys
        .where((key) => key.startsWith('${alarm.id}:'))
        .toList();
    for (final key in keys) {
      try {
        await _alarmKit.cancelAlarm(alarmId: ids[key]!);
      } on PlatformException {
        // The local notification fallback is still canceled below.
      }
      ids.remove(key);
    }
  }

  static Future<void> _scheduleWithAlarmKit(
    AlarmPlan alarm,
    Map<String, String> ids,
  ) async {
    final sequence = buildRelaySequence(
      mainTime: alarm.time,
      direction: alarm.direction,
      intervalMinutes: alarm.intervalMinutes,
      reminderCount: alarm.reminderCount,
    );
    for (var i = 0; i < sequence.length; i++) {
      final moment = sequence[i];
      final key = '${alarm.id}:$i';
      final label = moment.isMain ? alarm.label : 'Nudge · ${alarm.label}';
      if (alarm.days.isEmpty) {
        final now = tz.TZDateTime.now(tz.local);
        var anchor = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day,
          alarm.time.hour,
          alarm.time.minute,
        );
        if (!anchor.isAfter(now)) anchor = anchor.add(const Duration(days: 1));
        final mainMinute = alarm.time.hour * 60 + alarm.time.minute;
        final occurrence = anchor.add(
          Duration(minutes: moment.minuteOfDay - mainMinute),
        );
        if (!occurrence.isAfter(now)) continue;
        ids[key] = await _alarmKit.scheduleRecurrentAlarm(
          weekdays: const {},
          hour: moment.time.hour,
          minute: moment.time.minute,
          label: label,
        );
      } else {
        final weekdays = <Weekday>{};
        for (final anchorWeekday in alarm.days) {
          final target = ((anchorWeekday - 1 + moment.dayOffset) % 7) + 1;
          weekdays.add(Weekday.values[target - 1]);
        }
        ids[key] = await _alarmKit.scheduleRecurrentAlarm(
          weekdays: weekdays,
          hour: moment.time.hour,
          minute: moment.time.minute,
          label: label,
        );
      }
    }
  }

  static bool _samePlan(AlarmPlan a, AlarmPlan b) =>
      jsonEncode(a.toJson()) == jsonEncode(b.toJson());

  static Future<void> _cancelPlan(AlarmPlan alarm) async {
    final sequence = buildRelaySequence(
      mainTime: alarm.time,
      direction: alarm.direction,
      intervalMinutes: alarm.intervalMinutes,
      reminderCount: alarm.reminderCount,
    );
    final occurrences = alarm.days.isEmpty
        ? [for (var index = 0; index < sequence.length; index++) index]
        : [
            for (final weekday in alarm.days)
              for (var index = 0; index < sequence.length; index++)
                weekday * 20 + index,
          ];
    for (final occurrence in occurrences) {
      await _plugin.cancel(id: _stableId('${alarm.id}:$occurrence'));
    }
  }

  static Future<void> _scheduleAlarm(
    AlarmPlan alarm,
    AndroidScheduleMode scheduleMode,
  ) async {
    final sequence = buildRelaySequence(
      mainTime: alarm.time,
      direction: alarm.direction,
      intervalMinutes: alarm.intervalMinutes,
      reminderCount: alarm.reminderCount,
    );
    if (alarm.days.isEmpty) {
      final anchor = _nextOneTimeAnchor(alarm);
      final now = tz.TZDateTime.now(tz.local);
      for (var i = 0; i < sequence.length; i++) {
        final moment = sequence[i];
        final date = anchor.add(Duration(minutes: moment.minuteOfDay));
        if (!date.isAfter(now)) continue;
        await _scheduleMoment(
          alarm,
          moment,
          i,
          tz.TZDateTime.from(date, tz.local),
          scheduleMode,
          recurring: false,
        );
      }
      return;
    }

    for (final anchorWeekday in alarm.days) {
      for (var i = 0; i < sequence.length; i++) {
        final moment = sequence[i];
        final targetWeekday = ((anchorWeekday - 1 + moment.dayOffset) % 7) + 1;
        final next = _nextWeeklyMoment(targetWeekday, moment.time);
        await _scheduleMoment(
          alarm,
          moment,
          anchorWeekday * 20 + i,
          next,
          scheduleMode,
          recurring: true,
        );
      }
    }
  }

  static tz.TZDateTime _nextOneTimeAnchor(AlarmPlan alarm) {
    final now = tz.TZDateTime.now(tz.local);
    var anchor = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      alarm.time.hour,
      alarm.time.minute,
    );
    if (!anchor.isAfter(now)) {
      anchor = anchor.add(const Duration(days: 1));
    }
    return anchor;
  }

  static tz.TZDateTime _nextWeeklyMoment(int weekday, TimeOfDay time) {
    final now = tz.TZDateTime.now(tz.local);
    var daysAhead = (weekday - now.weekday + 7) % 7;
    var candidate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day + daysAhead,
      time.hour,
      time.minute,
    );
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 7));
    }
    return candidate;
  }

  static Future<void> _scheduleMoment(
    AlarmPlan alarm,
    RelayMoment moment,
    int occurrence,
    tz.TZDateTime scheduledDate,
    AndroidScheduleMode scheduleMode, {
    required bool recurring,
  }) async {
    final payload = jsonEncode({
      'alarmId': alarm.id,
      'challenge': alarm.challenge.name,
      'label': alarm.label,
      'moment': occurrence,
    });
    final sequence = buildRelaySequence(
      mainTime: alarm.time,
      direction: alarm.direction,
      intervalMinutes: alarm.intervalMinutes,
      reminderCount: alarm.reminderCount,
    );
    final index = sequence.indexOf(moment);
    final title = moment.isMain ? alarm.label : 'A nudge for ${alarm.label}';
    final body = moment.isMain
        ? 'It’s your wake-up time. ${alarm.challenge == WakeChallenge.none ? 'Have a good morning!' : 'A tiny challenge, then you’re up.'}'
        : 'Nudge ${index < sequence.indexWhere((item) => item.isMain) ? index + 1 : index} of ${sequence.length - 1} · ${formatTime(moment.time)}';
    final channelId =
        'rise_relay_${alarm.soundEnabled ? 'sound' : 'silent'}_${alarm.vibrationEnabled ? 'vibrate' : 'still'}';
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        'Rise Relay alarms',
        channelDescription: 'Wake-up alarms and relay reminders',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: true,
        playSound: alarm.soundEnabled,
        enableVibration: alarm.vibrationEnabled,
        actions: const [
          AndroidNotificationAction(
            'snooze',
            'Snooze',
            showsUserInterface: true,
            cancelNotification: true,
          ),
          AndroidNotificationAction(
            'awake',
            "I'm up",
            showsUserInterface: true,
            cancelNotification: true,
          ),
        ],
      ),
      iOS: DarwinNotificationDetails(
        categoryIdentifier: 'rise_relay_alarm',
        presentSound: alarm.soundEnabled,
        presentAlert: true,
        threadIdentifier: 'rise-relay-${alarm.id}',
      ),
    );
    await _plugin.zonedSchedule(
      id: _stableId('${alarm.id}:$occurrence'),
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      notificationDetails: details,
      androidScheduleMode: scheduleMode,
      matchDateTimeComponents: recurring
          ? DateTimeComponents.dayOfWeekAndTime
          : null,
      payload: payload,
    );
  }

  static Future<void> snooze(AlarmPlan alarm) async {
    if (kIsWeb) return;
    await initialize();
    final when = tz.TZDateTime.now(
      tz.local,
    ).add(Duration(minutes: alarm.snoozeMinutes));
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final exactAllowed =
        await android?.canScheduleExactNotifications() ?? false;
    await _plugin.zonedSchedule(
      id: _stableId('snooze:${alarm.id}:${Random().nextInt(0x7fffffff)}'),
      title: alarm.label,
      body: 'Snoozed for ${alarm.snoozeMinutes} minutes. You’ve got this.',
      scheduledDate: when,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'rise_relay_snooze',
          'Rise Relay snoozes',
          channelDescription: 'Snoozed wake-up alarms',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          playSound: alarm.soundEnabled,
          enableVibration: alarm.vibrationEnabled,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: alarm.soundEnabled,
        ),
      ),
      androidScheduleMode: exactAllowed
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: jsonEncode({
        'alarmId': alarm.id,
        'challenge': alarm.challenge.name,
        'label': alarm.label,
        'moment': 'snooze',
      }),
    );
  }

  static void _handleResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null) return;
    final data = _decode(payload);
    if (data == null) return;
    final id = data['alarmId'] as String?;
    if (id == null) return;
    if (response.actionId == 'snooze') {
      final alarm = _alarmsById[id];
      if (alarm != null) snooze(alarm);
      return;
    }
    final challenge = WakeChallenge.values.firstWhere(
      (item) => item.name == data['challenge'],
      orElse: () => WakeChallenge.none,
    );
    _onAlarmTap?.call(id, challenge);
  }

  static Map<String, dynamic>? decodePayload(String payload) =>
      _decode(payload);

  static Map<String, dynamic>? _decode(String payload) {
    try {
      return jsonDecode(payload) as Map<String, dynamic>;
    } on FormatException {
      return null;
    }
  }

  static int _stableId(String text) {
    var hash = 0x811c9dc5;
    for (final unit in text.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }
}
