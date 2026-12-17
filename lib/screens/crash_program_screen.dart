import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:excel/excel.dart' as xls;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/cloud_sync_service.dart';

class CrashKolomDef {
  final String key;
  final String label;
  final bool isNumeric;
  final bool enabled;

  const CrashKolomDef({
    required this.key,
    required this.label,
    this.isNumeric = true,
    this.enabled = true,
  });

  CrashKolomDef copyWith({
    String? label,
    bool? isNumeric,
    bool? enabled,
  }) =>
      CrashKolomDef(
        key: key,
        label: label ?? this.label,
        isNumeric: isNumeric ?? this.isNumeric,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'label': label,
        'isNumeric': isNumeric,
        'enabled': enabled,
      };

  factory CrashKolomDef.fromJson(Map<String, dynamic> j) => CrashKolomDef(
        key: (j['key'] ?? '').toString(),
        label: (j['label'] ?? '').toString(),
        isNumeric: j['isNumeric'] != false,
        enabled: j['enabled'] != false,
      );
}

String _normalizeSatuan(String? raw) {
  final s = (raw ?? '').trim().toLowerCase();
  if (s == 'pokok' || s == 'pkk') return 'Pokok';
  return 'Ha';
}
class MasterBlokRencana {
  final String blok;
  final double ha;
  final int pokok;
  final double plan;
  final String satuan;

  const MasterBlokRencana({
    required this.blok,
    required this.ha,
    required this.pokok,
    required this.plan,
    this.satuan = 'Ha',
  });

  MasterBlokRencana copyWith({
    String? blok,
    double? ha,
    int? pokok,
    double? plan,
    String? satuan,
  }) =>
      MasterBlokRencana(
        blok: blok ?? this.blok,
        ha: ha ?? this.ha,
        pokok: pokok ?? this.pokok,
        plan: plan ?? this.plan,
        satuan: satuan ?? this.satuan,
      );

  Map<String, dynamic> toJson() => {
        'blok': blok,
        'ha': ha,
        'pokok': pokok,
        'plan': plan,
        'satuan': _normalizeSatuan(satuan),
      };

  factory MasterBlokRencana.fromJson(Map<String, dynamic> j) =>
      MasterBlokRencana(
        blok: (j['blok'] ?? '').toString().toUpperCase(),
        ha: (j['ha'] as num?)?.toDouble() ?? 0,
        pokok: (j['pokok'] as num?)?.toInt() ?? 0,
        plan: (j['plan'] as num?)?.toDouble() ?? 0,
        satuan: _normalizeSatuan(j['satuan']?.toString()),
      );
}

class CrashBlokRecord {
  final String id;
  final String kategori;
  final String blok;
  final double ha;
  final int pokok;
  final double plan;
  final double hi;
  final double shi;
  final String satuan;
  final bool diinputHariIni;
  final Map<String, String> extraValues;

  const CrashBlokRecord({
    required this.id,
    required this.kategori,
    required this.blok,
    required this.ha,
    required this.pokok,
    required this.plan,
    required this.hi,
    required this.shi,
    this.satuan = 'Ha',
    this.diinputHariIni = false,
    this.extraValues = const {},
  });

  double get sisaPlan => (plan - shi) < 0 ? 0 : (plan - shi);
  double get persenRealisasi => plan > 0 ? ((shi / plan) * 100) : 0;

  CrashBlokRecord copyWith({
    String? kategori,
    String? blok,
    double? ha,
    int? pokok,
    double? plan,
    double? hi,
    double? shi,
    String? satuan,
    bool? diinputHariIni,
    Map<String, String>? extraValues,
  }) =>
      CrashBlokRecord(
        id: id,
        kategori: kategori ?? this.kategori,
        blok: blok ?? this.blok,
        ha: ha ?? this.ha,
        pokok: pokok ?? this.pokok,
        plan: plan ?? this.plan,
        hi: hi ?? this.hi,
        shi: shi ?? this.shi,
        satuan: satuan ?? this.satuan,
        diinputHariIni: diinputHariIni ?? this.diinputHariIni,
        extraValues: extraValues ?? this.extraValues,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kategori': kategori,
        'blok': blok,
        'ha': ha,
        'pokok': pokok,
        'plan': plan,
        'hi': hi,
        'shi': shi,
        'satuan': _normalizeSatuan(satuan),
        'diinputHariIni': diinputHariIni,
        'extraValues': extraValues,
      };

  factory CrashBlokRecord.fromJson(Map<String, dynamic> j) {
    final hiVal = (j['hi'] as num?)?.toDouble() ?? 0;
    return CrashBlokRecord(
      id: (j['id'] ?? '').toString(),
      kategori: (j['kategori'] ?? 'Tebas Gawangan').toString(),
      blok: (j['blok'] ?? '').toString().toUpperCase(),
      ha: (j['ha'] as num?)?.toDouble() ?? 0,
      pokok: (j['pokok'] as num?)?.toInt() ?? 0,
      plan: (j['plan'] as num?)?.toDouble() ?? 0,
      hi: hiVal,
      shi: (j['shi'] as num?)?.toDouble() ?? 0,
      satuan: _normalizeSatuan(j['satuan']?.toString()),
      diinputHariIni: j['diinputHariIni'] == true || hiVal > 0,
      extraValues: (j['extraValues'] is Map)
          ? (j['extraValues'] as Map).map(
              (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
            )
          : const {},
    );
  }
}
class CrashProgramScreen extends StatefulWidget {
  final DateTime? initialTanggal;
  final String? initialUnit;

  const CrashProgramScreen({
    super.key,
    this.initialTanggal,
    this.initialUnit,
  });

  @override
  State<CrashProgramScreen> createState() => _CrashProgramScreenState();
}

class _CrashProgramScreenState extends State<CrashProgramScreen> {
  static const String _storageKey = 'kencana_ops_crash_program_v3';
  static const String _bannerStorageKey = 'kencana_ops_crash_banner_v1';
  static const List<String> _legacyKeys = [
    'kencana_ops_crash_program_v2',
    'kencana_ops_crash_program_v1',
  ];

  late DateTime _tanggal;
  late String _unit;
  String _activeKategori = 'Tebas Gawangan';
  bool _isLoading = true;
  bool _isSyncing = false;
  bool _isExporting = false;

  Timer? _jamDetikTimer;
  DateTime _waktuSekarang = DateTime.now();

  String _teksBanner =
      'Fokus tuntas target Crash Program hari ini — aman, tertib & tepat sasaran.';
  String _labelBanner = 'NOTE & MOTIVASI HOST';
  bool _hostModeAktif = true;
  String _pinHost = '1234';

  List<String> _unitList = [
    'Plasma BSP',
    'Plasma MSM',
    'KOP. BSP',
    'KOP. MSM',
    'PT. STN',
  ];

  List<String> _jenisPekerjaanList = [
    'Tebas Gawangan',
    'Pruning',
  ];

  Map<String, String> _satuanPekerjaan = {
    'Tebas Gawangan': 'Ha',
    'Pruning': 'Pokok',
  };

  Map<String, double> _targetPekerjaan = {
    'Tebas Gawangan': 0,
    'Pruning': 0,
  };

  Map<String, List<MasterBlokRencana>> _masterBlokRencana = {};
  List<CrashKolomDef> _kolomTambahan = [];
  List<CrashBlokRecord> _records = [];
  final TextEditingController _catatanController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tanggal = widget.initialTanggal ?? DateTime.now();
    _unit = (widget.initialUnit ?? '').trim().isNotEmpty
        ? widget.initialUnit!.trim()
        : 'Plasma BSP';
    _loadData();
    _muatBannerHost();
    _jamDetikTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _waktuSekarang = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _jamDetikTimer?.cancel();
    _catatanController.dispose();
    super.dispose();
  }

  String _tglKey() => DateFormat('yyyy-MM-dd').format(_tanggal);
  String _masterBlokKey(String unit, String jenis) => '$unit|$jenis';

  String _fmtAngka(double v, String satuan) {
    if (_normalizeSatuan(satuan) == 'Pokok') {
      return NumberFormat('#,##0', 'id_ID').format(v.round());
    }
    return v.toStringAsFixed(2);
  }

  String _fmtPct(double v) => '${v.toStringAsFixed(1)}%';
  String _fmtHa(double v) => v.toStringAsFixed(2);
  String _fmtInt(num v) => NumberFormat('#,##0', 'id_ID').format(v.round());

  String _fmtKomaSatuan(double val, String satuan) {
    final norm = _normalizeSatuan(satuan);
    if (norm == 'Pokok') {
      return '${NumberFormat('#,##0', 'id_ID').format(val.round())} pokok';
    }
    final formatted = val.toStringAsFixed(2).replaceAll('.', ',');
    final clean = formatted.endsWith(',00')
        ? formatted.substring(0, formatted.length - 3)
        : (formatted.endsWith('0')
            ? formatted.substring(0, formatted.length - 1)
            : formatted);
    return '$clean Ha';
  }

