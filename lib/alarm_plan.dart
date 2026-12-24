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
    this.enabled = true,
  });

  final String id;
  final String label;
  final TimeOfDay time;
  final Set<int> days; // DateTime weekday: Monday = 1 ... Sunday = 7.
  final RelayDirection direction;
  final int intervalMinutes;
  final int reminderCount;
  final bool enabled;

  AlarmPlan copyWith({
    String? label,
    TimeOfDay? time,
    Set<int>? days,
    RelayDirection? direction,
    int? intervalMinutes,
    int? reminderCount,
    bool? enabled,
  }) => AlarmPlan(
    id: id,
    label: label ?? this.label,
    time: time ?? this.time,
    days: days ?? this.days,
    direction: direction ?? this.direction,
    intervalMinutes: intervalMinutes ?? this.intervalMinutes,
    reminderCount: reminderCount ?? this.reminderCount,
    enabled: enabled ?? this.enabled,
  );
}

class RelayMoment {
  const RelayMoment({required this.minuteOfDay, required this.isMain});
  final int minuteOfDay;
  final bool isMain;

  TimeOfDay get time => TimeOfDay(hour: minuteOfDay ~/ 60, minute: minuteOfDay % 60);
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
    throw ArgumentError('Interval must be positive and count cannot be negative.');
  }
  final main = mainTime.hour * 60 + mainTime.minute;
  final result = <RelayMoment>[];
  if (direction == RelayDirection.before || direction == RelayDirection.both) {
    for (var i = reminderCount; i >= 1; i--) {
      result.add(RelayMoment(minuteOfDay: main - i * intervalMinutes, isMain: false));
    }
  }
  result.add(RelayMoment(minuteOfDay: main, isMain: true));
  if (direction == RelayDirection.after || direction == RelayDirection.both) {
    for (var i = 1; i <= reminderCount; i++) {
      result.add(RelayMoment(minuteOfDay: main + i * intervalMinutes, isMain: false));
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
  if (days.length == 5 && !days.contains(6) && !days.contains(7)) return 'Weekdays';
  if (days.length == 2 && days.contains(6) && days.contains(7)) return 'Weekends';
  final ordered = days.toList()..sort();
  return ordered.map((day) => weekdayNames[day - 1]).join(' · ');
}
