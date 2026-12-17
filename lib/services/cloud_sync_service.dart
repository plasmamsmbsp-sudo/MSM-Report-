import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ops_models.dart';
import 'storage_service.dart';

class CloudSyncService {
  static const String _defaultSupabaseUrl =
      'https://gpqjnftmvbhmbjjbwroa.supabase.co';
  static const String _defaultSupabaseAnonKey =
      'sb_publishable_JYCCxTQIYubHth9zKMKB3w_JpxIvwwD';

  static const String _masterRecordId = 'MASTER_CONFIG_GLOBAL';
  static const String _keyCloudUrl = 'kencana_supabase_url_v1';
  static const String _keyCloudAnon = 'kencana_supabase_anon_v1';
  static const String _keyIsHostMode = 'kencana_is_host_mode_v1';
  static const String _keyHostPin = 'kencana_host_pin_v1';
  static const String _keyDeviceRoleName = 'kencana_device_role_name_msm_v1';
  static const String _keyMasterUnlocked = 'kencana_master_unlocked_msm_v1';

  static String lastSyncError = '';

  static Future<String> getCloudUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_keyCloudUrl) ?? '';
    return saved.isNotEmpty ? saved : _defaultSupabaseUrl;
  }

  static Future<String> getAnonKey() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_keyCloudAnon) ?? '';
    return saved.isNotEmpty ? saved : _defaultSupabaseAnonKey;
  }

  static Future<void> saveCloudConfig(String url, String anonKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCloudUrl, url.trim());
    await prefs.setString(_keyCloudAnon, anonKey.trim());
  }

  static Future<bool> isHostMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyIsHostMode) ?? false;
  }

  static Future<String> getHostPin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyHostPin) ?? '1234';
  }

  static Future<void> setHostPin(String newPin) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyHostPin, newPin.trim());
  }

  static Future<bool> verifyAndEnableHost(String inputPin) async {
    final savedPin = await getHostPin();
    if (inputPin.trim() == savedPin) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyIsHostMode, true);
      return true;
    }
    return false;
  }

  static Future<void> disableHostMode() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyIsHostMode, false);
  }

  static Future<String> getDeviceUserName() async {
    final prefs = await SharedPreferences.getInstance();
    final isHost = prefs.getBool(_keyIsHostMode) ?? false;
    if (isHost) return 'HOST (Asisten)';
    return prefs.getString(_keyDeviceRoleName) ?? 'Tim Afdeling MSM';
  }

  static Future<bool> isMasterDataUnlocked() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyMasterUnlocked) ?? true;
  }

  static Future<void> setMasterDataUnlocked(bool unlocked) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyMasterUnlocked, unlocked);
  }

  static Future<void> saveDeviceUserName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyDeviceRoleName, name.trim());
  }

  static Map<String, String> _headers(String anonKey) {
    final h = <String, String>{
      'apikey': anonKey,
      'Content-Type': 'application/json',
      'Prefer': 'resolution=merge-duplicates',
    };
    if (anonKey.startsWith('eyJ')) {
      h['Authorization'] = 'Bearer $anonKey';
    }
    return h;
  }

  static Future<bool> pushMasterDataToCloud() async {
    try {
      final host = await isHostMode();
      if (!host) {
        lastSyncError = 'Hanya Host (Sukri) yang dapat meng-upload Master Data ke Cloud.';
        return false;
      }
      final url = await getCloudUrl();
      final key = await getAnonKey();
      if (url.isEmpty || key.isEmpty || key == 'TEMPEL_ANON_KEY_DISINI') {
        lastSyncError = 'URL/Key Supabase kosong';
        return false;
      }

      final kats = await StorageService.getKategoriList();
      final kops = await StorageService.getKoperasiList();
      final mands = await StorageService.getMandorList();
      final bloks = await StorageService.getBlokMasterList();
      final pems = await StorageService.getPemanenList();

      final masterMap = <String, dynamic>{
        'kategori': kats.map((e) => e.toMap()).toList(),
        'koperasi': kops,
        'mandor': mands,
        'blokMaster': bloks.map((e) => e.toMap()).toList(),
        'pemanen': pems,
      };

      final endpoint = Uri.parse('$url/rest/v1/laporan_realisasi');
      final res = await http
          .post(
            endpoint,
            headers: _headers(key),
            body: json.encode({
              'id': _masterRecordId,
              'payload': masterMap,
              'updated_at': DateTime.now().toIso8601String(),
              'is_locked': true,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200 || res.statusCode == 201) {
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

  static Future<void> _applyMasterMap(Map<String, dynamic> map) async {
    if (map['kategori'] != null) {
      await StorageService.saveKategoriList(List<KategoriPekerjaanConfig>.from(
          (map['kategori'] as List)
              .map((x) => KategoriPekerjaanConfig.fromMap(Map<String, dynamic>.from(x)))));
    }
    if (map['koperasi'] != null) {
      await StorageService.saveKoperasiList(List<String>.from(map['koperasi']));
    }
    if (map['mandor'] != null) {
      await StorageService.saveMandorList(List<String>.from(map['mandor']));
    }
    if (map['blokMaster'] != null) {
      await StorageService.saveBlokMasterList(List<BlokMasterConfig>.from(
          (map['blokMaster'] as List)
              .map((x) => BlokMasterConfig.fromMap(Map<String, dynamic>.from(x)))));
    }
    if (map['pemanen'] != null) {
      await StorageService.savePemanenList(List<String>.from(map['pemanen']));
    }
  }

  static Future<bool> pushLaporanToCloud(RealisasiLaporan lap) async {
    try {
      final url = await getCloudUrl();
      final key = await getAnonKey();
      if (url.isEmpty || key.isEmpty || key == 'TEMPEL_ANON_KEY_DISINI') {
        lastSyncError = 'URL/Key Supabase kosong';
        return false;
      }

      final endpoint = Uri.parse('$url/rest/v1/laporan_realisasi');
      final res = await http
          .post(
            endpoint,
            headers: _headers(key),
            body: json.encode({
              'id': lap.id,
              'payload': lap.toMap(),
              'updated_at': lap.updatedAtIso,
              'is_locked': lap.isLockedByHost,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200 || res.statusCode == 201) {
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

  static Future<bool> deleteLaporanFromCloud(String id) async {
    try {
      final url = await getCloudUrl();
      final key = await getAnonKey();
      if (url.isEmpty || key.isEmpty || key == 'TEMPEL_ANON_KEY_DISINI') {
        return false;
      }

      final endpoint = Uri.parse('$url/rest/v1/laporan_realisasi?id=eq.$id');
      final res = await http
          .delete(endpoint, headers: _headers(key))
          .timeout(const Duration(seconds: 15));

      return res.statusCode == 200 || res.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  static Future<int> pullAndMergeFromCloud() async {
    try {
      final url = await getCloudUrl();
      final key = await getAnonKey();
      if (url.isEmpty || key.isEmpty || key == 'TEMPEL_ANON_KEY_DISINI') {
        lastSyncError = 'URL/Key Supabase kosong';
        return -1;
      }

      final endpoint = Uri.parse(
          '$url/rest/v1/laporan_realisasi?select=id,payload,is_locked');
      final res = await http
          .get(endpoint, headers: _headers(key))
          .timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) {
        lastSyncError = 'HTTP ${res.statusCode}: ${res.body}';
        return -1;
      }

      lastSyncError = '';
      final rows = json.decode(res.body) as List;

      final localList = await StorageService.getLaporanList();
      final Map<String, RealisasiLaporan> mergedMap = {
        for (final item in localList) item.id: item
      };

      int updatedCount = 0;
      for (final row in rows) {
        final rowId = row['id']?.toString() ?? '';
        final rawPayload = row['payload'];
        if (rawPayload == null) continue;

        if (rowId == _masterRecordId) {
          final unlocked = await isMasterDataUnlocked();
          if (!unlocked) {
            await _applyMasterMap(Map<String, dynamic>.from(rawPayload as Map));
            updatedCount++;
          }
          continue;
        }

        final cloudItem = RealisasiLaporan.fromMap(
            Map<String, dynamic>.from(rawPayload as Map));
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
      await StorageService.replaceAllLaporan(sorted);
      return updatedCount;
    } catch (e) {
      lastSyncError = e.toString();
      return -1;
    }
  }
}
