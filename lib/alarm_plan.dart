import 'package:flutter/material.dart';

enum RelayDirection { before, after, both }

class AlarmPlan {
  const AlarmPlan({
    required this.id,
    required this.label,
    required this.time,
    required this.days,
    required this.direction,
    required this.intervalMinutes,
    required this.reminderCount,
    this.snoozeMinutes = 5,
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.challenge = WakeChallenge.none,
    this.enabled = true,
  });

  final String id;
  final String label;
  final TimeOfDay time;
  final Set<int> days; // DateTime weekday: Monday = 1 ... Sunday = 7.
  final RelayDirection direction;
  final int intervalMinutes;
  final int reminderCount;
  final int snoozeMinutes;
  final bool soundEnabled;
  final bool vibrationEnabled;
  final WakeChallenge challenge;
  final bool enabled;

  AlarmPlan copyWith({
    String? label,
    TimeOfDay? time,
    Set<int>? days,
    RelayDirection? direction,
    int? intervalMinutes,
    int? reminderCount,
    int? snoozeMinutes,
    bool? soundEnabled,
    bool? vibrationEnabled,
    WakeChallenge? challenge,
    bool? enabled,
  }) => AlarmPlan(
    id: id,
    label: label ?? this.label,
    time: time ?? this.time,
    days: days ?? this.days,
    direction: direction ?? this.direction,
    intervalMinutes: intervalMinutes ?? this.intervalMinutes,
    reminderCount: reminderCount ?? this.reminderCount,
    snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
    soundEnabled: soundEnabled ?? this.soundEnabled,
    vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
    challenge: challenge ?? this.challenge,
    enabled: enabled ?? this.enabled,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'minuteOfDay': time.hour * 60 + time.minute,
    'days': days.toList()..sort(),
    'direction': direction.name,
    'intervalMinutes': intervalMinutes,
    'reminderCount': reminderCount,
    'snoozeMinutes': snoozeMinutes,
    'soundEnabled': soundEnabled,
    'vibrationEnabled': vibrationEnabled,
    'challenge': challenge.name,
    'enabled': enabled,
  };

  factory AlarmPlan.fromJson(Map<String, dynamic> json) {
    final minuteOfDay = (json['minuteOfDay'] as num?)?.toInt() ?? 360;
    return AlarmPlan(
      id:
          json['id'] as String? ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      label: json['label'] as String? ?? 'Wake up',
      time: TimeOfDay(hour: minuteOfDay ~/ 60, minute: minuteOfDay % 60),
      days: (json['days'] as List<dynamic>? ?? const <dynamic>[])
          .map((day) => (day as num).toInt())
          .toSet(),
      direction: RelayDirection.values.firstWhere(
        (value) => value.name == json['direction'],
        orElse: () => RelayDirection.before,
      ),
      intervalMinutes: (json['intervalMinutes'] as num?)?.toInt() ?? 5,
      reminderCount: (json['reminderCount'] as num?)?.toInt() ?? 3,
      snoozeMinutes: (json['snoozeMinutes'] as num?)?.toInt() ?? 5,
      soundEnabled: json['soundEnabled'] as bool? ?? true,
      vibrationEnabled: json['vibrationEnabled'] as bool? ?? true,
      challenge: WakeChallenge.values.firstWhere(
        (value) => value.name == json['challenge'],
        orElse: () => WakeChallenge.none,
      ),
      enabled: json['enabled'] as bool? ?? true,
    );
  }
}

enum WakeChallenge { none, quickTap, math }

class RelayMoment {
  const RelayMoment({required this.minuteOfDay, required this.isMain});
  final int minuteOfDay;
  final bool isMain;

  int get dayOffset => minuteOfDay ~/ 1440;
  TimeOfDay get time {
    final minute = ((minuteOfDay % 1440) + 1440) % 1440;
    return TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
  }
}

