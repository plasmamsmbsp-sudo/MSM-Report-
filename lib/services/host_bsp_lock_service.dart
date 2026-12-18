import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HostBspLockService {
  static const _kHideBsp = 'msm_host_hide_bsp_v1';
  static const _kPinHash = 'msm_host_pin_hash_v1';
  static const _kSalt = 'kencana_msm_host_salt_v1';

  // Ganti hash awal sesuai kebutuhan internal (contoh ini untuk SHA-256 dari PIN awal host).
  static String _hashPin(String pin) {
    final bytes = utf8.encode('$_kSalt:${pin.trim()}');
    return sha256.convert(bytes).toString();
  }

  static Future<void> ensureInitialized({String defaultHostPin = '9901'}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey(_kHideBsp)) {
      await prefs.setBool(_kHideBsp, true); // Default: BSP disembunyikan/dikunci
    }
    if (!prefs.containsKey(_kPinHash)) {
      await prefs.setString(_kPinHash, _hashPin(defaultHostPin));
    }
  }

  static Future<bool> isBspHidden() async {
    await ensureInitialized();
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kHideBsp) ?? true;
  }

  static Future<bool> verifyHostPin(String pin) async {
    await ensureInitialized();
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_kPinHash);
    if (saved == null || saved.isEmpty) return false;
    return _hashPin(pin) == saved;
  }

  static Future<bool> setBspHidden({
    required String hostPin,
    required bool hideBsp,
  }) async {
    final ok = await verifyHostPin(hostPin);
    if (!ok) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kHideBsp, hideBsp);
    return true;
  }

  static Future<bool> changeHostPin({
    required String currentPin,
    required String newPin,
  }) async {
    if (newPin.trim().length < 4) return false;
    final ok = await verifyHostPin(currentPin);
    if (!ok) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPinHash, _hashPin(newPin));
    return true;
  }

  static bool containsBspLabel(String? value) {
    if (value == null || value.trim().isEmpty) return false;
    return value.toUpperCase().contains('BSP');
  }

  static List<String> filterStrings(List<String> items, {required bool hideBsp}) {
    if (!hideBsp) return List<String>.from(items);
    return items.where((e) => !containsBspLabel(e)).toList();
  }
}
