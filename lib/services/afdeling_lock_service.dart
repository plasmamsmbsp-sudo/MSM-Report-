import 'package:shared_preferences/shared_preferences.dart';
import 'host_bsp_lock_service.dart';

enum AfdelingCode {
  msm('Plasma MSM'),
  bsp('Plasma BSP');

  final String label;
  const AfdelingCode(this.label);
}

class AfdelingLockService {
  static const String _keyBspUnlocked = 'afdeling_bsp_unlocked_v1';

  static Future<void> ensureDefaults() async {
    await HostBspLockService.ensureInitialized();
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey(_keyBspUnlocked)) {
      await prefs.setBool(_keyBspUnlocked, false);
    }
  }

  static Future<bool> isUnlocked(AfdelingCode code) async {
    await ensureDefaults();
    if (code == AfdelingCode.msm) return true;
    final hidden = await HostBspLockService.isBspHidden();
    if (hidden) return false;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyBspUnlocked) ?? false;
  }

  static Future<void> setUnlocked(AfdelingCode code, bool unlocked) async {
    if (code == AfdelingCode.msm) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyBspUnlocked, unlocked);
  }
}
