import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ops_models.dart';
import 'afdeling_lock_service.dart';
import 'afdeling_registry_service.dart';
import 'host_bsp_lock_service.dart';
import 'storage_service.dart';

class CloudSyncService {
  static const String _envSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envSupabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  static const String _keySupabaseUrl = 'cloud_supabase_url_v1';
  static const String _keySupabaseAnonKey = 'cloud_supabase_anon_key_v1';

  static const String _keyDeviceUserName = 'cloud_device_user_name_v1';
  static const String _keyHostMode = 'cloud_host_mode_v1';
  static const String _keyHostPinHash = 'msm_host_pin_hash_v1';
  static const String _keyHideBsp = 'msm_host_hide_bsp_v1';
  static String lastSyncError = '';

  static String _normalizeUrl(String raw) {
    final cleaned = raw.trim();
    if (cleaned.endsWith('/')) {
      return cleaned.substring(0, cleaned.length - 1);
    }
    return cleaned;
  }

  static Future<String> getCloudUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = (prefs.getString(_keySupabaseUrl) ?? '').trim();
    if (saved.isNotEmpty) return _normalizeUrl(saved);
    return _normalizeUrl(_envSupabaseUrl.trim());
  }

  static Future<String> getAnonKey() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = (prefs.getString(_keySupabaseAnonKey) ?? '').trim();
    if (saved.isNotEmpty) return saved;
    return _envSupabaseAnonKey.trim();
  }

  static Future<void> saveCloudConfig({
    required String url,
    required String anonKey,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySupabaseUrl, _normalizeUrl(url));
    await prefs.setString(_keySupabaseAnonKey, anonKey.trim());
  }

  static Future<void> clearCloudConfig() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keySupabaseUrl);
    await prefs.remove(_keySupabaseAnonKey);
  }

  static Future<String> getDeviceUserName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyDeviceUserName) ?? 'Device MSM';
  }

  static Future<void> saveDeviceUserName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final clean = name.trim();
    await prefs.setString(
      _keyDeviceUserName,
      clean.isEmpty ? 'Device MSM' : clean,
    );
  }

  static Future<bool> isHostMode() async {
    await HostBspLockService.ensureInitialized();
    final prefs = await SharedPreferences.getInstance();
    final hidden = await HostBspLockService.isBspHidden();
    if (hidden) return false;
    return prefs.getBool(_keyHostMode) ?? false;
  }

  static Future<void> setHostPin(String pin) async {
    await HostBspLockService.ensureInitialized();
    final clean = pin.trim();
    if (clean.length != 4) return;
    final prefs = await SharedPreferences.getInstance();
    final currentHash = prefs.getString(_keyHostPinHash);
    if (currentHash == null || currentHash.isEmpty) {
      await HostBspLockService.ensureInitialized(defaultHostPin: clean);
    }
  }

  static Future<void> disableHostMode() async {
    await HostBspLockService.ensureInitialized();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHostMode, false);
    await AfdelingLockService.setUnlocked(AfdelingCode.bsp, false);
    final hash = prefs.getString(_keyHostPinHash);
    if (hash != null && hash.isNotEmpty) {
      await prefs.setBool(_keyHideBsp, true);
    }
  }

  static Future<bool> verifyAndEnableHost(String pin) async {
    await HostBspLockService.ensureInitialized();
    final clean = pin.trim();
    final ok = await HostBspLockService.verifyHostPin(clean);
    if (!ok) return false;
    final setOk = await HostBspLockService.setBspHidden(
      hostPin: clean,
      hideBsp: false,
    );
    if (!setOk) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHostMode, true);
    await AfdelingLockService.setUnlocked(AfdelingCode.bsp, true);
    return true;
  }

  static Future<bool> isMasterDataUnlocked() async => await isHostMode();

  static Future<String> _resolveAfdelingId(String? afdelingId) async {
    if (afdelingId != null && afdelingId.trim().isNotEmpty) {
      return AfdelingRegistryService.normalizeId(afdelingId);
    }
    return AfdelingRegistryService.getActiveAfdelingId();
  }

  static Future<bool> _isAfdelingSyncAllowed(String afdelingId) async {
    final norm = AfdelingRegistryService.normalizeId(afdelingId);
    if (norm != 'bsp') return true;
    await HostBspLockService.ensureInitialized();
    await AfdelingLockService.ensureDefaults();
    final hideBsp = await HostBspLockService.isBspHidden();
    final bspUnlocked = await AfdelingLockService.isUnlocked(AfdelingCode.bsp);
    return !hideBsp && bspUnlocked;
  }

  static Map<String, String> _headers(String key) => {
        'Content-Type': 'application/json',
        'apikey': key,
        'Authorization': 'Bearer $key',
        'Prefer': 'resolution=merge-duplicates,return=minimal',
      };

  static Future<void> _applyMasterMap(
    Map<String, dynamic> raw, {
    required String afdelingId,
  }) async {
    await StorageService.importMasterFromJson(
      json.encode(raw),
      afdelingId: afdelingId,
    );
  }

  static bool _isBspLaporanMap(Map<String, dynamic> map) {
    final text = [
      map['koperasi']?.toString(),
      map['kategoriId']?.toString(),
      map['kategori_id']?.toString(),
      map['catatan']?.toString(),
      map['afdeling']?.toString(),
      map['items']?.toString(),
    ].whereType<String>().join(' ');
    return HostBspLockService.containsBspLabel(text);
  }

  static Map<String, dynamic> _sanitizeMasterMapForMsm(
    Map<String, dynamic> raw,
  ) {
    final copy = Map<String, dynamic>.from(raw);
    List<dynamic> filterList(dynamic v, String Function(dynamic) pick) {
      if (v is! List) return const [];
      return v
          .where((e) => !HostBspLockService.containsBspLabel(pick(e)))
          .toList();
    }

    copy['koperasi'] = filterList(copy['koperasi'], (e) => e?.toString() ?? '');
    copy['mandor'] = filterList(copy['mandor'], (e) => e?.toString() ?? '');
    copy['pemanen'] = filterList(copy['pemanen'], (e) => e?.toString() ?? '');
    copy['blokMaster'] = filterList(
      copy['blokMaster'],
      (e) => e is Map ? (e['kodeBlok']?.toString() ?? e.toString()) : e.toString(),
    );
    copy['kategori'] = filterList(
      copy['kategori'],
      (e) => e is Map ? (e['nama']?.toString() ?? e.toString()) : e.toString(),
    );
    return copy;
  }

  static Future<bool> pushMasterDataToCloud({String? afdelingId}) async {
    try {
      final url = await getCloudUrl();
      final key = await getAnonKey();
      if (url.isEmpty || key.isEmpty || key == 'TEMPEL_ANON_KEY_DISINI') {
        lastSyncError = 'URL/Key Supabase kosong';
        return false;
      }

      final id = await _resolveAfdelingId(afdelingId);
      final allowed = await _isAfdelingSyncAllowed(id);
      if (!allowed) {
        lastSyncError = 'Push master BSP dikunci Host Utama';
        return false;
      }

      final rawJson = await StorageService.exportMasterToJson(afdelingId: id);
      final decoded = json.decode(rawJson) as Map<String, dynamic>;
      final safePayload =
          id == 'msm' ? _sanitizeMasterMapForMsm(decoded) : decoded;
      safePayload['afdelingId'] = id;

      final endpoint = Uri.parse('$url/rest/v1/laporan_realisasi');
      final res = await http
          .post(
            endpoint,
            headers: _headers(key),
            body: json.encode({
              'id': AfdelingRegistryService.cloudMasterRecordId(id),
              'payload': safePayload,
              'updated_at': DateTime.now().toIso8601String(),
              'is_locked': false,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200 || res.statusCode == 201 || res.statusCode == 204) {
        lastSyncError = '';
        return true;
      }
      lastSyncError = 'HTTP ${res.statusCode}: ${res.body}';
      return false;
    } catch (e) {
      lastSyncError = e.toString();
      return false;
    }
  }

  static Future<bool> pushLaporanToCloud(
    RealisasiLaporan lap, {
    String? afdelingId,
  }) async {
    try {
      final url = await getCloudUrl();
      final key = await getAnonKey();
      if (url.isEmpty || key.isEmpty || key == 'TEMPEL_ANON_KEY_DISINI') {
        lastSyncError = 'URL/Key Supabase kosong';
        return false;
      }

      final id = await _resolveAfdelingId(afdelingId);
      final allowed = await _isAfdelingSyncAllowed(id);
      final lapMap = lap.toMap()..['afdelingId'] = id;
      if (!allowed || (id == 'msm' && _isBspLaporanMap(lapMap))) {
        lastSyncError = 'Push laporan dikunci / tidak sesuai Afdeling';
        return false;
      }

      final endpoint = Uri.parse('$url/rest/v1/laporan_realisasi');
      final res = await http
          .post(
            endpoint,
            headers: _headers(key),
            body: json.encode({
              'id': lap.id,
              'payload': lapMap,
              'updated_at': lap.updatedAtIso,
              'is_locked': lap.isLockedByHost,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200 || res.statusCode == 201 || res.statusCode == 204) {
        lastSyncError = '';
        return true;
      }
      lastSyncError = 'HTTP ${res.statusCode}: ${res.body}';
      return false;
    } catch (e) {
      lastSyncError = e.toString();
      return false;
    }
  }

  static Future<bool> deleteLaporanFromCloud(
    String id, {
    String? afdelingId,
  }) async {
    try {
      final url = await getCloudUrl();
      final key = await getAnonKey();
      if (url.isEmpty || key.isEmpty || key == 'TEMPEL_ANON_KEY_DISINI') {
        lastSyncError = 'URL/Key Supabase kosong';
        return false;
      }

      final afdId = await _resolveAfdelingId(afdelingId);
      if (!await _isAfdelingSyncAllowed(afdId)) {
        lastSyncError = 'Hapus laporan di cloud dikunci Host Utama';
        return false;
      }

      final endpoint = Uri.parse(
        '$url/rest/v1/laporan_realisasi?id=eq.${Uri.encodeComponent(id)}',
      );
      final res = await http
          .delete(endpoint, headers: _headers(key))
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200 || res.statusCode == 204) {
        lastSyncError = '';
        return true;
      }
      lastSyncError = 'HTTP ${res.statusCode}: ${res.body}';
      return false;
    } catch (e) {
      lastSyncError = e.toString();
      return false;
    }
  }

  static Future<int> pullAndMergeFromCloud({String? afdelingId}) async {
    try {
      final url = await getCloudUrl();
      final key = await getAnonKey();
      if (url.isEmpty || key.isEmpty || key == 'TEMPEL_ANON_KEY_DISINI') {
        lastSyncError = 'URL/Key Supabase kosong';
        return -1;
      }

      final id = await _resolveAfdelingId(afdelingId);
      final allowed = await _isAfdelingSyncAllowed(id);

      final endpoint = Uri.parse(
        '$url/rest/v1/laporan_realisasi?select=id,payload,is_locked',
      );
      final res = await http
          .get(endpoint, headers: _headers(key))
          .timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) {
        lastSyncError = 'HTTP ${res.statusCode}: ${res.body}';
        return -1;
      }

      lastSyncError = '';
      final decoded = json.decode(res.body);
      if (decoded is! List) {
        lastSyncError = 'Format respons Supabase tidak valid';
        return -1;
      }

      final localList = await StorageService.getLaporanList(afdelingId: id);
      final Map<String, RealisasiLaporan> mergedMap = {
        for (final item in localList) item.id: item,
      };

      final masterKey = AfdelingRegistryService.cloudMasterRecordId(id);
      final legacyMasterKey = id == 'msm' ? 'master_data_config' : '';

      int updatedCount = 0;
      for (final row in decoded) {
        if (row is! Map) continue;
        final rowId = row['id']?.toString() ?? '';
        final rawPayload = row['payload'];
        if (rawPayload == null || rawPayload is! Map) continue;
        final payloadMap = Map<String, dynamic>.from(rawPayload);

        if (rowId == masterKey ||
            (legacyMasterKey.isNotEmpty && rowId == legacyMasterKey)) {
          if (!allowed) continue;
          final unlocked = await isMasterDataUnlocked();
          if (!unlocked) {
            final safeMaster =
                id == 'msm' ? _sanitizeMasterMapForMsm(payloadMap) : payloadMap;
            await _applyMasterMap(safeMaster, afdelingId: id);
            updatedCount++;
          }
          continue;
        }

        final rawAfd = payloadMap['afdelingId']?.toString().trim() ?? '';
        final payloadAfd = rawAfd.isNotEmpty
            ? AfdelingRegistryService.normalizeId(rawAfd)
            : '';
        final matchesAfdeling = payloadAfd.isNotEmpty
            ? payloadAfd == id
            : (id == 'msm' && !_isBspLaporanMap(payloadMap)) ||
                (id == 'bsp' && allowed && _isBspLaporanMap(payloadMap));

        if (!matchesAfdeling) continue;
        if (id == 'bsp' && !allowed) continue;

        final RealisasiLaporan cloudItem;
        try {
          cloudItem = RealisasiLaporan.fromMap(payloadMap);
        } catch (_) {
          continue;
        }
        cloudItem.isLockedByHost =
            row['is_locked'] == true || cloudItem.isLockedByHost;

        final localItem = mergedMap[cloudItem.id];
        if (localItem == null) {
          mergedMap[cloudItem.id] = cloudItem;
          updatedCount++;
        } else {
          final cloudTime =
              DateTime.tryParse(cloudItem.updatedAtIso) ?? DateTime(2020);
          final localTime =
              DateTime.tryParse(localItem.updatedAtIso) ?? DateTime(2020);
          if (cloudItem.isLockedByHost || cloudTime.isAfter(localTime)) {
            mergedMap[cloudItem.id] = cloudItem;
            updatedCount++;
          }
        }
      }

      final sorted = mergedMap.values.toList()
        ..sort((a, b) => b.tanggal.compareTo(a.tanggal));
      await StorageService.replaceAllLaporan(sorted, afdelingId: id);
      return updatedCount;
    } catch (e) {
      lastSyncError = e.toString();
      return -1;
    }
  }
}
