import 'package:shared_preferences/shared_preferences.dart';
import '../config/msm_isolation_config.dart';

class MsmCohostAccessService {
  static const String _defaultPin = '2026';

  static Future<bool> isMasterLocked() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(MsmIsolationConfig.cohostPrefsKey) ?? true;
  }

  static Future<void> setPin(String newPin) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(MsmIsolationConfig.cohostPinKey, newPin.trim());
  }

  static Future<bool> unlockMaster(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final savedPin = prefs.getString(MsmIsolationConfig.cohostPinKey) ?? _defaultPin;
    if (pin.trim() != savedPin) return false;
    await prefs.setBool(MsmIsolationConfig.cohostPrefsKey, false);
    return true;
  }

  static Future<void> lockMaster() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(MsmIsolationConfig.cohostPrefsKey, true);
  }
}
