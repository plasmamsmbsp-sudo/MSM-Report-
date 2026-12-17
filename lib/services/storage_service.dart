import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ops_models.dart';
import 'cloud_sync_service.dart';

class StorageService {
  static const String _keyLaporan = 'kencana_ops_laporan_msm_v1';
  static const String _keyKategori = 'kencana_ops_kategori_msm_v1';
  static const String _keyKoperasi = 'kencana_ops_koperasi_msm_v1';
  static const String _keyMandor = 'kencana_ops_mandor_msm_v1';
  static const String _keyBlokMaster = 'kencana_ops_blok_master_msm_v1';
  static const String _keyPemanen = 'kencana_ops_pemanen_msm_v1';

  static Future<List<KategoriPekerjaanConfig>> getKategoriList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyKategori);
    if (raw == null) {
      final defaults = _defaultKategori();
      await saveKategoriList(defaults);
      return defaults;
    }
    final List decoded = json.decode(raw);
    return decoded.map((e) => KategoriPekerjaanConfig.fromMap(e)).toList();
  }

  static List<KategoriPekerjaanConfig> _defaultKategori() => [
        KategoriPekerjaanConfig(
          id: 'lhp_panen',
          nama: 'LHP Panen',
          template: JenisTemplate.lhpPanen,
          defaultSatuan: 'Ha',
        ),
        KategoriPekerjaanConfig(
          id: 'restan_panen',
          nama: 'Restan Panen',
          template: JenisTemplate.restanPanen,
          defaultSatuan: 'Jjg',
        ),
        KategoriPekerjaanConfig(
          id: 'realisasi_panen',
          nama: 'Realisasi Panen',
          template: JenisTemplate.panenDual,
          defaultSatuan: 'Ha',
          defaultSubItems: ['HA PANEN', 'TONASE PANEN'],
        ),
        KategoriPekerjaanConfig(
          id: 'pruning',
          nama: 'Pruning',
          template: JenisTemplate.singleTarget,
          defaultSatuan: 'Ha',
        ),
        KategoriPekerjaanConfig(
          id: 'chemis',
          nama: 'Chemis',
          template: JenisTemplate.singleTarget,
          defaultSatuan: 'Ha',
        ),
        KategoriPekerjaanConfig(
          id: 'pemupukan',
          nama: 'Pemupukan',
          template: JenisTemplate.singleTarget,
          defaultSatuan: 'Ha',
        ),
      ];

  static Future<void> saveKategoriList(List<KategoriPekerjaanConfig> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyKategori,
      json.encode(list.map((e) => e.toMap()).toList()),
    );
  }

  static Future<List<String>> getKoperasiList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyKoperasi);
    if (raw == null) {
      const defaults = ['KOP. MSM'];
      await saveKoperasiList(defaults);
      return defaults;
    }
    return List<String>.from(json.decode(raw));
  }

  static Future<void> saveKoperasiList(List<String> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyKoperasi, json.encode(list));
  }

  static Future<List<String>> getMandorList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyMandor);
    if (raw == null) {
      const defaults = <String>[];
      await saveMandorList(defaults);
      return defaults;
    }
    return List<String>.from(json.decode(raw));
  }

  static Future<void> saveMandorList(List<String> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyMandor, json.encode(list));
  }

  static Future<List<BlokMasterConfig>> getBlokMasterList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyBlokMaster);
    if (raw == null) {
      final defaults = <BlokMasterConfig>[];
      await saveBlokMasterList(defaults);
      return defaults;
    }
    final List decoded = json.decode(raw);
    return decoded.map((e) => BlokMasterConfig.fromMap(e)).toList();
  }

  static Future<void> saveBlokMasterList(List<BlokMasterConfig> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyBlokMaster,
      json.encode(list.map((e) => e.toMap()).toList()),
    );
  }

  static double getBjrForBlok(List<BlokMasterConfig> list, String kodeBlok) {
    final norm =
        kodeBlok.replaceAll('.', '').replaceAll(' ', '').toUpperCase().trim();
    for (final b in list) {
      final bNorm =
          b.kodeBlok.replaceAll('.', '').replaceAll(' ', '').toUpperCase().trim();
      if (bNorm == norm) return b.bjr;
    }
    return 9.0;
  }

  static Future<List<String>> getPemanenList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyPemanen);
    if (raw == null) {
      const defaults = <String>[];
      await savePemanenList(defaults);
      return defaults;
    }
    return List<String>.from(json.decode(raw));
  }

  static Future<void> savePemanenList(List<String> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPemanen, json.encode(list));
  }

  static Future<String> exportMasterToJson() async {
    final payload = {
      'kategori': (await getKategoriList()).map((e) => e.toMap()).toList(),
      'koperasi': await getKoperasiList(),
      'mandor': await getMandorList(),
      'blokMaster': (await getBlokMasterList()).map((e) => e.toMap()).toList(),
      'pemanen': await getPemanenList(),
      'karyawanAbsensi':
          (await getKaryawanAbsensiList()).map((e) => e.toMap()).toList(),
    };
    return json.encode(payload);
  }

  static Future<bool> importMasterJson(String rawJson) =>
      importMasterFromJson(rawJson);

  static Future<bool> importMasterFromJson(String rawJson) async {
    try {
      final map = json.decode(rawJson.trim()) as Map<String, dynamic>;
      if (map['kategori'] != null) {
        await saveKategoriList(List<KategoriPekerjaanConfig>.from(
            (map['kategori'] as List)
                .map((x) => KategoriPekerjaanConfig.fromMap(x))));
      }
      if (map['koperasi'] != null) {
        await saveKoperasiList(List<String>.from(map['koperasi']));
      }
      if (map['mandor'] != null) {
        await saveMandorList(List<String>.from(map['mandor']));
      }
      if (map['blokMaster'] != null) {
        await saveBlokMasterList(List<BlokMasterConfig>.from(
            (map['blokMaster'] as List)
                .map((x) => BlokMasterConfig.fromMap(x))));
      }
      if (map['pemanen'] != null) {
        await savePemanenList(List<String>.from(map['pemanen']));
      }
      if (map['karyawanAbsensi'] != null) {
        await saveKaryawanAbsensiList(List<KaryawanKemandoran>.from(
            (map['karyawanAbsensi'] as List)
                .map((x) => KaryawanKemandoran.fromMap(x))));
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<List<RealisasiLaporan>> getLaporanList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLaporan);
    if (raw == null) return [];
    final List decoded = json.decode(raw);
    final list = decoded.map((e) => RealisasiLaporan.fromMap(e)).toList();
    list.sort((a, b) => b.tanggal.compareTo(a.tanggal));
    return list;
  }

  static Future<RealisasiLaporan?> getLatestLaporan({
    String? kategoriId,
    String? koperasi,
  }) async {
    final list = await getLaporanList();
    for (final e in list) {
      if (kategoriId != null && e.kategoriId != kategoriId) continue;
      if (koperasi != null && e.koperasi != koperasi) continue;
      return e;
    }
    return null;
  }

  static Future<RealisasiLaporan?> getLatestRestanByKoperasi(
      String koperasi) async {
    final list = await getLaporanList();
    for (final e in list) {
      if (e.koperasi == koperasi &&
          (e.jenisTemplate == JenisTemplate.restanPanen ||
              e.jenisTemplate == JenisTemplate.lhpRestanGabungan)) {
        return e;
      }
    }
    return null;
  }

  static Future<RealisasiLaporan?> getLatestLhpByKoperasi(
      String koperasi) async {
    final list = await getLaporanList();
    for (final e in list) {
      if (e.koperasi == koperasi &&
          (e.jenisTemplate == JenisTemplate.lhpPanen ||
              e.jenisTemplate == JenisTemplate.lhpRestanGabungan)) {
        return e;
      }
    }
    return null;
  }

  static Future<void> saveLaporan(RealisasiLaporan laporan) async {
    final user = await CloudSyncService.getDeviceUserName();
    laporan.updatedBy = user;
    laporan.updatedAtIso = DateTime.now().toIso8601String();

    final list = await getLaporanList();
    final idx = list.indexWhere((e) => e.id == laporan.id);
    if (idx >= 0) {
      list[idx] = laporan;
    } else {
      list.insert(0, laporan);
    }
    await replaceAllLaporan(list);
    CloudSyncService.pushLaporanToCloud(laporan);
  }

  static Future<void> replaceAllLaporan(List<RealisasiLaporan> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyLaporan,
      json.encode(list.map((e) => e.toMap()).toList()),
    );
  }

  static Future<void> deleteLaporan(String id) async {
    final list = await getLaporanList();
    list.removeWhere((e) => e.id == id);
    await replaceAllLaporan(list);
    CloudSyncService.deleteLaporanFromCloud(id);
  }
    static const String _keyKaryawanAbsensi = 'kencana_karyawan_absensi_msm_v1';
  static const String _keyLaporanAbsensi = 'kencana_laporan_absensi_msm_v1';

  static Future<List<KaryawanKemandoran>> getKaryawanAbsensiList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyKaryawanAbsensi);
    if (raw == null || raw.trim().isEmpty) {
      return [];
    }
    final List decoded = json.decode(raw);
    return decoded.map((e) => KaryawanKemandoran.fromMap(e)).toList();
  }

  static Future<void> saveKaryawanAbsensiList(
      List<KaryawanKemandoran> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyKaryawanAbsensi,
      json.encode(list.map((e) => e.toMap()).toList()),
    );
  }

  static Future<void> upsertKaryawanAbsensi(KaryawanKemandoran item) async {
    final list = await getKaryawanAbsensiList();
    final idx = list.indexWhere((e) => e.id == item.id);
    if (idx >= 0) {
      list[idx] = item;
    } else {
      list.add(item);
    }
    await saveKaryawanAbsensiList(list);
  }

  static Future<void> deleteKaryawanAbsensi(String id) async {
    final list = await getKaryawanAbsensiList();
    list.removeWhere((e) => e.id == id);
    await saveKaryawanAbsensiList(list);
  }

  static Future<List<LaporanAbsensiHarian>> getLaporanAbsensiList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLaporanAbsensi);
    if (raw == null || raw.trim().isEmpty) return [];
    final List decoded = json.decode(raw);
    final list =
        decoded.map((e) => LaporanAbsensiHarian.fromMap(e)).toList();
    list.sort((a, b) => b.tanggal.compareTo(a.tanggal));
    return list;
  }

  static Future<void> saveLaporanAbsensi(LaporanAbsensiHarian lap) async {
    final user = await CloudSyncService.getDeviceUserName();
    lap.updatedBy = user;
    lap.updatedAtIso = DateTime.now().toIso8601String();

    final list = await getLaporanAbsensiList();
    final idx = list.indexWhere((e) => e.id == lap.id);
    if (idx >= 0) {
      list[idx] = lap;
    } else {
      list.insert(0, lap);
    }
    await replaceAllLaporanAbsensi(list);
  }

  static Future<void> replaceAllLaporanAbsensi(
      List<LaporanAbsensiHarian> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyLaporanAbsensi,
      json.encode(list.map((e) => e.toMap()).toList()),
    );
  }

  static Future<void> deleteLaporanAbsensi(String id) async {
    final list = await getLaporanAbsensiList();
    list.removeWhere((e) => e.id == id);
    await replaceAllLaporanAbsensi(list);
  }
}
