import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ops_models.dart';
import 'afdeling_lock_service.dart';
import 'cloud_sync_service.dart';
import 'host_bsp_lock_service.dart';

class StorageService {
  static const String _keyLaporan = 'kencana_ops_laporan_msm_v1';
  static const String _keyKategori = 'kencana_ops_kategori_msm_v1';
  static const String _keyKoperasi = 'kencana_ops_koperasi_msm_v1';
  static const String _keyMandor = 'kencana_ops_mandor_msm_v1';
  static const String _keyBlokMaster = 'kencana_ops_blok_master_msm_v1';
  static const String _keyPemanen = 'kencana_ops_pemanen_msm_v1';
  static const String _keyKaryawanAbsensi = 'kencana_karyawan_absensi_msm_v1';
  static const String _keyLaporanAbsensi = 'kencana_laporan_absensi_msm_v1';

  static Future<bool> _isBspAllowed() async {
    await HostBspLockService.ensureInitialized();
    await AfdelingLockService.ensureDefaults();
    final hideBsp = await HostBspLockService.isBspHidden();
    final bspUnlocked = await AfdelingLockService.isUnlocked(AfdelingCode.bsp);
    return !hideBsp && bspUnlocked;
  }

  static bool _isBspString(String? value) =>
      HostBspLockService.containsBspLabel(value);

  static bool _isBspBlok(BlokMasterConfig blok) =>
      _isBspString(blok.kodeBlok);

  static bool _isBspKaryawan(KaryawanKemandoran item) {
    final map = item.toMap();
    final combined = [
      map['nama']?.toString(),
      map['unit']?.toString(),
      map['afdeling']?.toString(),
      map['kemandoran']?.toString(),
      map['jabatan']?.toString(),
    ].whereType<String>().join(' ');
    return _isBspString(combined);
  }

