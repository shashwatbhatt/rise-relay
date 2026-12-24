import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'alarm_plan.dart';

class AlarmRepository {
  static const _alarmsKey = 'rise_relay.alarms.v1';
  static const _themeKey = 'rise_relay.theme.v1';
  static const _onboardingKey = 'rise_relay.onboarding.v1';
  static const _permissionIntroKey = 'rise_relay.permission_intro.v1';

  Future<List<AlarmPlan>> loadAlarms() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_alarmsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(AlarmPlan.fromJson)
          .toList();
    } on FormatException {
      return [];
    }
  }

  Future<void> saveAlarms(List<AlarmPlan> alarms) async {
    final preferences = await SharedPreferences.getInstance();
    final json = jsonEncode(alarms.map((alarm) => alarm.toJson()).toList());
    await preferences.setString(_alarmsKey, json);
  }

  Future<String> loadTheme() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_themeKey) ?? 'lime';
  }

  Future<void> saveTheme(String theme) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_themeKey, theme);
  }

  Future<bool> hasSeenOnboarding() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_onboardingKey) ?? false;
  }

  Future<void> markOnboardingSeen() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_onboardingKey, true);
  }

  Future<bool> hasExplainedPermissions() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_permissionIntroKey) ?? false;
  }

  Future<void> markPermissionsExplained() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_permissionIntroKey, true);
  }
}
