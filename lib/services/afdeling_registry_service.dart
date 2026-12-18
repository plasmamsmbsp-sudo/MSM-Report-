import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class AfdelingProfile {
  final String id; // contoh: 'msm', 'bsp', 'afd_1734500000'
  final String kode; // contoh: 'MSM', 'BSP', 'AFD3'
  final String nama; // contoh: 'Plasma MSM', 'Plasma BSP'
  final String estate; // contoh: 'PT.STN'
  final String koperasiDefault; // contoh: 'KOP. MSM'
  final bool isProtectedByHostPin;
  final bool isBuiltin;

  const AfdelingProfile({
    required this.id,
    required this.kode,
    required this.nama,
    this.estate = 'PT.STN',
    this.koperasiDefault = '',
    this.isProtectedByHostPin = false,
    this.isBuiltin = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'kode': kode,
        'nama': nama,
        'estate': estate,
        'koperasiDefault': koperasiDefault,
        'isProtectedByHostPin': isProtectedByHostPin,
        'isBuiltin': isBuiltin,
      };

  factory AfdelingProfile.fromMap(Map<String, dynamic> map) => AfdelingProfile(
        id: (map['id'] ?? '').toString(),
        kode: (map['kode'] ?? '').toString(),
        nama: (map['nama'] ?? '').toString(),
        estate: (map['estate'] ?? 'PT.STN').toString(),
        koperasiDefault: (map['koperasiDefault'] ?? '').toString(),
        isProtectedByHostPin: map['isProtectedByHostPin'] == true,
        isBuiltin: map['isBuiltin'] == true,
      );
}

class AfdelingRegistryService {
  static const String _keyProfiles = 'kencana_afdeling_profiles_v1';
  static const String _keyActiveId = 'kencana_active_afdeling_id_v1';

  static const List<AfdelingProfile> builtinProfiles = [
    AfdelingProfile(
      id: 'msm',
      kode: 'MSM',
      nama: 'Plasma MSM',
      estate: 'PT.STN',
      koperasiDefault: 'KOP. MSM',
      isProtectedByHostPin: false,
      isBuiltin: true,
    ),
    AfdelingProfile(
      id: 'bsp',
      kode: 'BSP',
      nama: 'Plasma BSP',
      estate: 'PT.STN',
      koperasiDefault: 'KOP. BSP',
      isProtectedByHostPin: true,
      isBuiltin: true,
    ),
  ];

  static String normalizeId(String raw) {
    final cleaned = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? 'afd_custom' : cleaned;
  }

  static Future<List<AfdelingProfile>> getProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyProfiles);
    if (raw == null || raw.trim().isEmpty) {
      await saveProfiles(builtinProfiles);
      return List<AfdelingProfile>.from(builtinProfiles);
    }

    try {
      final decoded = json.decode(raw) as List;
      final list = decoded
          .map((e) => AfdelingProfile.fromMap(Map<String, dynamic>.from(e)))
          .where((e) => e.id.isNotEmpty)
          .toList();

      final mapById = {for (final p in list) p.id: p};
      for (final b in builtinProfiles) {
        mapById.putIfAbsent(b.id, () => b);
      }
      return mapById.values.toList();
    } catch (_) {
      return List<AfdelingProfile>.from(builtinProfiles);
    }
  }

  static Future<void> saveProfiles(List<AfdelingProfile> profiles) async {
    final prefs = await SharedPreferences.getInstance();
    final mapById = <String, AfdelingProfile>{
      for (final b in builtinProfiles) b.id: b,
    };
    for (final p in profiles) {
      if (p.id.trim().isEmpty) continue;
      mapById[p.id] = p;
    }
    await prefs.setString(
      _keyProfiles,
      json.encode(mapById.values.map((e) => e.toMap()).toList()),
    );
  }

  static Future<AfdelingProfile> addAfdeling({
    required String nama,
    required String kode,
    String estate = 'PT.STN',
    String koperasiDefault = '',
  }) async {
    final profiles = await getProfiles();
    final baseId = normalizeId(kode.isNotEmpty ? kode : nama);
    var candidateId = baseId;
    var counter = 2;
    while (profiles.any((p) => p.id == candidateId)) {
      candidateId = '${baseId}_$counter';
      counter++;
    }

    final cleanKode = kode.trim().isEmpty
        ? candidateId.toUpperCase()
        : kode.trim().toUpperCase();
    final created = AfdelingProfile(
      id: candidateId,
      kode: cleanKode,
      nama: nama.trim(),
      estate: estate.trim().isEmpty ? 'PT.STN' : estate.trim(),
      koperasiDefault: koperasiDefault.trim().isEmpty
          ? 'KOP. $cleanKode'
          : koperasiDefault.trim(),
      isProtectedByHostPin: false,
      isBuiltin: false,
    );

    profiles.add(created);
    await saveProfiles(profiles);
    return created;
  }

  static Future<bool> removeCustomAfdeling(String id) async {
    if (id == 'msm' || id == 'bsp') return false;
    final profiles = await getProfiles();
    profiles.removeWhere((p) => p.id == id && !p.isBuiltin);
    await saveProfiles(profiles);

    final activeId = await getActiveAfdelingId();
    if (activeId == id) {
      await setActiveAfdelingId('msm');
    }
    return true;
  }

  static Future<String> getActiveAfdelingId() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_keyActiveId);
    if (id == null || id.trim().isEmpty) return 'msm';
    return id;
  }

  static Future<void> setActiveAfdelingId(String afdelingId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyActiveId, normalizeId(afdelingId));
  }

  static Future<AfdelingProfile> getActiveAfdeling() async {
    final id = await getActiveAfdelingId();
    final list = await getProfiles();
    return list.firstWhere(
      (p) => p.id == id,
      orElse: () => builtinProfiles.first,
    );
  }

  static String keyLaporan(String afdelingId) =>
      'kencana_ops_laporan_${normalizeId(afdelingId)}_v1';
  static String keyKategori(String afdelingId) =>
      'kencana_ops_kategori_${normalizeId(afdelingId)}_v1';
  static String keyKoperasi(String afdelingId) =>
      'kencana_ops_koperasi_${normalizeId(afdelingId)}_v1';
  static String keyMandor(String afdelingId) =>
      'kencana_ops_mandor_${normalizeId(afdelingId)}_v1';
  static String keyBlokMaster(String afdelingId) =>
      'kencana_ops_blok_master_${normalizeId(afdelingId)}_v1';
  static String keyPemanen(String afdelingId) =>
      'kencana_ops_pemanen_${normalizeId(afdelingId)}_v1';
  static String keyKaryawanAbsensi(String afdelingId) =>
      'kencana_karyawan_absensi_${normalizeId(afdelingId)}_v1';
  static String keyLaporanAbsensi(String afdelingId) =>
      'kencana_laporan_absensi_${normalizeId(afdelingId)}_v1';

  static String cloudMasterRecordId(String afdelingId) =>
      'master_data_config_${normalizeId(afdelingId)}';
}