class UpcomingRelayEvent {
  const UpcomingRelayEvent({
    required this.alarm,
    required this.moment,
    required this.when,
    required this.sequenceIndex,
    required this.sequenceLength,
  });

  final AlarmPlan alarm;
  final RelayMoment moment;
  final DateTime when;
  final int sequenceIndex;
  final int sequenceLength;
}

UpcomingRelayEvent? findNextRelayEvent(
  Iterable<AlarmPlan> alarms, {
  DateTime? now,
}) {
  final current = now ?? DateTime.now();
  UpcomingRelayEvent? next;
  for (final alarm in alarms.where((item) => item.enabled)) {
    final sequence = buildRelaySequence(
      mainTime: alarm.time,
      direction: alarm.direction,
      intervalMinutes: alarm.intervalMinutes,
      reminderCount: alarm.reminderCount,
    );
    final mainMinute = alarm.time.hour * 60 + alarm.time.minute;
    final firstDay =
        alarm.days.isEmpty &&
            !DateTime(
              current.year,
              current.month,
              current.day,
              alarm.time.hour,
              alarm.time.minute,
            ).isAfter(current)
        ? 1
        : 0;
    for (var day = firstDay; day <= 7; day++) {
      final date = DateTime(current.year, current.month, current.day + day);
      if (alarm.days.isNotEmpty && !alarm.days.contains(date.weekday)) continue;
      final main = DateTime(
        date.year,
        date.month,
        date.day,
        alarm.time.hour,
        alarm.time.minute,
      );
      for (var index = 0; index < sequence.length; index++) {
        final moment = sequence[index];
        final when = main.add(
          Duration(minutes: moment.minuteOfDay - mainMinute),
        );
        if (!when.isAfter(current)) continue;
        if (next == null || when.isBefore(next.when)) {
          next = UpcomingRelayEvent(
            alarm: alarm,
            moment: moment,
            when: when,
            sequenceIndex: index,
            sequenceLength: sequence.length,
          );
        }
      }
      if (alarm.days.isEmpty) break;
    }
  }
  return next;
}

/// Expands a single wake time into its ordered reminder sequence.
/// Counts refer to reminders on each selected side, in addition to the main alarm.
List<RelayMoment> buildRelaySequence({
  required TimeOfDay mainTime,
  required RelayDirection direction,
  required int intervalMinutes,
  required int reminderCount,
}) {
  if (intervalMinutes < 1 || reminderCount < 0) {
    throw ArgumentError(
      'Interval must be positive and count cannot be negative.',
    );
  }
  final main = mainTime.hour * 60 + mainTime.minute;
  final result = <RelayMoment>[];
  if (direction == RelayDirection.before || direction == RelayDirection.both) {
    for (var i = reminderCount; i >= 1; i--) {
      result.add(
        RelayMoment(minuteOfDay: main - i * intervalMinutes, isMain: false),
      );
    }
  }
  result.add(RelayMoment(minuteOfDay: main, isMain: true));
  if (direction == RelayDirection.after || direction == RelayDirection.both) {
    for (var i = 1; i <= reminderCount; i++) {
      result.add(
        RelayMoment(minuteOfDay: main + i * intervalMinutes, isMain: false),
      );
    }
  }
  return result;
}

String formatTime(TimeOfDay time) {
  final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
  return '$hour:${time.minute.toString().padLeft(2, '0')} ${time.period == DayPeriod.am ? 'AM' : 'PM'}';
}

const weekdayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String describeDays(Set<int> days) {
  if (days.length == 7) return 'Every day';
  if (days.isEmpty) return 'One time';
  if (days.length == 5 && !days.contains(6) && !days.contains(7))
    return 'Weekdays';
  if (days.length == 2 && days.contains(6) && days.contains(7))
    return 'Weekends';
  final ordered = days.toList()..sort();
  return ordered.map((day) => weekdayNames[day - 1]).join(' · ');
}
