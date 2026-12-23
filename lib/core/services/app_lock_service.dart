import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Optional 4-digit PIN lock stored securely on-device.
///
/// Uses `FlutterSecureStorage` with a `SharedPreferences` fallback so it works
/// reliably across devices while staying simple and offline-first.
class AppLockService extends ChangeNotifier {
  AppLockService._();

  static final AppLockService instance = AppLockService._();

  static const String _enabledKey = 'v1_pin_lock_enabled';
  static const String _pinKey = 'v1_pin_code';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  bool _skipSecureStorageForTesting = false;

  bool _enabled = false;
  String? _pin;
  bool _unlocked = true;

  bool get isEnabled => _enabled;
  bool get hasPin => _pin != null && _pin!.length == 4;
  bool get isLocked => _enabled && hasPin && !_unlocked;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_enabledKey) ?? false;

    String? savedPin;
    if (!_skipSecureStorageForTesting) {
      try {
        savedPin = await _secureStorage.read(key: _pinKey);
      } catch (_) {
        savedPin = null;
      }
    }
    savedPin ??= prefs.getString(_pinKey);
    _pin = savedPin;

    // Require PIN on cold app start when enabled.
    _unlocked = !(_enabled && hasPin);
    notifyListeners();
  }

  Future<void> setPin(String pin) async {
    if (pin.length != 4 || int.tryParse(pin) == null) {
      throw ArgumentError('PIN must be exactly 4 digits');
    }

    _pin = pin;
    _enabled = true;
    _unlocked = true;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, true);
    if (_skipSecureStorageForTesting) {
      await prefs.setString(_pinKey, pin);
      return;
    }
    try {
      await _secureStorage.write(key: _pinKey, value: pin);
      await prefs.remove(_pinKey);
    } catch (_) {
      await prefs.setString(_pinKey, pin);
    }
  }

  bool verifyPin(String input) {
    if (!hasPin) return true;
    final matched = input == _pin;
    if (matched) {
      _unlocked = true;
      notifyListeners();
    }
    return matched;
  }

  void lock() {
    if (!_enabled || !hasPin) return;
    _unlocked = false;
    notifyListeners();
  }

  Future<void> disableLock() async {
    _enabled = false;
    _pin = null;
    _unlocked = true;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, false);
    await prefs.remove(_pinKey);
    if (_skipSecureStorageForTesting) return;
    try {
      await _secureStorage.delete(key: _pinKey);
    } catch (_) {}
  }

  @visibleForTesting
  void resetForTesting({bool skipSecureStorage = false}) {
    _skipSecureStorageForTesting = skipSecureStorage;
    _enabled = false;
    _pin = null;
    _unlocked = true;
    notifyListeners();
  }
}
