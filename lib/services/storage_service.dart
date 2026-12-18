import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ops_models.dart';
import 'afdeling_lock_service.dart';
import 'afdeling_registry_service.dart';
import 'cloud_sync_service.dart';
import 'host_bsp_lock_service.dart';

class StorageService {
  static const String _legacyKeyLaporan = 'kencana_ops_laporan_msm_v1';
  static const String _legacyKeyKategori = 'kencana_ops_kategori_msm_v1';
  static const String _legacyKeyKoperasi = 'kencana_ops_koperasi_msm_v1';
  static const String _legacyKeyMandor = 'kencana_ops_mandor_msm_v1';
  static const String _legacyKeyBlokMaster = 'kencana_ops_blok_master_msm_v1';
  static const String _legacyKeyPemanen = 'kencana_ops_pemanen_msm_v1';
  static const String _legacyKeyKaryawanAbsensi = 'kencana_karyawan_absensi_msm_v1';
  static const String _legacyKeyLaporanAbsensi = 'kencana_laporan_absensi_msm_v1';

  static Future<String> _resolveAfdelingId(String? afdelingId) async {
    if (afdelingId != null && afdelingId.trim().isNotEmpty) {
      return AfdelingRegistryService.normalizeId(afdelingId);
    }
    return AfdelingRegistryService.getActiveAfdelingId();
  }