    static bool _isBspLaporan(RealisasiLaporan lap) {
    return _isBspString(lap.koperasi) ||
        _isBspString(lap.kategoriId) ||
        _isBspString(lap.namaAktivitas) ||
        _isBspString(lap.catatan) ||
        lap.items.any(
          (row) =>
              _isBspString(row.subJudul) ||
              _isBspString(row.periodeLabel) ||
              _isBspString(row.ketHari),
        );
    }
  
  }

  static bool _isBspLaporanAbsensi(LaporanAbsensiHarian lap) {
    final map = lap.toMap();
    final combined = [
      map['koperasi']?.toString(),
      map['mandor']?.toString(),
      map['afdeling']?.toString(),
      map['catatan']?.toString(),
    ].whereType<String>().join(' ');
    return _isBspString(combined);
  }

  static Future<List<KategoriPekerjaanConfig>> getKategoriList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyKategori);
    if (raw == null) {
      final defaults = _defaultKategori();
      await saveKategoriList(defaults);
      return defaults;
    }
    final List decoded = json.decode(raw);
    final list =
        decoded.map((e) => KategoriPekerjaanConfig.fromMap(e)).toList();
    if (await _isBspAllowed()) return list;
    return list.where((e) => !_isBspString(e.nama)).toList();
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
    final bspAllowed = await _isBspAllowed();
    final safeList = bspAllowed
        ? list
        : list.where((e) => !_isBspString(e.nama)).toList();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyKategori,
      json.encode(safeList.map((e) => e.toMap()).toList()),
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
    final list = List<String>.from(json.decode(raw));
    if (await _isBspAllowed()) return list;
    return list.where((e) => !_isBspString(e)).toList();
  }

  static Future<void> saveKoperasiList(List<String> list) async {
    final bspAllowed = await _isBspAllowed();
    final safeList =
        bspAllowed ? list : list.where((e) => !_isBspString(e)).toList();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyKoperasi, json.encode(safeList));
  }

  static Future<List<String>> getMandorList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyMandor);
    if (raw == null) {
      const defaults = <String>[];
      await saveMandorList(defaults);
      return defaults;
    }
    final list = List<String>.from(json.decode(raw));
    if (await _isBspAllowed()) return list;
    return list.where((e) => !_isBspString(e)).toList();
  }

  static Future<void> saveMandorList(List<String> list) async {
    final bspAllowed = await _isBspAllowed();
    final safeList =
        bspAllowed ? list : list.where((e) => !_isBspString(e)).toList();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyMandor, json.encode(safeList));
  }

  static Future<List<BlokMasterConfig>> getBlokMasterList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyBlokMaster);
    if (raw == null) {
      const defaults = <BlokMasterConfig>[];
      await saveBlokMasterList(defaults);
      return defaults;
    }
    final List decoded = json.decode(raw);
    final list = decoded.map((e) => BlokMasterConfig.fromMap(e)).toList();
    if (await _isBspAllowed()) return list;
    return list.where((e) => !_isBspBlok(e)).toList();
  }

  static Future<void> saveBlokMasterList(List<BlokMasterConfig> list) async {
    final bspAllowed = await _isBspAllowed();
    final safeList =
        bspAllowed ? list : list.where((e) => !_isBspBlok(e)).toList();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyBlokMaster,
      json.encode(safeList.map((e) => e.toMap()).toList()),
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
    final list = List<String>.from(json.decode(raw));
    if (await _isBspAllowed()) return list;
    return list.where((e) => !_isBspString(e)).toList();
  }

  static Future<void> savePemanenList(List<String> list) async {
    final bspAllowed = await _isBspAllowed();
    final safeList =
        bspAllowed ? list : list.where((e) => !_isBspString(e)).toList();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPemanen, json.encode(safeList));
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
      final bspAllowed = await _isBspAllowed();
      final map = json.decode(rawJson.trim()) as Map<String, dynamic>;

      if (map['kategori'] != null) {
        final parsed = (map['kategori'] as List)
            .map((x) => KategoriPekerjaanConfig.fromMap(x))
            .where((e) => bspAllowed || !_isBspString(e.nama))
            .toList();
        await saveKategoriList(parsed);
      }
      if (map['koperasi'] != null) {
        final parsed = List<String>.from(map['koperasi'])
            .where((e) => bspAllowed || !_isBspString(e))
            .toList();
        await saveKoperasiList(parsed);
      }
      if (map['mandor'] != null) {
        final parsed = List<String>.from(map['mandor'])
            .where((e) => bspAllowed || !_isBspString(e))
            .toList();
        await saveMandorList(parsed);
      }
      if (map['blokMaster'] != null) {
        final parsed = (map['blokMaster'] as List)
            .map((x) => BlokMasterConfig.fromMap(x))
            .where((e) => bspAllowed || !_isBspBlok(e))
            .toList();
        await saveBlokMasterList(parsed);
      }
      if (map['pemanen'] != null) {
        final parsed = List<String>.from(map['pemanen'])
            .where((e) => bspAllowed || !_isBspString(e))
            .toList();
        await savePemanenList(parsed);
      }
      if (map['karyawanAbsensi'] != null) {
        final parsed = (map['karyawanAbsensi'] as List)
            .map((x) => KaryawanKemandoran.fromMap(x))
            .where((e) => bspAllowed || !_isBspKaryawan(e))
            .toList();
        await saveKaryawanAbsensiList(parsed);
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
    final bspAllowed = await _isBspAllowed();
    final list = decoded
        .map((e) => RealisasiLaporan.fromMap(e))
        .where((e) => bspAllowed || !_isBspLaporan(e))
        .toList();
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
    final bspAllowed = await _isBspAllowed();
    if (!bspAllowed && _isBspLaporan(laporan)) {
      throw StateError(
        'Data laporan BSP terkunci. Buka akses BSP lewat Host Utama terlebih dahulu.',
      );
    }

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
    await CloudSyncService.pushLaporanToCloud(laporan);
  }

  static Future<void> replaceAllLaporan(List<RealisasiLaporan> list) async {
    final bspAllowed = await _isBspAllowed();
    final safeList =
        bspAllowed ? list : list.where((e) => !_isBspLaporan(e)).toList();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyLaporan,
      json.encode(safeList.map((e) => e.toMap()).toList()),
    );
  }

  static Future<void> deleteLaporan(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLaporan);
    final List<RealisasiLaporan> current = raw == null
        ? []
        : (json.decode(raw) as List)
            .map((e) => RealisasiLaporan.fromMap(e))
            .toList();

    final target = current.where((e) => e.id == id).toList();
    if (target.isNotEmpty &&
        !(await _isBspAllowed()) &&
        target.any(_isBspLaporan)) {
      throw StateError(
        'Data laporan BSP terkunci. Buka akses BSP lewat Host Utama terlebih dahulu.',
      );
    }

    current.removeWhere((e) => e.id == id);
    await prefs.setString(
      _keyLaporan,
      json.encode(current.map((e) => e.toMap()).toList()),
    );
    await CloudSyncService.deleteLaporanFromCloud(id);
  }

  static Future<List<KaryawanKemandoran>> getKaryawanAbsensiList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyKaryawanAbsensi);
    if (raw == null || raw.trim().isEmpty) {
      return [];
    }
    final List decoded = json.decode(raw);
    final list = decoded.map((e) => KaryawanKemandoran.fromMap(e)).toList();
    if (await _isBspAllowed()) return list;
    return list.where((e) => !_isBspKaryawan(e)).toList();
  }

  static Future<void> saveKaryawanAbsensiList(
      List<KaryawanKemandoran> list) async {
    final bspAllowed = await _isBspAllowed();
    final safeList =
        bspAllowed ? list : list.where((e) => !_isBspKaryawan(e)).toList();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyKaryawanAbsensi,
      json.encode(safeList.map((e) => e.toMap()).toList()),
    );
  }

  static Future<void> upsertKaryawanAbsensi(KaryawanKemandoran item) async {
    final bspAllowed = await _isBspAllowed();
    if (!bspAllowed && _isBspKaryawan(item)) {
      throw StateError(
        'Data karyawan BSP terkunci. Buka akses BSP lewat Host Utama terlebih dahulu.',
      );
    }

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
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyKaryawanAbsensi);
    if (raw == null || raw.trim().isEmpty) return;

    final list = (json.decode(raw) as List)
        .map((e) => KaryawanKemandoran.fromMap(e))
        .toList();
    final target = list.where((e) => e.id == id).toList();
    if (target.isNotEmpty &&
        !(await _isBspAllowed()) &&
        target.any(_isBspKaryawan)) {
      throw StateError(
        'Data karyawan BSP terkunci. Buka akses BSP lewat Host Utama terlebih dahulu.',
      );
    }

    list.removeWhere((e) => e.id == id);
    await saveKaryawanAbsensiList(list);
  }

  static Future<List<LaporanAbsensiHarian>> getLaporanAbsensiList() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLaporanAbsensi);
    if (raw == null || raw.trim().isEmpty) return [];
    final List decoded = json.decode(raw);
    final bspAllowed = await _isBspAllowed();
    final list = decoded
        .map((e) => LaporanAbsensiHarian.fromMap(e))
        .where((e) => bspAllowed || !_isBspLaporanAbsensi(e))
        .toList();
    list.sort((a, b) => b.tanggal.compareTo(a.tanggal));
    return list;
  }

  static Future<void> saveLaporanAbsensi(LaporanAbsensiHarian lap) async {
    final bspAllowed = await _isBspAllowed();
    if (!bspAllowed && _isBspLaporanAbsensi(lap)) {
      throw StateError(
        'Laporan absensi BSP terkunci. Buka akses BSP lewat Host Utama terlebih dahulu.',
      );
    }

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
    final bspAllowed = await _isBspAllowed();
    final safeList = bspAllowed
        ? list
        : list.where((e) => !_isBspLaporanAbsensi(e)).toList();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyLaporanAbsensi,
      json.encode(safeList.map((e) => e.toMap()).toList()),
    );
  }

  static Future<void> deleteLaporanAbsensi(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLaporanAbsensi);
    if (raw == null || raw.trim().isEmpty) return;

    final list = (json.decode(raw) as List)
        .map((e) => LaporanAbsensiHarian.fromMap(e))
        .toList();
    final target = list.where((e) => e.id == id).toList();
    if (target.isNotEmpty &&
        !(await _isBspAllowed()) &&
        target.any(_isBspLaporanAbsensi)) {
      throw StateError(
        'Laporan absensi BSP terkunci. Buka akses BSP lewat Host Utama terlebih dahulu.',
      );
    }

    list.removeWhere((e) => e.id == id);
    await replaceAllLaporanAbsensi(list);
  }
}