  String _fmtKomaAngka(double val) {
    final formatted = val.toStringAsFixed(2).replaceAll('.', ',');
    if (formatted.endsWith(',00')) {
      return formatted.substring(0, formatted.length - 3);
    }
    if (formatted.endsWith('0')) {
      return formatted.substring(0, formatted.length - 1);
    }
    return formatted;
  }

  String _satuanAktifJenis(String jenis) {
    final fromMap = _satuanPekerjaan[jenis];
    if (fromMap != null && fromMap.trim().isNotEmpty) {
      return _normalizeSatuan(fromMap);
    }
    final blokMap = _rekapPerBlok(jenis);
    if (blokMap.isNotEmpty) {
      return _normalizeSatuan(blokMap.values.first.satuan);
    }
    return jenis.toLowerCase().contains('pruning') ? 'Pokok' : 'Ha';
  }
    Future<void> _muatBannerHost() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_bannerStorageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        final teks = (map['teks'] ?? '').toString().trim();
        final label = (map['label'] ?? '').toString().trim();
        final pin = (map['pin'] ?? '').toString().trim();
        if (teks.isNotEmpty) _teksBanner = teks;
        if (label.isNotEmpty) _labelBanner = label;
        if (pin.isNotEmpty) _pinHost = pin;
        _hostModeAktif = map['hostMode'] == true;
      });
    } catch (_) {}
  }

  Future<void> _simpanBannerHost() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _bannerStorageKey,
      jsonEncode({
        'teks': _teksBanner,
        'label': _labelBanner,
        'pin': _pinHost,
        'hostMode': _hostModeAktif,
      }),
    );
  }

  Future<bool> _verifikasiAksesHost() async {
    if (_hostModeAktif) return true;
    final pinCtrl = TextEditingController();
    bool salahPin = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setModal) => AlertDialog(
          title: const Text(
            'Verifikasi Akses Host',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Banner hanya dapat diubah oleh Host. Masukkan PIN Host untuk mengaktifkan mode Host:',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pinCtrl,
                autofocus: true,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'PIN Host',
                  errorText: salahPin ? 'PIN Host salah' : null,
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                if (pinCtrl.text.trim() == _pinHost) {
                  Navigator.pop(ctx, true);
                } else {
                  setModal(() => salahPin = true);
                }
              },
              child: const Text('Masuk Host'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && mounted) {
      setState(() => _hostModeAktif = true);
      await _simpanBannerHost();
      return true;
    }
    return false;
  }

  Future<void> _dialogEditBannerHost() async {
    final diizinkan = await _verifikasiAksesHost();
    if (!diizinkan || !mounted) return;

    final labelCtrl = TextEditingController(text: _labelBanner);
    final teksCtrl = TextEditingController(text: _teksBanner);
    final pinCtrl = TextEditingController(text: _pinHost);
    bool kunciSetelahSimpan = false;

    final simpan = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setModal) => AlertDialog(
          title: const Text(
            'Edit Banner Host (Motivasi / Note)',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: labelCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Judul Badge (Contoh: MOTIVASI / NOTE KERJA)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: teksCtrl,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Isi Kata Motivasi / Note Pekerjaan',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'PIN Host (Default: 1234)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Kunci akses edit setelah disimpan (Non-Host hanya baca)',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  value: kunciSetelahSimpan,
                  activeColor: const Color(0xFF065F46),
                  onChanged: (v) => setModal(() => kunciSetelahSimpan = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan Banner'),
            ),
          ],
        ),
      ),
    );

    if (simpan != true || !mounted) return;
    final teksBaru = teksCtrl.text.trim();
    final labelBaru = labelCtrl.text.trim();
    final pinBaru = pinCtrl.text.trim();

    setState(() {
      if (teksBaru.isNotEmpty) _teksBanner = teksBaru;
      if (labelBaru.isNotEmpty) _labelBanner = labelBaru.toUpperCase();
      if (pinBaru.isNotEmpty) _pinHost = pinBaru;
      _hostModeAktif = !kunciSetelahSimpan;
    });
    await _simpanBannerHost();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF065F46),
          content: Text(
            kunciSetelahSimpan
                ? 'Banner disimpan & mode Host dikunci.'
                : 'Banner Host berhasil diperbarui.',
          ),
        ),
      );
    }
  }

  Widget _buildWidgetJamBerdetik() {
    final jamDetikStr = DateFormat('HH:mm:ss').format(_waktuSekarang);
    final tanggalLengkap =
        DateFormat('EEEE, dd MMM yyyy', 'id_ID').format(_waktuSekarang);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF042F2E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFACC15).withOpacity(0.55)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFFFACC15).withOpacity(0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.schedule_rounded,
              color: Color(0xFFFACC15),
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$jamDetikStr WITA',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.6,
                  ),
                ),
                Text(
                  tanggalLengkap,
                  style: const TextStyle(
                    color: Color(0xFFA7F3D0),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'LIVE',
              style: TextStyle(
                color: Color(0xFFFEF08A),
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBannerMotivasiHost() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF064E3B), Color(0xFF065F46), Color(0xFF042F2E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFACC15), width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFACC15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _hostModeAktif
                          ? Icons.verified_user_rounded
                          : Icons.lock_rounded,
                      size: 12,
                      color: const Color(0xFF042F2E),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _hostModeAktif
                          ? 'HOST • $_labelBanner'
                          : 'TERKUNCI • $_labelBanner',
                      style: const TextStyle(
                        color: Color(0xFF042F2E),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: _dialogEditBannerHost,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _hostModeAktif
                            ? Icons.edit_note_rounded
                            : Icons.lock_open_rounded,
                        color: const Color(0xFFFEF08A),
                        size: 17,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _hostModeAktif ? 'Edit' : 'Buka Host',
                        style: const TextStyle(
                          color: Color(0xFFFEF08A),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '“$_teksBanner”',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontStyle: FontStyle.italic,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
    double _ambilShiKemarin(
    String jenis,
    String kodeBlok,
    Map<dynamic, dynamic>? byDateMap,
  ) {
    if (byDateMap == null) return 0;
    final targetBlok = kodeBlok.trim().toUpperCase();
    final tanggalKeys = byDateMap.keys
        .map((k) => k.toString())
        .where((k) => k.compareTo(_tglKey()) < 0)
        .toList()
      ..sort((a, b) => b.compareTo(a));

    for (final tKey in tanggalKeys) {
      final dayRaw = byDateMap[tKey];
      if (dayRaw is! Map) continue;
      final recs = dayRaw['records'];
      if (recs is! List) continue;

      double totalShiBlok = 0;
      bool ditemukan = false;
      for (final item in recs) {
        if (item is! Map) continue;
        final rec = CrashBlokRecord.fromJson(Map<String, dynamic>.from(item));
        if (rec.kategori == jenis &&
            rec.blok.trim().toUpperCase() == targetBlok) {
          ditemukan = true;
          final shiEfektif = rec.shi >= rec.hi ? rec.shi : rec.hi;
          if (shiEfektif > totalShiBlok) {
            totalShiBlok = shiEfektif;
          }
        }
      }
      if (ditemukan) return totalShiBlok;
    }
    return 0;
  }

  void _sinkronkanShiDenganKemarin(Map<dynamic, dynamic>? byDateMap) {
    for (int i = 0; i < _records.length; i++) {
      final r = _records[i];
      final shiLalu = _ambilShiKemarin(r.kategori, r.blok, byDateMap);
      final shiBaru = (shiLalu + r.hi) < 0 ? 0.0 : (shiLalu + r.hi);
      _records[i] = r.copyWith(shi: shiBaru);
    }
  }

  Future<String?> _readRawStorage(SharedPreferences prefs) async {
    final primary = prefs.getString(_storageKey);
    if (primary != null && primary.isNotEmpty) return primary;
    for (final k in _legacyKeys) {
      final old = prefs.getString(k);
      if (old != null && old.isNotEmpty) return old;
    }
    return null;
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = await _readRawStorage(prefs);
      _records = [];
      _catatanController.text = '';
      Map<dynamic, dynamic>? byDateMap;

      if (raw != null && raw.isNotEmpty) {
        final map = jsonDecode(raw) as Map<String, dynamic>;

        if (map['unitList'] is List) {
          final loadedUnits = (map['unitList'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toSet()
              .toList();
          if (loadedUnits.isNotEmpty) _unitList = loadedUnits;
        }

        if (map['unit'] is String &&
            (map['unit'] as String).trim().isNotEmpty &&
            widget.initialUnit == null) {
          _unit = (map['unit'] as String).trim();
        }
        if (!_unitList.contains(_unit)) _unitList.add(_unit);

        if (map['jenisPekerjaanList'] is List) {
          final loadedJenis = (map['jenisPekerjaanList'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toSet()
              .toList();
          if (loadedJenis.isNotEmpty) _jenisPekerjaanList = loadedJenis;
        }
        if (!_jenisPekerjaanList.contains(_activeKategori)) {
          _activeKategori = _jenisPekerjaanList.first;
        }

        if (map['satuanPekerjaan'] is Map) {
          (map['satuanPekerjaan'] as Map).forEach((k, v) {
            _satuanPekerjaan[k.toString()] = _normalizeSatuan(v?.toString());
          });
        }
        for (final j in _jenisPekerjaanList) {
          _satuanPekerjaan[j] = _normalizeSatuan(
            _satuanPekerjaan[j] ??
                (j.toLowerCase().contains('pruning') ? 'Pokok' : 'Ha'),
          );
        }

        final rawTarget = map['targetPekerjaan'] ?? map['targetPekerjaanHa'];
        if (rawTarget is Map) {
          rawTarget.forEach((k, v) {
            _targetPekerjaan[k.toString()] = (v as num?)?.toDouble() ?? 0;
          });
        }

        if (map['masterBlokRencana'] is Map) {
          final parsed = <String, List<MasterBlokRencana>>{};
          (map['masterBlokRencana'] as Map).forEach((k, v) {
            if (v is List) {
              parsed[k.toString()] = v
                  .whereType()
                  .map((item) =>
                      MasterBlokRencana.fromJson(Map<String, dynamic>.from(item)))
                  .where((m) => m.blok.isNotEmpty)
                  .toList();
            }
          });
          _masterBlokRencana = parsed;
        }

        if (map['kolomTambahan'] is List) {
          _kolomTambahan = (map['kolomTambahan'] as List)
              .whereType()
              .map((e) => CrashKolomDef.fromJson(Map<String, dynamic>.from(e)))
              .where((k) => k.key.isNotEmpty && k.label.isNotEmpty)
              .toList();
        }

        if (map['byDate'] is Map) {
          byDateMap = map['byDate'] as Map;
          if (byDateMap[_tglKey()] is Map) {
            final dayMap =
                Map<String, dynamic>.from(byDateMap[_tglKey()] as Map);
            _catatanController.text = (dayMap['catatan'] ?? '').toString();
            if (dayMap['records'] is List) {
              _records = (dayMap['records'] as List)
                  .whereType()
                  .map((e) =>
                      CrashBlokRecord.fromJson(Map<String, dynamic>.from(e)))
                  .toList();
            }
          }
        }
      }

      _sinkronMasterKeRecordsHariIni();
      _sinkronkanShiDenganKemarin(byDateMap);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _sinkronMasterKeRecordsHariIni() {
    for (final jenis in _jenisPekerjaanList) {
      final satuanJenis = _satuanAktifJenis(jenis);
      final masterList =
          _masterBlokRencana[_masterBlokKey(_unit, jenis)] ?? const [];
      for (final m in masterList) {
        final satuanBlok =
            _normalizeSatuan(m.satuan.isNotEmpty ? m.satuan : satuanJenis);
        final idx = _records.indexWhere(
          (r) =>
              r.kategori == jenis &&
              r.blok.trim().toUpperCase() == m.blok.trim().toUpperCase(),
        );
        if (idx < 0) {
          _records.add(
            CrashBlokRecord(
              id: '${jenis}_${m.blok}_${_tglKey()}',
              kategori: jenis,
              blok: m.blok.toUpperCase(),
              ha: m.ha,
              pokok: m.pokok,
              plan: m.plan,
              hi: 0,
              shi: 0,
              satuan: satuanBlok,
              diinputHariIni: false,
            ),
          );
        } else {
          final cur = _records[idx];
          _records[idx] = cur.copyWith(
            ha: cur.ha > 0 ? cur.ha : m.ha,
            pokok: cur.pokok > 0 ? cur.pokok : m.pokok,
            plan: cur.plan > 0 ? cur.plan : m.plan,
            satuan: satuanBlok,
          );
        }
      }
    }
  }

  Future<void> _saveData({bool showSnack = false}) async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> root = {};
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      root = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    }
    final byDate = (root['byDate'] is Map)
        ? Map<String, dynamic>.from(root['byDate'] as Map)
        : <String, dynamic>{};

    byDate[_tglKey()] = {
      'catatan': _catatanController.text.trim(),
      'records': _records.map((r) => r.toJson()).toList(),
    };

    root['unit'] = _unit;
    root['unitList'] = _unitList;
    root['jenisPekerjaanList'] = _jenisPekerjaanList;
    root['satuanPekerjaan'] = _satuanPekerjaan;
    root['targetPekerjaan'] = _targetPekerjaan;
    root['targetPekerjaanHa'] = _targetPekerjaan;
    root['masterBlokRencana'] = _masterBlokRencana.map(
      (k, list) => MapEntry(k, list.map((m) => m.toJson()).toList()),
    );
    root['updatedAt'] = DateTime.now().toIso8601String();
    root['kolomTambahan'] = _kolomTambahan.map((k) => k.toJson()).toList();
    root['byDate'] = byDate;

    await prefs.setString(_storageKey, jsonEncode(root));
    if (showSnack && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFF065F46),
          content: Text('Rencana & realisasi Crash Program tersimpan.'),
        ),
      );
    }
  }
    Future<void> _syncCloud() async {
    await _saveData(showSnack: false);
    if (!mounted) return;
    setState(() => _isSyncing = true);
    try {
      await CloudSyncService.pullAndMergeFromCloud();
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFF065F46),
            content: Text('Sinkronisasi cloud Crash Program selesai.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.orange,
            content: Text('Tersimpan lokal. Sync cloud akan dicoba ulang.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Map<String, CrashBlokRecord> _rekapPerBlok(
    String jenis, {
    bool hanyaDiinputHariIni = false,
  }) {
    final res = <String, CrashBlokRecord>{};
    final defaultSatuan = _satuanAktifJenis(jenis);

    for (final r in _records.where((item) => item.kategori == jenis)) {
      if (hanyaDiinputHariIni && !(r.diinputHariIni || r.hi > 0)) {
        continue;
      }
      final kode = r.blok.trim().toUpperCase();
      if (kode.isEmpty) continue;
      final satuan =
          _normalizeSatuan(r.satuan.isNotEmpty ? r.satuan : defaultSatuan);
      final shiOtomatis = r.shi >= r.hi ? r.shi : r.hi;

      final existing = res[kode];
      if (existing == null) {
        res[kode] = r.copyWith(
          blok: kode,
          shi: shiOtomatis,
          satuan: satuan,
          diinputHariIni: r.diinputHariIni || r.hi > 0,
        );
      } else {
        final mergedExtra = <String, String>{...existing.extraValues};
        r.extraValues.forEach((ek, ev) {
          final prevNum = double.tryParse(mergedExtra[ek] ?? '');
          final curNum = double.tryParse(ev);
          if (prevNum != null && curNum != null) {
            final sum = prevNum + curNum;
            mergedExtra[ek] = sum == sum.roundToDouble()
                ? sum.toInt().toString()
                : sum.toStringAsFixed(2);
          } else if (ev.trim().isNotEmpty) {
            mergedExtra[ek] = (mergedExtra[ek] ?? '').isEmpty
                ? ev
                : '${mergedExtra[ek]}, $ev';
          }
        });
        res[kode] = existing.copyWith(
          ha: existing.ha > 0 ? existing.ha : r.ha,
          pokok: existing.pokok > 0 ? existing.pokok : r.pokok,
          plan: existing.plan > 0 ? existing.plan : r.plan,
          hi: existing.hi + r.hi,
          shi: existing.shi + shiOtomatis,
          satuan: satuan,
          diinputHariIni:
              existing.diinputHariIni || r.diinputHariIni || r.hi > 0,
          extraValues: mergedExtra,
        );
      }
    }
    final sortedKeys = res.keys.toList()..sort();
    return {for (final k in sortedKeys) k: res[k]!};
  }

  Map<String, double> _ringkasanJenisPekerjaan(
    String jenis, {
    bool hanyaDiinputHariIni = false,
  }) {
    final blokMap = _rekapPerBlok(
      jenis,
      hanyaDiinputHariIni: hanyaDiinputHariIni,
    );
    double ha = 0, pokok = 0, planBlok = 0, hi = 0, shi = 0;
    for (final b in blokMap.values) {
      ha += b.ha;
      pokok += b.pokok.toDouble();
      planBlok += b.plan;
      hi += b.hi;
      shi += b.shi;
    }
    final targetOverride = _targetPekerjaan[jenis] ?? 0;
    final totalRencana =
        (!hanyaDiinputHariIni && targetOverride > 0) ? targetOverride : planBlok;
    final sisa = (totalRencana - shi) < 0 ? 0.0 : (totalRencana - shi);
    final persen = totalRencana > 0 ? ((shi / totalRencana) * 100) : 0.0;

    return {
      'ha': ha,
      'pokok': pokok,
      'planBlok': planBlok,
      'target': targetOverride,
      'rencana': totalRencana,
      'hi': hi,
      'shi': shi,
      'sisa': sisa,
      'persen': persen,
    };
  }
    Future<void> _editJenisPekerjaan(String jenisLama) async {
    final namaCtrl = TextEditingController(text: jenisLama);
    String satuanBaru = _satuanAktifJenis(jenisLama);
    final targetCtrl = TextEditingController(
      text: ((_targetPekerjaan[jenisLama] ?? 0) > 0)
          ? (_targetPekerjaan[jenisLama] ?? 0).toString()
          : '',
    );

    double parseD(String s) =>
        double.tryParse(s.replaceAll(',', '.').trim()) ?? 0;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setModal) => AlertDialog(
          title: const Text(
            'Edit Jenis Pekerjaan',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: namaCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama Jenis Pekerjaan',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: satuanBaru,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Satuan (Ha / Pokok)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Ha', child: Text('Hektare (Ha)')),
                    DropdownMenuItem(
                        value: 'Pokok', child: Text('Pokok (Pkk)')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setModal(() => satuanBaru = _normalizeSatuan(v));
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: targetCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Target Global ($satuanBaru)',
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;
    final jenisBaru = namaCtrl.text.trim();
    if (jenisBaru.isEmpty) return;

    final satNorm = _normalizeSatuan(satuanBaru);
    final targetVal = parseD(targetCtrl.text);

    setState(() {
      final idxList = _jenisPekerjaanList.indexOf(jenisLama);
      if (idxList >= 0) {
        if (jenisBaru != jenisLama && _jenisPekerjaanList.contains(jenisBaru)) {
          _jenisPekerjaanList.removeAt(idxList);
        } else {
          _jenisPekerjaanList[idxList] = jenisBaru;
        }
      }

      _satuanPekerjaan.remove(jenisLama);
      _satuanPekerjaan[jenisBaru] = satNorm;

      _targetPekerjaan.remove(jenisLama);
      _targetPekerjaan[jenisBaru] = targetVal;

      if (jenisBaru != jenisLama) {
        final keysToMove = _masterBlokRencana.keys
            .where((k) => k.endsWith('|$jenisLama'))
            .toList();
        for (final oldKey in keysToMove) {
          final prefix =
              oldKey.substring(0, oldKey.length - jenisLama.length - 1);
          final newKey = '$prefix|$jenisBaru';
          final oldList = _masterBlokRencana.remove(oldKey) ?? const [];
          final targetList = List<MasterBlokRencana>.from(
            _masterBlokRencana[newKey] ?? const [],
          );
          for (final m in oldList) {
            final i = targetList.indexWhere((x) => x.blok == m.blok);
            final updatedM = m.copyWith(satuan: satNorm);
            if (i >= 0) {
              targetList[i] = updatedM;
            } else {
              targetList.add(updatedM);
            }
          }
          _masterBlokRencana[newKey] = targetList;
        }
      } else {
        for (final k in _masterBlokRencana.keys.toList()) {
          if (k.endsWith('|$jenisBaru')) {
            _masterBlokRencana[k] = (_masterBlokRencana[k] ?? const [])
                .map((m) => m.copyWith(satuan: satNorm))
                .toList();
          }
        }
      }

      _records = _records.map((r) {
        if (r.kategori == jenisLama) {
          return r.copyWith(kategori: jenisBaru, satuan: satNorm);
        }
        return r;
      }).toList();

      if (_activeKategori == jenisLama) {
        _activeKategori = jenisBaru;
      }
    });

    await _saveData(showSnack: true);
  }

  Future<void> _hapusJenisPekerjaan(String jenis) async {
    if (_jenisPekerjaanList.length <= 1) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.orange,
            content: Text('Minimal harus ada 1 jenis pekerjaan.'),
          ),
        );
      }
      return;
    }

    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Hapus Jenis Pekerjaan',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
        ),
        content: Text(
          'Hapus "$jenis" beserta master blok dan data realisasi hari ini pada jenis tersebut?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (yakin != true) return;

    setState(() {
      _jenisPekerjaanList.remove(jenis);
      _satuanPekerjaan.remove(jenis);
      _targetPekerjaan.remove(jenis);
      _masterBlokRencana.removeWhere((k, _) => k.endsWith('|$jenis'));
      _records.removeWhere((r) => r.kategori == jenis);
      if (_activeKategori == jenis) {
        _activeKategori = _jenisPekerjaanList.first;
      }
    });

    await _saveData(showSnack: true);
  }
    Future<void> _bukaDialogPengaturan() async {
    final unitCtrl = TextEditingController();
    final jenisCtrl = TextEditingController();
    String modalJenis = _activeKategori;
    String modalSatuan = _satuanAktifJenis(modalJenis);

    final targetCtrl = TextEditingController(
      text: ((_targetPekerjaan[modalJenis] ?? 0) > 0)
          ? (_targetPekerjaan[modalJenis] ?? 0).toString()
          : '',
    );
    final blokCtrl = TextEditingController();
    final haCtrl = TextEditingController();
    final pokokCtrl = TextEditingController();
    final planBlokCtrl = TextEditingController();

    double parseD(String s) =>
        double.tryParse(s.replaceAll(',', '.').trim()) ?? 0;
    int parseI(String s) =>
        int.tryParse(s.replaceAll(RegExp(r'[^0-9-]'), '')) ?? 0;

    void terapkanSatuanKeSemuaBlokJenis(String jenis, String satuanBaru) {
      final norm = _normalizeSatuan(satuanBaru);
      _satuanPekerjaan[jenis] = norm;
      final keyBlok = _masterBlokKey(_unit, jenis);
      final masterList = List<MasterBlokRencana>.from(
        _masterBlokRencana[keyBlok] ?? const [],
      );
      _masterBlokRencana[keyBlok] =
          masterList.map((m) => m.copyWith(satuan: norm)).toList();

      for (int i = 0; i < _records.length; i++) {
        if (_records[i].kategori == jenis) {
          _records[i] = _records[i].copyWith(satuan: norm);
        }
      }
    }

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setModal) {
          final keyBlok = _masterBlokKey(_unit, modalJenis);
          final listBlok = List<MasterBlokRencana>.from(
            _masterBlokRencana[keyBlok] ?? const [],
          );

          return AlertDialog(
            title: const Text(
              'Pengaturan Crash Program',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('1. Tambah Unit / Afdeling',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: unitCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              hintText: 'Contoh: Plasma BSP / Divisi 1',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ElevatedButton(
                          onPressed: () async {
                            final u = unitCtrl.text.trim();
                            if (u.isEmpty) return;
                            setModal(() {
                              if (!_unitList.contains(u)) _unitList.add(u);
                              _unit = u;
                            });
                            if (mounted) setState(() {});
                            unitCtrl.clear();
                            _sinkronMasterKeRecordsHariIni();
                            await _saveData(showSnack: true);
                          },
                          child: const Text('Tambah'),
                        ),
                      ],
                    ),
                    const Divider(height: 18),
                    const Text('2. Jenis Pekerjaan, Satuan & Target',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: jenisCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              hintText: 'Tambah jenis pekerjaan...',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ElevatedButton(
                          onPressed: () async {
                            final j = jenisCtrl.text.trim();
                            if (j.isEmpty) return;
                            setModal(() {
                              if (!_jenisPekerjaanList.contains(j)) {
                                _jenisPekerjaanList.add(j);
                              }
                              _satuanPekerjaan[j] =
                                  j.toLowerCase().contains('pruning')
                                      ? 'Pokok'
                                      : 'Ha';
                              _targetPekerjaan[j] ??= 0;
                              modalJenis = j;
                              modalSatuan = _satuanPekerjaan[j]!;
                              _activeKategori = j;
                              targetCtrl.text =
                                  (_targetPekerjaan[j] ?? 0) > 0
                                      ? (_targetPekerjaan[j] ?? 0).toString()
                                      : '';
                            });
                            if (mounted) setState(() {});
                            jenisCtrl.clear();
                            await _saveData(showSnack: true);
                          },
                          child: const Text('Tambah'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: modalJenis,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pilih Jenis Pekerjaan',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _jenisPekerjaanList
                          .map((j) =>
                              DropdownMenuItem(value: j, child: Text(j)))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setModal(() {
                          modalJenis = v;
                          modalSatuan = _satuanAktifJenis(v);
                          _activeKategori = v;
                          targetCtrl.text = (_targetPekerjaan[v] ?? 0) > 0
                              ? (_targetPekerjaan[v] ?? 0).toString()
                              : '';
                        });
                        if (mounted) setState(() {});
                      },
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: modalSatuan,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Satuan Plan & Realisasi (Ha / Pokok)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'Ha', child: Text('Hektare (Ha)')),
                        DropdownMenuItem(
                            value: 'Pokok', child: Text('Pokok (Pkk)')),
                      ],
                      onChanged: (val) async {
                        if (val == null) return;
                        setModal(() {
                          modalSatuan = _normalizeSatuan(val);
                          terapkanSatuanKeSemuaBlokJenis(
                              modalJenis, modalSatuan);
                        });
                        if (mounted) setState(() {});
                        await _saveData(showSnack: true);
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: targetCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                    decimal: true),
                            decoration: InputDecoration(
                              labelText: 'Target $modalJenis ($modalSatuan)',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ElevatedButton(
                          onPressed: () async {
                            final t = parseD(targetCtrl.text);
                            setModal(() => _targetPekerjaan[modalJenis] = t);
                            if (mounted) setState(() {});
                            await _saveData(showSnack: true);
                          },
                          child: const Text('Set Target'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final targetEdit = modalJenis;
                              Navigator.pop(ctx);
                              await _editJenisPekerjaan(targetEdit);
                            },
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Edit Pekerjaan'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                            ),
                            onPressed: () async {
                              final targetHapus = modalJenis;
                              Navigator.pop(ctx);
                              await _hapusJenisPekerjaan(targetHapus);
                            },
                            icon: const Icon(Icons.delete_outline, size: 16),
                            label: const Text('Hapus'),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 18),
                    Text('3. Master Blok Rencana ($_unit • $modalJenis)',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: blokCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Kode Blok (Contoh: A01)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: haCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Luas (Ha)',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: pokokCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Pokok',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: planBlokCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: InputDecoration(
                              labelText: 'Plan Blok ($modalSatuan)',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ElevatedButton(
                          onPressed: () async {
                            final kode = blokCtrl.text.trim().toUpperCase();
                            if (kode.isEmpty) return;
                            final item = MasterBlokRencana(
                              blok: kode,
                              ha: parseD(haCtrl.text),
                              pokok: parseI(pokokCtrl.text),
                              plan: parseD(planBlokCtrl.text),
                              satuan: modalSatuan,
                            );
                            final current = List<MasterBlokRencana>.from(
                              _masterBlokRencana[keyBlok] ?? const [],
                            );
                            final idx =
                                current.indexWhere((x) => x.blok == kode);
                            if (idx >= 0) {
                              current[idx] = item;
                            } else {
                              current.add(item);
                            }
                            setModal(() {
                              _masterBlokRencana[keyBlok] = current;
                              _sinkronMasterKeRecordsHariIni();
                            });
                            if (mounted) setState(() {});
                            blokCtrl.clear();
                            haCtrl.clear();
                            pokokCtrl.clear();
                            planBlokCtrl.clear();
                            await _saveData(showSnack: true);
                          },
                          child: const Text('Simpan Blok'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...listBlok.map(
                      (b) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Blok ${b.blok} • ${_fmtHa(b.ha)} Ha • ${_fmtInt(b.pokok)} Pkk',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        subtitle: Text(
                          'Plan: ${_fmtAngka(b.plan, b.satuan)} ${b.satuan}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.red, size: 20),
                          onPressed: () async {
                            final next = List<MasterBlokRencana>.from(
                                _masterBlokRencana[keyBlok] ?? const [])
                              ..removeWhere((x) => x.blok == b.blok);
                            setModal(() => _masterBlokRencana[keyBlok] = next);
                            if (mounted) setState(() {});
                            await _saveData();
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Selesai'),
              ),
            ],
          );
        },
      ),
    );
    }
    Future<void> _dialogKelolaKolom() async {
    final namaCtrl = TextEditingController();
    bool isNumericBaru = true;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setModal) => AlertDialog(
          title: const Text(
            'Pengelola Kolom Tambahan',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Atur kolom tambahan untuk rincian blok, export Excel & laporan:',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: namaCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama Kolom (Contoh: TK / HK / Keterangan)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Tipe Angka (Numeric)',
                          style: TextStyle(fontSize: 12)),
                      Switch(
                        value: isNumericBaru,
                        activeColor: const Color(0xFF065F46),
                        onChanged: (v) => setModal(() => isNumericBaru = v),
                      ),
                    ],
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF065F46),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        final label = namaCtrl.text.trim();
                        if (label.isEmpty) return;
                        final slug = label
                            .toLowerCase()
                            .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
                            .replaceAll(RegExp(r'^_|_$'), '');
                        final key = slug.isEmpty
                            ? 'kol_${DateTime.now().millisecondsSinceEpoch}'
                            : '${slug}_${_kolomTambahan.length + 1}';

                        setModal(() {
                          _kolomTambahan.add(
                            CrashKolomDef(
                              key: key,
                              label: label,
                              isNumeric: isNumericBaru,
                              enabled: true,
                            ),
                          );
                        });
                        if (mounted) setState(() {});
                        namaCtrl.clear();
                        await _saveData(showSnack: true);
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tambah Kolom'),
                    ),
                  ),
                  const Divider(height: 18),
                  if (_kolomTambahan.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Belum ada kolom tambahan.',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    )
                  else
                    ..._kolomTambahan.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final col = entry.value;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Switch(
                          value: col.enabled,
                          activeColor: const Color(0xFF065F46),
                          onChanged: (val) async {
                            setModal(() {
                              _kolomTambahan[idx] = col.copyWith(enabled: val);
                            });
                            if (mounted) setState(() {});
                            await _saveData();
                          },
                        ),
                        title: Text(
                          col.label,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 12.5),
                        ),
                        subtitle: Text(
                          col.isNumeric ? 'Tipe: Angka' : 'Tipe: Teks',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.red, size: 20),
                          onPressed: () async {
                            setModal(() => _kolomTambahan.removeAt(idx));
                            if (mounted) setState(() {});
                            await _saveData();
                          },
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _dialogUpdateHiBlok(CrashBlokRecord record) async {
    String satuanDipilih = _normalizeSatuan(record.satuan.isNotEmpty
        ? record.satuan
        : _satuanAktifJenis(record.kategori));

    final hiCtrl = TextEditingController(
      text: satuanDipilih == 'Pokok'
          ? record.hi.round().toString()
          : record.hi.toString(),
    );
    final shiCtrl = TextEditingController(
      text: satuanDipilih == 'Pokok'
          ? record.shi.round().toString()
          : record.shi.toString(),
    );
    final planCtrl = TextEditingController(
      text: satuanDipilih == 'Pokok'
          ? record.plan.round().toString()
          : record.plan.toString(),
    );
    final haCtrl = TextEditingController(text: record.ha.toString());
    final pokokCtrl = TextEditingController(text: record.pokok.toString());

    final extraCtrls = <String, TextEditingController>{
      for (final col in _kolomTambahan.where((c) => c.enabled))
        col.key: TextEditingController(text: record.extraValues[col.key] ?? ''),
    };

    double parseD(String s) =>
        double.tryParse(s.replaceAll(',', '.').trim()) ?? 0;
    int parseI(String s) =>
        int.tryParse(s.replaceAll(RegExp(r'[^0-9-]'), '')) ?? 0;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setModal) => AlertDialog(
          title: Text(
            'Update Realisasi — Blok ${record.blok}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: satuanDipilih,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Satuan Plan & Realisasi',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Ha', child: Text('Hektare (Ha)')),
                    DropdownMenuItem(
                        value: 'Pokok', child: Text('Pokok (Pkk)')),
                  ],
                  onChanged: (val) {
                    if (val == null) return;
                    setModal(() => satuanDipilih = _normalizeSatuan(val));
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: hiCtrl,
                  autofocus: true,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Realisasi HI ($satuanDipilih)',
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: shiCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Realisasi SHI ($satuanDipilih)',
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: planCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Plan / Rencana Blok ($satuanDipilih)',
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: haCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Luas (Ha)',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: pokokCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Pokok',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                ...extraCtrls.entries.map((e) {
                  final colDef = _kolomTambahan
                      .firstWhere((c) => c.key == e.key, orElse: () {
                    return CrashKolomDef(key: e.key, label: e.key);
                  });
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: TextField(
                      controller: e.value,
                      keyboardType: colDef.isNumeric
                          ? const TextInputType.numberWithOptions(decimal: true)
                          : TextInputType.text,
                      decoration: InputDecoration(
                        labelText: colDef.label,
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final prefs = await SharedPreferences.getInstance();
      Map<dynamic, dynamic>? byDateMap;
      final rawPrefs = prefs.getString(_storageKey);
      if (rawPrefs != null && rawPrefs.isNotEmpty) {
        final decoded = jsonDecode(rawPrefs);
        if (decoded is Map && decoded['byDate'] is Map) {
          byDateMap = decoded['byDate'] as Map;
        }
      }

      final newHi = parseD(hiCtrl.text);
      final shiLalu = _ambilShiKemarin(record.kategori, record.blok, byDateMap);
      final shiDariHi = (shiLalu + newHi) < 0 ? 0.0 : (shiLalu + newHi);
      final inputShi = parseD(shiCtrl.text);
      final newShi = (inputShi != record.shi) ? inputShi : shiDariHi;

      final nextExtra = <String, String>{...record.extraValues};
      extraCtrls.forEach((k, ctrl) {
        nextExtra[k] = ctrl.text.trim();
      });

      final updated = record.copyWith(
        hi: newHi,
        shi: newShi,
        plan: parseD(planCtrl.text),
        ha: parseD(haCtrl.text),
        pokok: parseI(pokokCtrl.text),
        satuan: satuanDipilih,
        diinputHariIni: true,
        extraValues: nextExtra,
      );

      setState(() {
        _satuanPekerjaan[record.kategori] = satuanDipilih;
        final idx = _records.indexWhere((r) => r.id == record.id);
        if (idx >= 0) {
          _records[idx] = updated;
        } else {
          _records.add(updated);
        }
      });
      await _saveData(showSnack: true);
    }
  }
    String _susunLaporanWaElegan() {
    final tglStr = DateFormat('dd-MM-yyyy').format(_tanggal);
    final aktifKolom = _kolomTambahan.where((c) => c.enabled).toList();
    final buf = StringBuffer()
      ..writeln('Laporan Realisasi Crash program')
      ..writeln('Tanggal : $tglStr')
      ..writeln('Afdeling : $_unit');

    for (final jenis in _jenisPekerjaanList) {
      final satuanDefault = _satuanAktifJenis(jenis);
      final blokMap = _rekapPerBlok(jenis);

      buf
        ..writeln()
        ..writeln('-$jenis');

      if (blokMap.isEmpty) {
        buf
          ..writeln('Blok : -')
          ..writeln('Realisasi HI/SHI : -');
        continue;
      }

      blokMap.forEach((kodeBlok, b) {
        final satB =
            _normalizeSatuan(b.satuan.isNotEmpty ? b.satuan : satuanDefault);
        final hiTxt = _fmtKomaSatuan(b.hi, satB);
        final shiTxt = _fmtKomaSatuan(b.shi, satB);

        buf
          ..writeln()
          ..writeln('Blok : $kodeBlok')
          ..writeln('Realisasi HI/SHI : $hiTxt / $shiTxt');

        for (final col in aktifKolom) {
          final rawVal = (b.extraValues[col.key] ?? '').trim();
          if (rawVal.isEmpty) continue;
          String valTampil = rawVal;
          if (col.isNumeric) {
            final parsed = double.tryParse(rawVal.replaceAll(',', '.'));
            if (parsed != null) {
              valTampil = _fmtKomaAngka(parsed);
            }
          }
          if (col.label.trim().toLowerCase() == 'tk') {
            buf.writeln('TK : $valTampil org');
          } else {
            buf.writeln('${col.label} :$valTampil');
          }
        }
      });
    }

    final catatan = _catatanController.text.trim();
    if (catatan.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('Catatan : $catatan');
    }
    return buf.toString().trim();
  }

  Future<void> _bagikanLaporanWa() async {
    await _saveData(showSnack: false);
    await Share.share(_susunLaporanWaElegan());
  }

  Future<void> _exportExcelCrashProgram() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      await _saveData(showSnack: false);
      final excel = xls.Excel.createExcel();
      final tglFile = DateFormat('yyyyMMdd').format(_tanggal);
      final tglLabel = DateFormat('dd-MM-yyyy').format(_tanggal);
      final aktifKolom = _kolomTambahan.where((c) => c.enabled).toList();

      final rekapSheet = excel['Rekap Jenis Pekerjaan'];
      excel.setDefaultSheet('Rekap Jenis Pekerjaan');

      rekapSheet.appendRow([
        xls.TextCellValue('REKAP TOTAL CRASH PROGRAM PER JENIS PEKERJAAN'),
      ]);
      rekapSheet.appendRow([
        xls.TextCellValue('Unit: $_unit \vert{} Tanggal:$tglLabel'),
      ]);
      rekapSheet.appendRow([]);
      rekapSheet.appendRow([
        xls.TextCellValue('Jenis Pekerjaan'),
        xls.TextCellValue('Satuan'),
        xls.TextCellValue('Jumlah Blok'),
        xls.TextCellValue('Luas (Ha)'),
        xls.TextCellValue('Jumlah Pokok'),
        xls.TextCellValue('Plan / Target'),
        xls.TextCellValue('Realisasi HI'),
        xls.TextCellValue('Realisasi SHI'),
        xls.TextCellValue('Sisa Plan'),
        xls.TextCellValue('Persentase Realisasi (%)'),
      ]);

      xls.CellValue cellNilaiSatuan(double val, String satuan) {
        if (_normalizeSatuan(satuan) == 'Pokok') {
          return xls.IntCellValue(val.round());
        }
        return xls.DoubleCellValue(double.parse(val.toStringAsFixed(2)));
      }

      for (final jenis in _jenisPekerjaanList) {
        final satuan = _satuanAktifJenis(jenis);
        final ring = _ringkasanJenisPekerjaan(jenis);
        final jmlBlok = _rekapPerBlok(jenis).length;
        rekapSheet.appendRow([
          xls.TextCellValue(jenis),
          xls.TextCellValue(satuan),
          xls.IntCellValue(jmlBlok),
          xls.DoubleCellValue(double.parse(ring['ha']!.toStringAsFixed(2))),
          xls.IntCellValue(ring['pokok']!.round()),
          cellNilaiSatuan(ring['rencana']!, satuan),
          cellNilaiSatuan(ring['hi']!, satuan),
          cellNilaiSatuan(ring['shi']!, satuan),
          cellNilaiSatuan(ring['sisa']!, satuan),
          xls.DoubleCellValue(
              double.parse(ring['persen']!.toStringAsFixed(1))),
        ]);
      }

      for (final jenis in _jenisPekerjaanList) {
        final satuan = _satuanAktifJenis(jenis);
        final safeSheet = jenis.length > 31 ? jenis.substring(0, 31) : jenis;
        final sheet = excel[safeSheet];
        sheet.appendRow([
          xls.TextCellValue(
              'Rekap Per Blok - $jenis (Satuan: $satuan) -$tglLabel'),
        ]);
        sheet.appendRow([
          xls.TextCellValue('No'),
          xls.TextCellValue('Blok'),
          xls.TextCellValue('Satuan'),
          xls.TextCellValue('Luas (Ha)'),
          xls.TextCellValue('Jumlah Pokok'),
          xls.TextCellValue('Plan Blok ($satuan)'),
          xls.TextCellValue('Realisasi HI ($satuan)'),
          xls.TextCellValue('Realisasi SHI ($satuan)'),
          xls.TextCellValue('Sisa Plan ($satuan)'),
          xls.TextCellValue('Persentase Realisasi (%)'),
          ...aktifKolom.map((c) => xls.TextCellValue(c.label)),
        ]);

        final blokMap = _rekapPerBlok(jenis);
        int no = 1;
        blokMap.forEach((kodeBlok, b) {
          final satB =
              _normalizeSatuan(b.satuan.isNotEmpty ? b.satuan : satuan);
          sheet.appendRow([
            xls.IntCellValue(no++),
            xls.TextCellValue(kodeBlok),
            xls.TextCellValue(satB),
            xls.DoubleCellValue(double.parse(b.ha.toStringAsFixed(2))),
            xls.IntCellValue(b.pokok),
            cellNilaiSatuan(b.plan, satB),
            cellNilaiSatuan(b.hi, satB),
            cellNilaiSatuan(b.shi, satB),
            cellNilaiSatuan(b.sisaPlan, satB),
            xls.DoubleCellValue(
                double.parse(b.persenRealisasi.toStringAsFixed(1))),
            ...aktifKolom.map((c) {
              final rawVal = (b.extraValues[c.key] ?? '').trim();
              if (c.isNumeric) {
                final numVal = double.tryParse(rawVal.replaceAll(',', '.'));
                if (numVal != null) {
                  return xls.DoubleCellValue(numVal);
                }
              }
              return xls.TextCellValue(rawVal);
            }),
          ]);
        });
      }

      final bytes = excel.encode();
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final safeUnit = _unit.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final file =
          File('${dir.path}/Crash_Program_${safeUnit}_$tglFile.xlsx');
      await file.writeAsBytes(bytes, flush: true);

      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Laporan Excel Crash Program ($_unit) -$tglLabel',
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }
    Future<void> _bukaPosterCrashProgram() async {
    await _saveData(showSnack: false);
    if (!mounted) return;
    final tglStr = DateFormat('EEEE, dd MMM yyyy', 'id_ID').format(_tanggal);
    String modePoster = 'harian';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setSheet) {
          final jenisHariIni = _jenisPekerjaanList.where((jenis) {
            final ringHi = _ringkasanJenisPekerjaan(jenis,
                hanyaDiinputHariIni: true);
            return (ringHi['hi'] ?? 0) > 0 ||
                _rekapPerBlok(jenis, hanyaDiinputHariIni: true).isNotEmpty;
          }).toList();

          return Container(
            margin: const EdgeInsets.only(top: 56),
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(
                            child: Text('Poster Harian',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                          selected: modePoster == 'harian',
                          selectedColor: const Color(0xFF064E3B),
                          labelStyle: TextStyle(
                            color: modePoster == 'harian'
                                ? Colors.white
                                : const Color(0xFF064E3B),
                          ),
                          onSelected: (_) =>
                              setSheet(() => modePoster = 'harian'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(
                            child: Text('Poster Global (SHI vs Plan)',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                          selected: modePoster == 'global',
                          selectedColor: const Color(0xFF064E3B),
                          labelStyle: TextStyle(
                            color: modePoster == 'global'
                                ? Colors.white
                                : const Color(0xFF064E3B),
                          ),
                          onSelected: (_) =>
                              setSheet(() => modePoster = 'global'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF042F2E), Color(0xFF065F46)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: const Color(0xFFFACC15), width: 1.5),
                    ),
                    child: modePoster == 'harian'
                        ? _buildKontenPosterHarian(tglStr, jenisHariIni)
                        : _buildKontenPosterGlobal(tglStr),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Tutup'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await _bagikanLaporanWa();
                          },
                          icon: const Icon(Icons.share, size: 17),
                          label: const Text('Share WA',
                              style: TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLogoKencanaPoster() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF022C22).withOpacity(0.9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFACC15), width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.asset(
              'assets/images/logo_kencana.png',
              width: 24,
              height: 24,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFFACC15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'KA',
                  style: TextStyle(
                    color: Color(0xFF042F2E),
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 7),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'KENCANA AGRI',
                style: TextStyle(
                  color: Color(0xFFFACC15),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  height: 1.05,
                ),
              ),
              Text(
                'OPS DAILY',
                style: TextStyle(
                  color: Color(0xFFA7F3D0),
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabelPosterExcel({
    required String satuan,
    required Map<String, CrashBlokRecord> blokMap,
    required bool modeHarian,
    double totalPlan = 0,
    double totalHi = 0,
    double totalShi = 0,
    double totalSisa = 0,
    double totalPersen = 0,
  }) {
    if (blokMap.isEmpty) {
      return Align(
        alignment: Alignment.center,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white24),
          ),
          child: Text(
            modeHarian
                ? 'Belum ada realisasi HI diinput pada tanggal ini.'
                : 'Belum ada blok terdaftar pada pekerjaan ini.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 10.5),
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.center,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(
            color: const Color(0xFFFACC15).withOpacity(0.7),
            width: 0.9,
          ),
          children: [
            TableRow(
              decoration: const BoxDecoration(color: Color(0xFF022C22)),
              children: [
                _selHeaderExcel('BLOK'),
                _selHeaderExcel('PLAN'),
                if (modeHarian) _selHeaderExcel('HI'),
                _selHeaderExcel('SHI'),
                _selHeaderExcel('SISA'),
                _selHeaderExcel('%'),
              ],
            ),
            ...blokMap.entries.toList().asMap().entries.map((rowEntry) {
              final idx = rowEntry.key;
              final kodeBlok = rowEntry.value.key;
              final b = rowEntry.value.value;
              final satB =
                  _normalizeSatuan(b.satuan.isNotEmpty ? b.satuan : satuan);
              final bgRow = idx.isEven
                  ? Colors.white.withOpacity(0.11)
                  : Colors.white.withOpacity(0.05);

              return TableRow(
                decoration: BoxDecoration(color: bgRow),
                children: [
                  _selDataExcel(kodeBlok, bold: true, alignLeft: true),
                  _selDataExcel(_fmtAngka(b.plan, satB)),
                  if (modeHarian)
                    _selDataExcel('+${_fmtAngka(b.hi, satB)}',
                        highlightGold: true),
                  _selDataExcel(_fmtAngka(b.shi, satB), bold: true),
                  _selDataExcel(_fmtAngka(b.sisaPlan, satB)),
                  _selDataExcel(_fmtPct(b.persenRealisasi),
                      highlightGold: b.persenRealisasi >= 100),
                ],
              );
            }),
            TableRow(
              decoration: BoxDecoration(
                  color: const Color(0xFFFACC15).withOpacity(0.22)),
              children: [
                _selDataExcel('TOTAL',
                    bold: true, alignLeft: true, highlightGold: true),
                _selDataExcel(_fmtAngka(totalPlan, satuan),
                    bold: true, highlightGold: true),
                if (modeHarian)
                  _selDataExcel('+${_fmtAngka(totalHi, satuan)}',
                      bold: true, highlightGold: true),
                _selDataExcel(_fmtAngka(totalShi, satuan),
                    bold: true, highlightGold: true),
                _selDataExcel(_fmtAngka(totalSisa, satuan),
                    bold: true, highlightGold: true),
                _selDataExcel(_fmtPct(totalPersen),
                    bold: true, highlightGold: true),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _selHeaderExcel(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Color(0xFFFACC15),
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _selDataExcel(
    String text, {
    bool bold = false,
    bool alignLeft = false,
    bool highlightGold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5.5),
      child: Text(
        text,
        textAlign: alignLeft ? TextAlign.left : TextAlign.right,
        style: TextStyle(
          color: highlightGold ? const Color(0xFFFEF08A) : Colors.white,
          fontSize: 10.5,
          fontWeight: bold || highlightGold ? FontWeight.w800 : FontWeight.w600,
        ),
      ),
    );
  }
    Widget _buildKontenPosterHarian(String tglStr, List<String> jenisHariIni) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildLogoKencanaPoster(),
            Text(
              tglStr,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'POSTER HARIAN (SHI KEMARIN + HI)',
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          'Unit: $_unit • Rekap Realisasi Hari Ini per Kolom',
          style: const TextStyle(
            color: Color(0xFFA7F3D0),
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        if (jenisHariIni.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.2)),
            ),
            child: const Text(
              'Belum ada pekerjaan & realisasi yang diinput pada tanggal ini.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          )
        else
          ...jenisHariIni.map((jenis) {
            final satuan = _satuanAktifJenis(jenis);
            final ring =
                _ringkasanJenisPekerjaan(jenis, hanyaDiinputHariIni: true);
            final blokHariIni =
                _rekapPerBlok(jenis, hanyaDiinputHariIni: true);

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: const Color(0xFFFACC15).withOpacity(0.55)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${jenis.toUpperCase()} ($satuan)',
                          style: const TextStyle(
                            color: Color(0xFFFACC15),
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'HI: +${_fmtAngka(ring['hi'] ?? 0, satuan)} • SHI: ${_fmtAngka(ring['shi'] ?? 0, satuan)} $satuan',
                          style: const TextStyle(
                            color: Color(0xFFFEF08A),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _buildTabelPosterExcel(
                      satuan: satuan,
                      blokMap: blokHariIni,
                      modeHarian: true,
                      totalPlan: ring['rencana'] ?? 0,
                      totalHi: ring['hi'] ?? 0,
                      totalShi: ring['shi'] ?? 0,
                      totalSisa: ring['sisa'] ?? 0,
                      totalPersen: ring['persen'] ?? 0,
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildKontenPosterGlobal(String tglStr) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildLogoKencanaPoster(),
            Text(
              tglStr,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'REALISASI CRASH PROGRAM SHI VS PLAN BY BLOK',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14.5,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          'Unit: $_unit • Tabel Progres SHI vs Plan per Blok',
          style: const TextStyle(
            color: Color(0xFFA7F3D0),
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        ..._jenisPekerjaanList.map((jenis) {
          final satuan = _satuanAktifJenis(jenis);
          final ring = _ringkasanJenisPekerjaan(jenis);
          final blokMap = _rekapPerBlok(jenis);

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: const Color(0xFFFACC15).withOpacity(0.55)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${jenis.toUpperCase()} ($satuan)',
                        style: const TextStyle(
                          color: Color(0xFFFACC15),
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        'SHI ${_fmtAngka(ring['shi'] ?? 0, satuan)} / Plan ${_fmtAngka(ring['rencana'] ?? 0, satuan)} (${_fmtPct(ring['persen'] ?? 0)})',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildTabelPosterExcel(
                    satuan: satuan,
                    blokMap: blokMap,
                    modeHarian: false,
                    totalPlan: ring['rencana'] ?? 0,
                    totalHi: ring['hi'] ?? 0,
                    totalShi: ring['shi'] ?? 0,
                    totalSisa: ring['sisa'] ?? 0,
                    totalPersen: ring['persen'] ?? 0,
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tglLabel = DateFormat('dd MMM yyyy', 'id_ID').format(_tanggal);
    final blokMap = _rekapPerBlok(_activeKategori);
    final ring = _ringkasanJenisPekerjaan(_activeKategori);
    final satuanAktif = _satuanAktifJenis(_activeKategori);
    final aktifKolom = _kolomTambahan.where((c) => c.enabled).toList();

    final unitItems = <String>{..._unitList, _unit}.toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF042F2E),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'CRASH PROGRAM',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
            Text(
              'Rencana & Realisasi HI/SHI (Ha & Pokok)',
              style: TextStyle(fontSize: 10.5, color: Color(0xFFA7F3D0)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Pengaturan (Pekerjaan, Satuan, Unit, Blok & Target)',
            onPressed: _bukaDialogPengaturan,
            icon: const Icon(Icons.settings),
          ),
          IconButton(
            tooltip: 'Kelola Kolom',
            onPressed: _dialogKelolaKolom,
            icon: const Icon(Icons.view_column_outlined),
          ),
          IconButton(
            tooltip: 'Sync Cloud',
            onPressed: _isSyncing ? null : _syncCloud,
            icon: const Icon(Icons.cloud_sync),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF065F46),
        foregroundColor: Colors.white,
        onPressed: () => _bukaDialogPengaturan(),
        icon: const Icon(Icons.tune),
        label: const Text('Pengaturan',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF064E3B)),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
              children: [
                _buildWidgetJamBerdetik(),
                const SizedBox(height: 10),
                _buildBannerMotivasiHost(),
                const SizedBox(height: 10),
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  await _saveData();
                                  if (!mounted) return;
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _tanggal,
                                    firstDate: DateTime(2023, 1, 1),
                                    lastDate: DateTime(2035, 12, 31),
                                  );
                                  if (picked != null) {
                                    setState(() => _tanggal = picked);
                                    await _loadData();
                                  }
                                },
                                icon:
                                    const Icon(Icons.calendar_today, size: 16),
                                label: Text('Tgl: $tglLabel'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _unit,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Unit / Afdeling',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                items: unitItems
                                    .map((u) => DropdownMenuItem(
                                          value: u,
                                          child: Text(u,
                                              overflow: TextOverflow.ellipsis),
                                        ))
                                    .toList(),
                                onChanged: (val) async {
                                  if (val == null) return;
                                  await _saveData();
                                  setState(() => _unit = val);
                                  await _loadData();
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: _jenisPekerjaanList.map((jenis) {
                                    final aktif = _activeKategori == jenis;
                                    final satJ = _satuanAktifJenis(jenis);
                                    return Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: ChoiceChip(
                                        label: Text('$jenis ($satJ)'),
                                        selected: aktif,
                                        selectedColor: const Color(0xFF065F46),
                                        labelStyle: TextStyle(
                                          color: aktif
                                              ? Colors.white
                                              : const Color(0xFF064E3B),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                        onSelected: (_) => setState(
                                            () => _activeKategori = jenis),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Edit $_activeKategori',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.edit_outlined,
                                  size: 18, color: Color(0xFF065F46)),
                              onPressed: () =>
                                  _editJenisPekerjaan(_activeKategori),
                            ),
                            IconButton(
                              tooltip: 'Hapus $_activeKategori',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.delete_outline,
                                  size: 18, color: Colors.red),
                              onPressed: () =>
                                  _hapusJenisPekerjaan(_activeKategori),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF064E3B),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$_activeKategori ($satuanAktif)',
                            style: const TextStyle(
                              color: Color(0xFFFACC15),
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            'Realisasi: ${_fmtPct(ring['persen'] ?? 0)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Plan: ${_fmtAngka(ring['rencana'] ?? 0, satuanAktif)} $satuanAktif | HI: ${_fmtAngka(ring['hi'] ?? 0, satuanAktif)} $satuanAktif | SHI: ${_fmtAngka(ring['shi'] ?? 0, satuanAktif)} $satuanAktif | Sisa: ${_fmtAngka(ring['sisa'] ?? 0, satuanAktif)} $satuanAktif',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Blok: ${blokMap.length} • Luas: ${_fmtHa(ring['ha'] ?? 0)} Ha • Pokok: ${_fmtInt(ring['pokok'] ?? 0)}',
                        style: const TextStyle(
                          color: Color(0xFFA7F3D0),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                                const SizedBox(height: 10),
                const Text(
                  'REKAPAN REALISASI HI & SHI PER BLOK',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF064E3B),
                  ),
                ),
                const SizedBox(height: 6),
                if (blokMap.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Text(
                      'Belum ada blok rencana. Buka Pengaturan untuk menambah jenis pekerjaan, satuan (Ha/Pokok), unit, blok, dan target/plan.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54, fontSize: 12.5),
                    ),
                  )
                else
                  ...blokMap.entries.map((entry) {
                    final b = entry.value;
                    final satB = _normalizeSatuan(
                        b.satuan.isNotEmpty ? b.satuan : satuanAktif);
                    final rawItems = _records
                        .where((r) =>
                            r.kategori == _activeKategori &&
                            r.blok.trim().toUpperCase() == entry.key)
                        .toList();
                    final targetRecord = rawItems.isNotEmpty ? rawItems.last : b;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Blok ${entry.key} • ${_fmtPct(b.persenRealisasi)} ($satB)',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF064E3B),
                                  ),
                                ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF1D4ED8),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8),
                                  ),
                                  onPressed: () =>
                                      _dialogUpdateHiBlok(targetRecord),
                                  icon: const Icon(Icons.edit, size: 16),
                                  label: const Text('Update HI',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                            Text(
                              'Luas: ${_fmtHa(b.ha)} Ha | Pokok: ${_fmtInt(b.pokok)} | Plan: ${_fmtAngka(b.plan, satB)} $satB',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.black87),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'HI: ${_fmtAngka(b.hi, satB)} $satB | SHI: ${_fmtAngka(b.shi, satB)} $satB | Sisa Plan: ${_fmtAngka(b.sisaPlan, satB)} $satB',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF065F46),
                              ),
                            ),
                            ...aktifKolom.map((col) {
                              final v = (b.extraValues[col.key] ?? '').trim();
                              if (v.isEmpty) return const SizedBox.shrink();
                              return Text(
                                '${col.label}: $v',
                                style: const TextStyle(
                                    fontSize: 11.5, color: Colors.black54),
                              );
                            }),
                          ],
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 8),
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'REKAP TOTAL BERDASARKAN JENIS PEKERJAAN',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF064E3B),
                          ),
                        ),
                        const Divider(height: 14),
                        ..._jenisPekerjaanList.map((jenis) {
                          final d = _ringkasanJenisPekerjaan(jenis);
                          final satJ = _satuanAktifJenis(jenis);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '$jenis ($satJ)',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      _fmtPct(d['persen'] ?? 0),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF047857),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  'Plan: ${_fmtAngka(d['rencana'] ?? 0, satJ)} $satJ | HI: ${_fmtAngka(d['hi'] ?? 0, satJ)} $satJ | SHI: ${_fmtAngka(d['shi'] ?? 0, satJ)} $satJ | Sisa: ${_fmtAngka(d['sisa'] ?? 0, satJ)} $satJ',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF065F46),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _catatanController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Catatan Lapangan Crash Program',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => _saveData(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF064E3B),
                          side: const BorderSide(color: Color(0xFF064E3B)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed:
                            _isExporting ? null : _exportExcelCrashProgram,
                        icon: const Icon(Icons.table_chart_outlined, size: 18),
                        label: Text(
                          _isExporting ? 'Ekspor...' : 'Excel (.xlsx)',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF064E3B),
                          side: const BorderSide(color: Color(0xFF064E3B)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _bukaPosterCrashProgram,
                        icon: const Icon(Icons.image_outlined, size: 18),
                        label: const Text(
                          'Poster',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _bagikanLaporanWa,
                        icon: const Icon(Icons.send, size: 17),
                        label: const Text(
                          'Share WA',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