  static Future<bool> _isAfdelingAllowed(String afdelingId) async {
    final norm = AfdelingRegistryService.normalizeId(afdelingId);
    if (norm != 'bsp') return true;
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
      map['koperasi']?.toString(),
      map['kemandoran']?.toString(),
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

  static bool _isBspLaporanAbsensi(LaporanAbsensiHarian lap) {
    final map = lap.toMap();
    final combined = [
      map['kemandoran']?.toString(),
      map['afdeling']?.toString(),
      map['catatan']?.toString(),
    ].whereType<String>().join(' ');
    return _isBspString(combined);
  }

  static Future<void> migrateLegacyIfNeeded() async {
    final prefs = await SharedPreferences.getInstance();
    final hasNewMsm = prefs.containsKey(AfdelingRegistryService.keyLaporan('msm'));
    if (hasNewMsm) return;

    Future<void> copyKey(String oldKey, String newKey) async {
      final val = prefs.getString(oldKey);
      if (val != null && !prefs.containsKey(newKey)) {
        await prefs.setString(newKey, val);
      }
    }

    await copyKey(_legacyKeyKategori, AfdelingRegistryService.keyKategori('msm'));
    await copyKey(_legacyKeyKoperasi, AfdelingRegistryService.keyKoperasi('msm'));
    await copyKey(_legacyKeyMandor, AfdelingRegistryService.keyMandor('msm'));
    await copyKey(_legacyKeyBlokMaster, AfdelingRegistryService.keyBlokMaster('msm'));
    await copyKey(_legacyKeyPemanen, AfdelingRegistryService.keyPemanen('msm'));
    await copyKey(
      _legacyKeyKaryawanAbsensi,
      AfdelingRegistryService.keyKaryawanAbsensi('msm'),
    );
    await copyKey(
      _legacyKeyLaporanAbsensi,
      AfdelingRegistryService.keyLaporanAbsensi('msm'),
    );

    final rawLap = prefs.getString(_legacyKeyLaporan);
    if (rawLap != null && rawLap.trim().isNotEmpty) {
      try {
        final decoded = (json.decode(rawLap) as List)
            .map((e) => RealisasiLaporan.fromMap(Map<String, dynamic>.from(e)))
            .toList();
        final msmLap = decoded.where((e) => !_isBspLaporan(e)).toList();
        final bspLap = decoded.where(_isBspLaporan).toList();
        await prefs.setString(
          AfdelingRegistryService.keyLaporan('msm'),
          json.encode(msmLap.map((e) => e.toMap()).toList()),
        );
        if (bspLap.isNotEmpty) {
          await prefs.setString(
            AfdelingRegistryService.keyLaporan('bsp'),
            json.encode(bspLap.map((e) => e.toMap()).toList()),
          );
        }
      } catch (_) {
        await prefs.setString(AfdelingRegistryService.keyLaporan('msm'), rawLap);
      }
    }
  }

  static Future<List<KategoriPekerjaanConfig>> getKategoriList({
    String? afdelingId,
  }) async {
    await migrateLegacyIfNeeded();
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return [];

    final prefs = await SharedPreferences.getInstance();
    final key = AfdelingRegistryService.keyKategori(id);
    final raw = prefs.getString(key);
    if (raw == null) {
      final defaults = _defaultKategori();
      await saveKategoriList(defaults, afdelingId: id);
      return defaults;
    }
    final List decoded = json.decode(raw);
    return decoded
        .map((e) => KategoriPekerjaanConfig.fromMap(Map<String, dynamic>.from(e)))
        .toList();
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

  static Future<void> saveKategoriList(
    List<KategoriPekerjaanConfig> list, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) {
      throw StateError('Master kategori BSP terkunci.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AfdelingRegistryService.keyKategori(id),
      json.encode(list.map((e) => e.toMap()).toList()),
    );
  }

  static Future<List<String>> getKoperasiList({String? afdelingId}) async {
    await migrateLegacyIfNeeded();
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return [];

    final prefs = await SharedPreferences.getInstance();
    final key = AfdelingRegistryService.keyKoperasi(id);
    final raw = prefs.getString(key);
    if (raw == null) {
      final profiles = await AfdelingRegistryService.getProfiles();
      final profile = profiles.firstWhere(
        (p) => p.id == id,
        orElse: () => AfdelingRegistryService.builtinProfiles.first,
      );
      final defaults = [
        profile.koperasiDefault.isNotEmpty
            ? profile.koperasiDefault
            : 'KOP. ${profile.kode}',
      ];
      await saveKoperasiList(defaults, afdelingId: id);
      return defaults;
    }
    return List<String>.from(json.decode(raw));
  }

  static Future<void> saveKoperasiList(
    List<String> list, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) {
      throw StateError('Master koperasi BSP terkunci.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AfdelingRegistryService.keyKoperasi(id),
      json.encode(list),
    );
  }

  static Future<List<String>> getMandorList({String? afdelingId}) async {
    await migrateLegacyIfNeeded();
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return [];

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AfdelingRegistryService.keyMandor(id));
    if (raw == null) return <String>[];
    return List<String>.from(json.decode(raw));
  }

  static Future<void> saveMandorList(
    List<String> list, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) {
      throw StateError('Master mandor BSP terkunci.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AfdelingRegistryService.keyMandor(id),
      json.encode(list),
    );
  }

  static Future<List<BlokMasterConfig>> getBlokMasterList({
    String? afdelingId,
  }) async {
    await migrateLegacyIfNeeded();
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return [];

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AfdelingRegistryService.keyBlokMaster(id));
    if (raw == null) return <BlokMasterConfig>[];
    final List decoded = json.decode(raw);
    return decoded
        .map((e) => BlokMasterConfig.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<void> saveBlokMasterList(
    List<BlokMasterConfig> list, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) {
      throw StateError('Master blok BSP terkunci.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AfdelingRegistryService.keyBlokMaster(id),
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

  static Future<List<String>> getPemanenList({String? afdelingId}) async {
    await migrateLegacyIfNeeded();
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return [];

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AfdelingRegistryService.keyPemanen(id));
    if (raw == null) return <String>[];
    return List<String>.from(json.decode(raw));
  }

  static Future<void> savePemanenList(
    List<String> list, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) {
      throw StateError('Master pemanen BSP terkunci.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AfdelingRegistryService.keyPemanen(id),
      json.encode(list),
    );
  }

  static Future<String> exportMasterToJson({String? afdelingId}) async {
    final id = await _resolveAfdelingId(afdelingId);
    final payload = {
      'afdelingId': id,
      'kategori':
          (await getKategoriList(afdelingId: id)).map((e) => e.toMap()).toList(),
      'koperasi': await getKoperasiList(afdelingId: id),
      'mandor': await getMandorList(afdelingId: id),
      'blokMaster':
          (await getBlokMasterList(afdelingId: id)).map((e) => e.toMap()).toList(),
      'pemanen': await getPemanenList(afdelingId: id),
      'karyawanAbsensi': (await getKaryawanAbsensiList(afdelingId: id))
          .map((e) => e.toMap())
          .toList(),
    };
    return json.encode(payload);
  }

  static Future<bool> importMasterJson(
    String rawJson, {
    String? afdelingId,
  }) =>
      importMasterFromJson(rawJson, afdelingId: afdelingId);

  static Future<bool> importMasterFromJson(
    String rawJson, {
    String? afdelingId,
  }) async {
    try {
      final id = await _resolveAfdelingId(afdelingId);
      if (!await _isAfdelingAllowed(id)) return false;

      final map = json.decode(rawJson.trim()) as Map<String, dynamic>;
      if (map['kategori'] != null) {
        final parsed = (map['kategori'] as List)
            .map((x) =>
                KategoriPekerjaanConfig.fromMap(Map<String, dynamic>.from(x)))
            .toList();
        await saveKategoriList(parsed, afdelingId: id);
      }
      if (map['koperasi'] != null) {
        await saveKoperasiList(
          List<String>.from(map['koperasi']),
          afdelingId: id,
        );
      }
      if (map['mandor'] != null) {
        await saveMandorList(
          List<String>.from(map['mandor']),
          afdelingId: id,
        );
      }
      if (map['blokMaster'] != null) {
        final parsed = (map['blokMaster'] as List)
            .map((x) => BlokMasterConfig.fromMap(Map<String, dynamic>.from(x)))
            .toList();
        await saveBlokMasterList(parsed, afdelingId: id);
      }
      if (map['pemanen'] != null) {
        await savePemanenList(
          List<String>.from(map['pemanen']),
          afdelingId: id,
        );
      }
      if (map['karyawanAbsensi'] != null) {
        final parsed = (map['karyawanAbsensi'] as List)
            .map((x) =>
                KaryawanKemandoran.fromMap(Map<String, dynamic>.from(x)))
            .toList();
        await saveKaryawanAbsensiList(parsed, afdelingId: id);
      }
      return true;
    } catch (_) {
      return false;
    }
  }
   static Future<List<RealisasiLaporan>> getLaporanList({
    String? afdelingId,
  }) async {
    await migrateLegacyIfNeeded();
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return [];

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AfdelingRegistryService.keyLaporan(id));
    if (raw == null || raw.trim().isEmpty) return [];
    final List decoded = json.decode(raw);
    final list = decoded
        .map((e) => RealisasiLaporan.fromMap(Map<String, dynamic>.from(e)))
        .toList();
    list.sort((a, b) => b.tanggal.compareTo(a.tanggal));
    return list;
  }

  static Future<RealisasiLaporan?> getLatestLaporan({
    String? kategoriId,
    String? koperasi,
    String? afdelingId,
  }) async {
    final list = await getLaporanList(afdelingId: afdelingId);
    for (final e in list) {
      if (kategoriId != null && e.kategoriId != kategoriId) continue;
      if (koperasi != null && e.koperasi != koperasi) continue;
      return e;
    }
    return null;
  }

  static Future<RealisasiLaporan?> getLatestRestanByKoperasi(
    String koperasi, {
    String? afdelingId,
  }) async {
    final list = await getLaporanList(afdelingId: afdelingId);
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
    String koperasi, {
    String? afdelingId,
  }) async {
    final list = await getLaporanList(afdelingId: afdelingId);
    for (final e in list) {
      if (e.koperasi == koperasi &&
          (e.jenisTemplate == JenisTemplate.lhpPanen ||
              e.jenisTemplate == JenisTemplate.lhpRestanGabungan)) {
        return e;
      }
    }
    return null;
  }

  static Future<void> saveLaporan(
    RealisasiLaporan laporan, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) {
      throw StateError('Data laporan BSP terkunci.');
    }

    final user = await CloudSyncService.getDeviceUserName();
    laporan.updatedBy = user;
    laporan.updatedAtIso = DateTime.now().toIso8601String();

    final list = await getLaporanList(afdelingId: id);
    final idx = list.indexWhere((e) => e.id == laporan.id);
    if (idx >= 0) {
      list[idx] = laporan;
    } else {
      list.insert(0, laporan);
    }
    await replaceAllLaporan(list, afdelingId: id);
    await CloudSyncService.pushLaporanToCloud(laporan, afdelingId: id);
  }

  static Future<void> replaceAllLaporan(
    List<RealisasiLaporan> list, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AfdelingRegistryService.keyLaporan(id),
      json.encode(list.map((e) => e.toMap()).toList()),
    );
  }

