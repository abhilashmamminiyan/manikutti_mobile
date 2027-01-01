import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists and schedules daily local Android reminders for Saving 365 using
/// the native `com.abhilash.manikutti/saving365_reminder` MethodChannel
/// (zero extra pub packages required).
class Saving365ReminderService extends ChangeNotifier {
  Saving365ReminderService._();

  static final Saving365ReminderService instance = Saving365ReminderService._();

  static const MethodChannel _channel = MethodChannel(
    'com.abhilash.manikutti/saving365_reminder',
  );

  static const String _enabledKey = 'v1_saving_365_reminder_enabled';
  static const String _hourKey = 'v1_saving_365_reminder_hour';
  static const String _minuteKey = 'v1_saving_365_reminder_minute';

  bool _enabled = false;
  int _hour = 20;
  int _minute = 0;

  bool get isEnabled => _enabled;
  int get hour => _hour;
  int get minute => _minute;

  String get formattedTime {
    final period = _hour >= 12 ? 'PM' : 'AM';
    final displayHour = _hour == 0 ? 12 : (_hour > 12 ? _hour - 12 : _hour);
    final min = _minute.toString().padLeft(2, '0');
    return '$displayHour:$min $period';
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_enabledKey) ?? false;
    _hour = (prefs.getInt(_hourKey) ?? 20).clamp(0, 23);
    _minute = (prefs.getInt(_minuteKey) ?? 0).clamp(0, 59);
    notifyListeners();
  }

  Future<bool> enableDaily({required int hour, required int minute}) async {
    final safeHour = hour.clamp(0, 23);
    final safeMinute = minute.clamp(0, 59);

    bool granted = true;
    try {
      final result = await _channel.invokeMethod<bool>('requestPermission');
      granted = result ?? true;
    } on MissingPluginException {
      granted = true;
    } catch (_) {
      granted = false;
    }

    if (!granted) return false;

    try {
      await _channel.invokeMethod<bool>('scheduleDaily', {
        'hour': safeHour,
        'minute': safeMinute,
      });
    } on MissingPluginException {
      // Safe on tests / non-Android platforms
    }

    _enabled = true;
    _hour = safeHour;
    _minute = safeMinute;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, true);
    await prefs.setInt(_hourKey, safeHour);
    await prefs.setInt(_minuteKey, safeMinute);
    notifyListeners();
    return true;
  }

  Future<void> disable() async {
    try {
      await _channel.invokeMethod<bool>('cancel');
    } on MissingPluginException {
      // Safe on tests / non-Android platforms
    }

    _enabled = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, false);
    notifyListeners();
  }

  Future<void> sendTestNotification({
    required String title,
    required String body,
  }) async {
    try {
      await _channel.invokeMethod<bool>('requestPermission');
      await _channel.invokeMethod<bool>('sendTest', {
        'title': title,
        'body': body,
      });
    } on MissingPluginException {
      // Safe on tests / non-Android platforms
    }
  }
}