  static Future<void> deleteLaporan(
    String laporanId, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) {
      throw StateError('Data laporan BSP terkunci.');
    }

    final list = await getLaporanList(afdelingId: id);
    list.removeWhere((e) => e.id == laporanId);
    await replaceAllLaporan(list, afdelingId: id);
    await CloudSyncService.deleteLaporanFromCloud(laporanId, afdelingId: id);
  }

  static Future<List<KaryawanKemandoran>> getKaryawanAbsensiList({
    String? afdelingId,
  }) async {
    await migrateLegacyIfNeeded();
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return [];

    final prefs = await SharedPreferences.getInstance();
    final raw =
        prefs.getString(AfdelingRegistryService.keyKaryawanAbsensi(id));
    if (raw == null || raw.trim().isEmpty) return [];
    final List decoded = json.decode(raw);
    return decoded
        .map((e) => KaryawanKemandoran.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<void> saveKaryawanAbsensiList(
    List<KaryawanKemandoran> list, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AfdelingRegistryService.keyKaryawanAbsensi(id),
      json.encode(list.map((e) => e.toMap()).toList()),
    );
  }

  static Future<void> upsertKaryawanAbsensi(
    KaryawanKemandoran item, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return;
    final list = await getKaryawanAbsensiList(afdelingId: id);
    final idx = list.indexWhere((e) => e.id == item.id);
    if (idx >= 0) {
      list[idx] = item;
    } else {
      list.add(item);
    }
    await saveKaryawanAbsensiList(list, afdelingId: id);
  }

  static Future<void> deleteKaryawanAbsensi(
    String itemId, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return;
    final list = await getKaryawanAbsensiList(afdelingId: id);
    list.removeWhere((e) => e.id == itemId);
    await saveKaryawanAbsensiList(list, afdelingId: id);
  }

  static Future<List<LaporanAbsensiHarian>> getLaporanAbsensiList({
    String? afdelingId,
  }) async {
    await migrateLegacyIfNeeded();
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return [];

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(AfdelingRegistryService.keyLaporanAbsensi(id));
    if (raw == null || raw.trim().isEmpty) return [];
    final List decoded = json.decode(raw);
    final list = decoded
        .map((e) => LaporanAbsensiHarian.fromMap(Map<String, dynamic>.from(e)))
        .toList();
    list.sort((a, b) => b.tanggal.compareTo(a.tanggal));
    return list;
  }

  static Future<void> saveLaporanAbsensi(
    LaporanAbsensiHarian lap, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return;

    final user = await CloudSyncService.getDeviceUserName();
    lap.updatedBy = user;
    lap.updatedAtIso = DateTime.now().toIso8601String();

    final list = await getLaporanAbsensiList(afdelingId: id);
    final idx = list.indexWhere((e) => e.id == lap.id);
    if (idx >= 0) {
      list[idx] = lap;
    } else {
      list.insert(0, lap);
    }
    await replaceAllLaporanAbsensi(list, afdelingId: id);
  }

  static Future<void> replaceAllLaporanAbsensi(
    List<LaporanAbsensiHarian> list, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AfdelingRegistryService.keyLaporanAbsensi(id),
      json.encode(list.map((e) => e.toMap()).toList()),
    );
  }

  static Future<void> deleteLaporanAbsensi(
    String lapId, {
    String? afdelingId,
  }) async {
    final id = await _resolveAfdelingId(afdelingId);
    if (!await _isAfdelingAllowed(id)) return;
    final list = await getLaporanAbsensiList(afdelingId: id);
    list.removeWhere((e) => e.id == lapId);
    await replaceAllLaporanAbsensi(list, afdelingId: id);
  }
}
