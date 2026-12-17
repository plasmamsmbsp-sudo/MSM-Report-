import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/cloud_sync_service.dart';

class AbsensiKemandoranHubScreen extends StatefulWidget {
  final DateTime? initialTanggal;
  final String? initialKoperasi;
  final String? initialEstate;

  const AbsensiKemandoranHubScreen({
    super.key,
    this.initialTanggal,
    this.initialKoperasi,
    this.initialEstate,
  });

  @override
  State<AbsensiKemandoranHubScreen> createState() =>
      _AbsensiKemandoranHubScreenState();
}

class _AbsensiKemandoranHubScreenState
    extends State<AbsensiKemandoranHubScreen> {
  static const String _prefsKey = 'kencana_absensi_kemandoran_hub_v6';
  static const String _masterRosterKey = 'kencana_master_roster_absensi_v6';

  static const List<String> _statusOptions = [
    'Hadir',
    'Sakit',
    'Mangkir',
    'Izin',
    'Cuti',
    'Training',
    'Keluar',
    'Masuk (Baru)',
  ];

  late DateTime _tanggal;
  late String _koperasi;
  late String _estate;

  String _selectedMandor = 'Mandor Panen';
  String _selectedKategori = 'Panen';
  bool _isLoading = true;
  bool _isSaving = false;
  String? _fotoDokumentasiPath;

  final List<String> _unitMasterList = [
    'KOP. BSP',
    'KOP. MSM',
    'PT. STN',
    'Plasma BSP',
    'Plasma MSM',
  ];

  final List<String> _mandorList = [
    'SUPERVISI',
    'Mandor Panen',
    'Mandor Rawat',
    'Mandor Loading',
  ];

  final Map<String, List<String>> _kategoriPerMandor = {
    'SUPERVISI': ['Supervisi'],
    'Mandor Panen': ['Panen', 'Kutipan Brondolan', 'Langsir'],
    'Mandor Rawat': ['Semprot & Manual', 'Pupuk', 'Oles Anak Kayu'],
    'Mandor Loading': ['Loading / Muat TBS', 'Angkut PKS'],
  };

  Map<String, List<String>> _masterAnggota = {};
  Map<String, String> _kehadiranHarian = {};
  Map<String, String> _catatanHarian = {};
  Map<String, String> _fotoDokumentasiHarian = {};

  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _kategoriBaruController = TextEditingController();
  final TextEditingController _catatanController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
// --- AKHIR BAGIAN 1 ---
    @override
  void initState() {
    super.initState();
    _tanggal = widget.initialTanggal ?? DateTime.now();

    final rawKop = (widget.initialKoperasi ?? '').trim();
    final upperKop = rawKop.toUpperCase();
    if (upperKop.contains('MSM')) {
      _koperasi = upperKop.contains('KOP') ? 'KOP. MSM' : 'Plasma MSM';
    } else if (upperKop.contains('STN')) {
      _koperasi = 'PT. STN';
    } else if (upperKop.contains('BSP')) {
      _koperasi = upperKop.contains('KOP') ? 'KOP. BSP' : 'Plasma BSP';
    } else if (rawKop.isNotEmpty) {
      _koperasi = rawKop;
    } else {
      _koperasi = 'KOP. BSP';
    }

    if (!_unitMasterList.contains(_koperasi)) {
      _unitMasterList.add(_koperasi);
    }

    _estate = (widget.initialEstate ?? '').trim().isNotEmpty
        ? widget.initialEstate!.trim()
        : 'PT.STN';

    _loadHubData();
  }

  @override
  void dispose() {
    _namaController.dispose();
    _kategoriBaruController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  String _tglKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  String _rosterKey() => '$_koperasi|$_selectedMandor|$_selectedKategori';
  String _absenKey(String nama) =>
      '${_tglKey(_tanggal)}|$_koperasi|$_selectedMandor|$_selectedKategori|$nama';
  String _scopeKey() =>
      '${_tglKey(_tanggal)}|$_koperasi|$_selectedMandor|$_selectedKategori';

  Map<String, List<String>> _parseRosterMap(dynamic rawMap) {
    final res = <String, List<String>>{};
    if (rawMap is Map) {
      rawMap.forEach((k, v) {
        if (v is List) {
          final seen = <String>{};
          final list = <String>[];
          for (final item in v) {
            final clean = item.toString().trim();
            if (clean.isNotEmpty && seen.add(clean)) {
              list.add(clean);
            }
          }
          res[k.toString()] = list;
        }
      });
    }
    return res;
  }

  void _gabungkanMasterRoster(Map<String, List<String>> sumber) {
    sumber.forEach((k, listNama) {
      final existing = List<String>.from(_masterAnggota[k] ?? const []);
      final seen = existing.toSet();
      for (final nama in listNama) {
        final clean = nama.trim();
        if (clean.isNotEmpty && seen.add(clean)) {
          existing.add(clean);
        }
      }
      _masterAnggota[k] = existing;
    });
  }

  Future<void> _simpanMasterRosterSaja() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_masterRosterKey, jsonEncode(_masterAnggota));
  }

  Future<void> _loadHubData() async {
    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();

      // Muat master roster dari key v6 maupun versi sebelumnya bila ada
      for (final k in [
        _masterRosterKey,
        'kencana_master_roster_absensi_v5',
        'kencana_master_roster_absensi_v4',
        'kencana_master_roster_absensi_v3',
      ]) {
        final rawM = prefs.getString(k);
        if (rawM != null && rawM.isNotEmpty) {
          _gabungkanMasterRoster(_parseRosterMap(jsonDecode(rawM)));
        }
      }

      for (final pKey in [
        _prefsKey,
        'kencana_absensi_kemandoran_hub_v5',
        'kencana_absensi_kemandoran_hub_v4',
        'kencana_absensi_kemandoran_hub_v3',
      ]) {
        final raw = prefs.getString(pKey);
        if (raw != null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw) as Map<String, dynamic>;

          if (decoded['unitMasterList'] is List) {
            final loadedUnits = (decoded['unitMasterList'] as List)
                .map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty)
                .toList();
            if (loadedUnits.isNotEmpty) {
              _unitMasterList
                ..clear()
                ..addAll(loadedUnits);
            }
          }

          if (decoded['mandorList'] is List) {
            final loadedMandor = (decoded['mandorList'] as List)
                .map((e) => e.toString().trim())
                .where((e) => e.isNotEmpty)
                .toList();
            if (loadedMandor.isNotEmpty) {
              _mandorList
                ..clear()
                ..addAll(loadedMandor);
            }
          }

          if (decoded['kategoriPerMandor'] is Map) {
            final mapKat = decoded['kategoriPerMandor'] as Map<String, dynamic>;
            _kategoriPerMandor.clear();
            mapKat.forEach((k, v) {
              if (v is List) {
                _kategoriPerMandor[k] = v
                    .map((item) => item.toString().trim())
                    .where((item) => item.isNotEmpty)
                    .toList();
              }
            });
          }

          if (decoded['masterAnggota'] is Map) {
            _gabungkanMasterRoster(_parseRosterMap(decoded['masterAnggota']));
          }

          if (decoded['kehadiranHarian'] is Map && _kehadiranHarian.isEmpty) {
            _kehadiranHarian =
                (decoded['kehadiranHarian'] as Map<String, dynamic>).map(
              (k, v) => MapEntry(k, v.toString()),
            );
          }

          if (decoded['catatanHarian'] is Map && _catatanHarian.isEmpty) {
            _catatanHarian =
                (decoded['catatanHarian'] as Map<String, dynamic>).map(
              (k, v) => MapEntry(k, v.toString()),
            );
          }

          if (decoded['fotoDokumentasiHarian'] is Map &&
              _fotoDokumentasiHarian.isEmpty) {
            _fotoDokumentasiHarian =
                (decoded['fotoDokumentasiHarian'] as Map<String, dynamic>).map(
              (k, v) => MapEntry(k, v.toString()),
            );
          }
          break;
        }
      }

      if (!_unitMasterList.contains(_koperasi)) _unitMasterList.add(_koperasi);
      if (!_mandorList.contains(_selectedMandor)) {
        _selectedMandor = _mandorList.first;
      }
      final kats = _currentKategoriList();
      if (!kats.contains(_selectedKategori)) _selectedKategori = kats.first;
      _catatanController.text = _catatanHarian[_scopeKey()] ?? '';
      _fotoDokumentasiPath = _fotoDokumentasiHarian[_scopeKey()];
      await _simpanMasterRosterSaja();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
// --- AKHIR BAGIAN 2 ---
    Future<void> _persistHubData({bool showSnack = false}) async {
    setState(() => _isSaving = true);
    try {
      final scope = _scopeKey();
      _catatanHarian[scope] = _catatanController.text.trim();
      if (_fotoDokumentasiPath != null && _fotoDokumentasiPath!.isNotEmpty) {
        _fotoDokumentasiHarian[scope] = _fotoDokumentasiPath!;
      } else {
        _fotoDokumentasiHarian.remove(scope);
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_masterRosterKey, jsonEncode(_masterAnggota));

      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'updatedAt': DateTime.now().toIso8601String(),
          'unitMasterList': _unitMasterList,
          'mandorList': _mandorList,
          'kategoriPerMandor': _kategoriPerMandor,
          'masterAnggota': _masterAnggota,
          'kehadiranHarian': _kehadiranHarian,
          'catatanHarian': _catatanHarian,
          'fotoDokumentasiHarian': _fotoDokumentasiHarian,
        }),
      );

      if (showSnack && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFF065F46),
            content: Text('Master data karyawan & absensi tersimpan.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  List<String> _currentKategoriList() {
    final list = _kategoriPerMandor[_selectedMandor];
    return (list == null || list.isEmpty) ? ['Umum'] : list;
  }

  List<String> _currentAnggotaList() {
    final exact = _masterAnggota[_rosterKey()];
    if (exact != null && exact.isNotEmpty) {
      return List<String>.from(exact);
    }
    // Jika roster spesifik belum diisi, ambil dari roster mandor yang sama di unit ini
    final mandorPrefix = '$_koperasi|$_selectedMandor|';
    for (final entry in _masterAnggota.entries) {
      if (entry.key.startsWith(mandorPrefix) && entry.value.isNotEmpty) {
        return List<String>.from(entry.value);
      }
    }
    return const <String>[];
  }

  Future<void> _tambahAnggota() async {
    final nama = _namaController.text.trim();
    if (nama.isEmpty) return;

    final key = _rosterKey();
    final baseList = List<String>.from(_currentAnggotaList());
    if (!baseList.contains(nama)) {
      baseList.add(nama);
    }
    _masterAnggota[key] = baseList;
    _kehadiranHarian[_absenKey(nama)] ??= 'Hadir';
    _namaController.clear();

    setState(() {});
    await _simpanMasterRosterSaja();
    await _persistHubData();
  }

  Future<void> _editNamaAnggota(int index, String namaLama) async {
    final ctrl = TextEditingController(text: namaLama);
    final namaBaru = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Nama Karyawan'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nama Karyawan',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (namaBaru == null || namaBaru.isEmpty || namaBaru == namaLama) return;

    final key = _rosterKey();
    final list = List<String>.from(_currentAnggotaList());
    if (index >= 0 && index < list.length) {
      list[index] = namaBaru;
    } else {
      final idxOld = list.indexOf(namaLama);
      if (idxOld >= 0) list[idxOld] = namaBaru;
    }
    _masterAnggota[key] = list;

    final oldAbsenKey = _absenKey(namaLama);
    final newAbsenKey = _absenKey(namaBaru);
    if (_kehadiranHarian.containsKey(oldAbsenKey)) {
      _kehadiranHarian[newAbsenKey] = _kehadiranHarian.remove(oldAbsenKey)!;
    }

    setState(() {});
    await _simpanMasterRosterSaja();
    await _persistHubData();
  }

  Future<void> _hapusNamaAnggota(String nama) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Nama Karyawan?'),
        content: Text('Hapus "$nama" dari master absensi $_selectedMandor?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (yakin != true) return;

    final key = _rosterKey();
    final list = List<String>.from(_currentAnggotaList())..remove(nama);
    _masterAnggota[key] = list;
    _kehadiranHarian.remove(_absenKey(nama));

    setState(() {});
    await _simpanMasterRosterSaja();
    await _persistHubData();
  }

  Future<void> _setStatusAnggota(String nama, String status) async {
    setState(() => _kehadiranHarian[_absenKey(nama)] = status);
    await _persistHubData();
  }

  Future<void> _setSemuaHadir() async {
    final anggota = _currentAnggotaList();
    if (anggota.isEmpty) return;
    setState(() {
      _masterAnggota[_rosterKey()] = List<String>.from(anggota);
      for (final nama in anggota) {
        _kehadiranHarian[_absenKey(nama)] = 'Hadir';
      }
    });
    await _simpanMasterRosterSaja();
    await _persistHubData(showSnack: true);
  }
// --- AKHIR BAGIAN 3 ---
   void _migrasikanKeyMasterDanAbsensi({
    String? oldUnit,
    String? newUnit,
    String? oldMandor,
    String? newMandor,
    String? oldKat,
    String? newKat,
  }) {
    final uOld = oldUnit ?? _koperasi;
    final uNew = newUnit ?? _koperasi;
    final mOld = oldMandor ?? _selectedMandor;
    final mNew = newMandor ?? _selectedMandor;
    final kOld = oldKat ?? _selectedKategori;
    final kNew = newKat ?? _selectedKategori;

    final oldRosterKey = '$uOld|$mOld|$kOld';
    final newRosterKey = '$uNew|$mNew|$kNew';
    if (oldRosterKey != newRosterKey &&
        _masterAnggota.containsKey(oldRosterKey)) {
      final listLama = List<String>.from(_masterAnggota.remove(oldRosterKey)!);
      _masterAnggota[newRosterKey] = <String>{
        ...?_masterAnggota[newRosterKey],
        ...listLama,
      }.toList();
    }

    final oldScopePrefix = '${_tglKey(_tanggal)}|$uOld|$mOld|$kOld';
    final newScopePrefix = '${_tglKey(_tanggal)}|$uNew|$mNew|$kNew';
    if (oldScopePrefix != newScopePrefix) {
      final absenKeysToMove = _kehadiranHarian.keys
          .where((k) => k.startsWith('$oldScopePrefix|'))
          .toList();
      for (final ak in absenKeysToMove) {
        final suffix = ak.substring(oldScopePrefix.length);
        final val = _kehadiranHarian.remove(ak);
        if (val != null) _kehadiranHarian['$newScopePrefix$suffix'] = val;
      }
      if (_catatanHarian.containsKey(oldScopePrefix)) {
        _catatanHarian[newScopePrefix] =
            _catatanHarian.remove(oldScopePrefix)!;
      }
      if (_fotoDokumentasiHarian.containsKey(oldScopePrefix)) {
        _fotoDokumentasiHarian[newScopePrefix] =
            _fotoDokumentasiHarian.remove(oldScopePrefix)!;
      }
    }
  }

  Future<void> _sinkronCloud({bool showSnack = false}) async {
    await _persistHubData(showSnack: false);
    if (!mounted) return;
    setState(() => _isSaving = true);
    try {
      await CloudSyncService.pullAndMergeFromCloud();
      await _loadHubData();
      if (showSnack && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFF065F46),
            content: Text('Sinkronisasi cloud & master data selesai.'),
          ),
        );
      }
    } catch (_) {
      if (showSnack && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.orange,
            content: Text('Data tersimpan lokal. Cloud akan dicoba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pilihTanggal() async {
    await _persistHubData();
    if (!mounted) return;
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(2023, 1, 1),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked != null) {
      setState(() {
        _tanggal = picked;
        _catatanController.text = _catatanHarian[_scopeKey()] ?? '';
        _fotoDokumentasiPath = _fotoDokumentasiHarian[_scopeKey()];
      });
    }
  }

  Future<void> _pilihFotoDokumentasi(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() {
          _fotoDokumentasiPath = picked.path;
          _fotoDokumentasiHarian[_scopeKey()] = picked.path;
        });
        await _persistHubData(showSnack: true);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.orange,
          content: Text('Gagal mengambil foto dokumentasi.'),
        ),
      );
    }
  }

  Future<void> _bukaEditSeluruhMasterDialog() async {
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setModalState) {
          final currentKats = List<String>.from(_currentKategoriList());
          final currentRoster = List<String>.from(_currentAnggotaList());

          Future<void> editStringItem({
            required String title,
            required String initialValue,
            required Future<void> Function(String baru) onSaved,
          }) async {
            final ctrl = TextEditingController(text: initialValue);
            final baru = await showDialog<String>(
              context: innerCtx,
              builder: (dCtx) => AlertDialog(
                title: Text(title),
                content: TextField(
                  controller: ctrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dCtx),
                    child: const Text('Batal'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(dCtx, ctrl.text.trim()),
                    child: const Text('Simpan'),
                  ),
                ],
              ),
            );
            if (baru != null && baru.isNotEmpty && baru != initialValue) {
              await onSaved(baru);
              setModalState(() {});
              if (mounted) setState(() {});
              await _simpanMasterRosterSaja();
              await _persistHubData();
            }
          }

          Future<void> hapusItemMaster({
            required String label,
            required Future<void> Function() onDelete,
          }) async {
            final konfirmasi = await showDialog<bool>(
              context: innerCtx,
              builder: (dCtx) => AlertDialog(
                title: const Text('Hapus Master Data?'),
                content: Text('Yakin ingin menghapus "$label"?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dCtx, false),
                    child: const Text('Batal'),
                  ),
                  ElevatedButton(
                    style:
                        ElevatedButton.styleFrom(backgroundColor: Colors.red),
                    onPressed: () => Navigator.pop(dCtx, true),
                    child: const Text('Hapus',
                        style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            );
            if (konfirmasi == true) {
              await onDelete();
              setModalState(() {});
              if (mounted) setState(() {});
              await _simpanMasterRosterSaja();
              await _persistHubData();
            }
          }

          return AlertDialog(
            title: const Text(
              'Pengaturan & Edit Master Data',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('1. Master Unit / Koperasi',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    ...List.generate(_unitMasterList.length, (i) {
                      final u = _unitMasterList[i];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(u),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit,
                                  color: Color(0xFF1D4ED8), size: 20),
                              onPressed: () => editStringItem(
                                title: 'Edit Nama Unit',
                                initialValue: u,
                                onSaved: (baru) async {
                                  _migrasikanKeyMasterDanAbsensi(
                                      oldUnit: u, newUnit: baru);
                                  _unitMasterList[i] = baru;
                                  if (_koperasi == u) _koperasi = baru;
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  color: Colors.red, size: 20),
                              onPressed: _unitMasterList.length <= 1
                                  ? null
                                  : () => hapusItemMaster(
                                        label: u,
                                        onDelete: () async {
                                          _unitMasterList.removeAt(i);
                                          if (_koperasi == u) {
                                            _koperasi = _unitMasterList.first;
                                          }
                                        },
                                      ),
                            ),
                          ],
                        ),
                      );
                    }),
                    const Divider(),
                    const Text('2. Master Kemandoran',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    ...List.generate(_mandorList.length, (i) {
                      final m = _mandorList[i];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(m),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit,
                                  color: Color(0xFF1D4ED8), size: 20),
                              onPressed: () => editStringItem(
                                title: 'Edit Nama Kemandoran',
                                initialValue: m,
                                onSaved: (baru) async {
                                  final kats = _kategoriPerMandor.remove(m);
                                  _mandorList[i] = baru;
                                  if (kats != null) {
                                    _kategoriPerMandor[baru] = kats;
                                    for (final k in kats) {
                                      _migrasikanKeyMasterDanAbsensi(
                                        oldMandor: m,
                                        newMandor: baru,
                                        oldKat: k,
                                        newKat: k,
                                      );
                                    }
                                  }
                                  if (_selectedMandor == m) {
                                    _selectedMandor = baru;
                                  }
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  color: Colors.red, size: 20),
                              onPressed: _mandorList.length <= 1
                                  ? null
                                  : () => hapusItemMaster(
                                        label: m,
                                        onDelete: () async {
                                          _mandorList.removeAt(i);
                                          _kategoriPerMandor.remove(m);
                                          if (_selectedMandor == m) {
                                            _selectedMandor = _mandorList.first;
                                            _selectedKategori =
                                                _currentKategoriList().first;
                                          }
                                        },
                                      ),
                            ),
                          ],
                        ),
                      );
                    }),
                    const Divider(),
                    Text('3. Kategori ($_selectedMandor)',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    ...List.generate(currentKats.length, (i) {
                      final k = currentKats[i];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(k),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit,
                                  color: Color(0xFF1D4ED8), size: 20),
                              onPressed: () => editStringItem(
                                title: 'Edit Kategori Kerja',
                                initialValue: k,
                                onSaved: (baru) async {
                                  _migrasikanKeyMasterDanAbsensi(
                                      oldKat: k, newKat: baru);
                                  final list =
                                      List<String>.from(_currentKategoriList());
                                  if (i < list.length) list[i] = baru;
                                  _kategoriPerMandor[_selectedMandor] = list;
                                  if (_selectedKategori == k) {
                                    _selectedKategori = baru;
                                  }
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  color: Colors.red, size: 20),
                              onPressed: () => hapusItemMaster(
                                label: k,
                                onDelete: () async {
                                  final list =
                                      List<String>.from(_currentKategoriList())
                                        ..remove(k);
                                  if (list.isEmpty) {
                                    list.add('Umum');
                                  }
                                  _kategoriPerMandor[_selectedMandor] = list;
                                  _masterAnggota
                                      .remove('$_koperasi|$_selectedMandor|$k');
                                  if (_selectedKategori == k) {
                                    _selectedKategori = list.first;
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    const Divider(),
                    Text('4. Master Anggota Absensi (${_rosterKey()})',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    ...List.generate(currentRoster.length, (i) {
                      final nama = currentRoster[i];
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${i + 1}. $nama'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit,
                                  color: Color(0xFF1D4ED8), size: 20),
                              onPressed: () => editStringItem(
                                title: 'Edit Nama Karyawan',
                                initialValue: nama,
                                onSaved: (baru) async {
                                  final key = _rosterKey();
                                  final list = List<String>.from(
                                      _currentAnggotaList());
                                  if (i < list.length) list[i] = baru;
                                  _masterAnggota[key] = list;
                                  final oldK = _absenKey(nama);
                                  final newK = _absenKey(baru);
                                  if (_kehadiranHarian.containsKey(oldK)) {
                                    _kehadiranHarian[newK] =
                                        _kehadiranHarian.remove(oldK)!;
                                  }
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  color: Colors.red, size: 20),
                              onPressed: () => hapusItemMaster(
                                label: nama,
                                onDelete: () async {
                                  final key = _rosterKey();
                                  final list = List<String>.from(
                                      _currentAnggotaList())
                                    ..remove(nama);
                                  _masterAnggota[key] = list;
                                  _kehadiranHarian.remove(_absenKey(nama));
                                },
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
// --- AKHIR BAGIAN 4 ---
    Future<void> _dialogTambahKategori() async {
    _kategoriBaruController.clear();
    final hasil = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Tambah Kategori ($_selectedMandor)'),
        content: TextField(
          controller: _kategoriBaruController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Contoh: Panen / Semprot & Manual / Pupuk',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(ctx, _kategoriBaruController.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (hasil != null && hasil.isNotEmpty) {
      final list = List<String>.from(_currentKategoriList());
      if (!list.contains(hasil)) {
        list.add(hasil);
        _kategoriPerMandor[_selectedMandor] = list;
      }
      setState(() {
        _selectedKategori = hasil;
        _catatanController.text = _catatanHarian[_scopeKey()] ?? '';
        _fotoDokumentasiPath = _fotoDokumentasiHarian[_scopeKey()];
      });
      await _persistHubData();
    }
  }

  Map<String, Map<String, int>> _hitungRekapSemuaMandor() {
    final tglPrefix = '${_tglKey(_tanggal)}|$_koperasi|';
    final hasil = <String, Map<String, int>>{};

    for (final mandor in _mandorList) {
      final kats = _kategoriPerMandor[mandor] ?? const ['Umum'];
      final seenNama = <String>{};
      int tersedia = 0;
      int hadir = 0;
      int sakit = 0;
      int mangkir = 0;
      int izin = 0;
      int cuti = 0;
      int training = 0;
      int keluar = 0;
      int masukBaru = 0;

      for (final kat in kats) {
        final roster = _masterAnggota['$_koperasi|$mandor|$kat'] ?? const [];
        for (final nama in roster) {
          if (!seenNama.add(nama)) continue;
          final st = _kehadiranHarian['$tglPrefix$mandor|$kat|$nama'] ?? 'Hadir';
          tersedia++;
          if (st == 'Sakit') {
            sakit++;
          } else if (st == 'Mangkir' || st == 'Alpha') {
            mangkir++;
          } else if (st == 'Izin') {
            izin++;
          } else if (st == 'Cuti') {
            cuti++;
          } else if (st == 'Training' || st == 'Traning') {
            training++;
          } else if (st == 'Keluar') {
            keluar++;
          } else if (st == 'Masuk (Baru)') {
            masukBaru++;
          } else {
            hadir++;
          }
        }
      }

      hasil[mandor] = {
        'tersedia': tersedia,
        'hadir': hadir,
        'sakit': sakit,
        'mangkir': mangkir,
        'izin': izin,
        'cuti': cuti,
        'training': training,
        'keluar': keluar,
        'masukBaru': masukBaru,
      };
    }

    return hasil;
  }

  String _susunLaporanMandorWa() {
    final tglStr = DateFormat('dd-MM-yyyy').format(_tanggal);
    final anggota = _currentAnggotaList();

    final hadirList = <String>[];
    final sakitList = <String>[];
    final mangkirList = <String>[];
    final izinList = <String>[];
    final cutiList = <String>[];

    for (final nama in anggota) {
      final st = _kehadiranHarian[_absenKey(nama)] ?? 'Hadir';
      if (st == 'Sakit') {
        sakitList.add(nama);
      } else if (st == 'Mangkir' || st == 'Alpha') {
        mangkirList.add(nama);
      } else if (st == 'Izin') {
        izinList.add(nama);
      } else if (st == 'Cuti') {
        cutiList.add(nama);
      } else {
        hadirList.add(nama);
      }
    }

    final totalTk = anggota.length;
    final persen =
        totalTk > 0 ? ((hadirList.length / totalTk) * 100) : 0.0;

    void tulisDaftar(StringBuffer b, String judul, List<String> daftar) {
      b.writeln(judul);
      if (daftar.isEmpty) {
        b.writeln('-');
      } else {
        for (int i = 0; i < daftar.length; i++) {
          b.writeln('${i + 1}. ${daftar[i]}');
        }
      }
      b.writeln('Total : ${daftar.length}');
      b.writeln();
    }

    final buf = StringBuffer()
      ..writeln('Tanggal : $tglStr')
      ..writeln('Kop : $_koperasi')
      ..writeln('Kemandoran : $_selectedMandor ($_selectedKategori)')
      ..writeln()
      ..writeln('Total TK : $totalTk')
      ..writeln();

    tulisDaftar(buf, 'Hadir', hadirList);
    tulisDaftar(buf, 'Sakit', sakitList);
    tulisDaftar(buf, 'Mangkir', mangkirList);
    tulisDaftar(buf, 'Izin', izinList);
    tulisDaftar(buf, 'Cuti', cutiList);

    buf.writeln('Persentase kehadiran : ${persen.toStringAsFixed(1)}%');
    final catatan = _catatanController.text.trim();
    if (catatan.isNotEmpty) {
      buf.writeln('Catatan : $catatan');
    }
    return buf.toString().trim();
  }

  String _susunLaporanRekapanAsistenWa() {
    final hariStr = DateFormat('EEEE', 'id_ID').format(_tanggal);
    final tglStr = DateFormat('dd-MM-yyyy').format(_tanggal);
    final rekap = _hitungRekapSemuaMandor();

    final buf = StringBuffer()
      ..writeln('*LAPORAN ABSENSI*')
      ..writeln('Afdeling : $_koperasi')
      ..writeln('Estate : $_estate')
      ..writeln('Hari : $hariStr')
      ..writeln('Tgl : $tglStr')
      ..writeln('____________________________');

    int no = 1;
    rekap.forEach((mandor, d) {
      final tersedia = d['tersedia'] ?? 0;
      final hadir = d['hadir'] ?? 0;
      final mangkir = d['mangkir'] ?? 0;
      final sakit = d['sakit'] ?? 0;
      final izin = d['izin'] ?? 0;
      final cuti = d['cuti'] ?? 0;
      final training = d['training'] ?? 0;
      final keluar = d['keluar'] ?? 0;
      final masukBaru = d['masukBaru'] ?? 0;
      final persen = tersedia > 0 ? ((hadir / tersedia) * 100).round() : 0;

      buf
        ..writeln('${no++}. $mandor')
        ..writeln('Tersedia : $tersedia hk')
        ..writeln('Hadir : $hadir hk')
        ..writeln('% : $persen%')
        ..writeln()
        ..writeln('Cuti : ${cuti > 0 ? '$cuti HK' : 'HK'}')
        ..writeln('Sakit : ${sakit > 0 ? '$sakit HK' : 'HK'}')
        ..writeln('Mangkir : ${mangkir > 0 ? '$mangkir HK' : 'HK'}')
        ..writeln('Izin : ${izin > 0 ? '$izin HK' : 'HK'}')
        ..writeln('Traning : ${training > 0 ? '$training HK' : 'HK'}')
        ..writeln('Keluar : ${keluar > 0 ? '$keluar HK' : 'HK'}')
        ..writeln('Masuk (Baru) : ${masukBaru > 0 ? '$masukBaru HK' : '- HK'}')
        ..writeln('____________________________');
    });

    final catatan = _catatanController.text.trim();
    if (catatan.isNotEmpty) {
      buf.writeln('Catatan : $catatan');
    }
    return buf.toString().trim();
  }

  Future<void> _bagikanLaporanMandorWa() async {
    await _persistHubData();
    await Share.share(_susunLaporanMandorWa());
  }

  Future<void> _bagikanRekapanAsistenWa() async {
    await _persistHubData();
    await Share.share(_susunLaporanRekapanAsistenWa());
  }

  Future<void> _bukaPosterAbsensi() async {
    await _persistHubData();
    if (!mounted) return;
    final tglStr = DateFormat('dd-MM-yyyy').format(_tanggal);
    final rekap = _hitungRekapSemuaMandor();

    int gTotal = 0, gHadir = 0, gSakit = 0, gIzin = 0, gMangkir = 0, gCuti = 0;
    rekap.forEach((_, d) {
      gTotal += d['tersedia'] ?? 0;
      gHadir += d['hadir'] ?? 0;
      gSakit += d['sakit'] ?? 0;
      gIzin += d['izin'] ?? 0;
      gMangkir += d['mangkir'] ?? 0;
      gCuti += d['cuti'] ?? 0;
    });
    final persenHadir = gTotal > 0 ? ((gHadir / gTotal) * 100) : 0.0;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setSheetState) {
          final hasFoto = _fotoDokumentasiPath != null &&
              _fotoDokumentasiPath!.isNotEmpty &&
              File(_fotoDokumentasiPath!).existsSync();

          return Container(
            margin: const EdgeInsets.only(top: 52),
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
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await _pilihFotoDokumentasi(ImageSource.camera);
                            setSheetState(() {});
                          },
                          icon: const Icon(Icons.camera_alt, size: 17),
                          label: const Text('Kamera',
                              style: TextStyle(fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await _pilihFotoDokumentasi(ImageSource.gallery);
                            setSheetState(() {});
                          },
                          icon: const Icon(Icons.photo_library, size: 17),
                          label: const Text('Galeri',
                              style: TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(16)),
                          child: SizedBox(
                            height: 165,
                            width: double.infinity,
                            child: hasFoto
                                ? Image.file(
                                    File(_fotoDokumentasiPath!),
                                    fit: BoxFit.cover,
                                  )
                                : Container(
                                    color: const Color(0xFF064E3B),
                                    alignment: Alignment.center,
                                    child: const Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.add_photo_alternate_outlined,
                                            color: Color(0xFFFACC15), size: 36),
                                        SizedBox(height: 4),
                                        Text(
                                          'DOKUMENTASI LAPANGAN KEMANDORAN',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '$_koperasi • $_estate',
                                    style: const TextStyle(
                                      color: Color(0xFFFACC15),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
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
                              const SizedBox(height: 4),
                              const Text(
                                'POSTER KEHADIRAN KEMANDORAN',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                'TK: $gTotal • Hadir: $gHadir (${persenHadir.toStringAsFixed(1)}%)',
                                style: const TextStyle(
                                  color: Color(0xFFA7F3D0),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _badgePoster('Hadir', gHadir),
                                  _badgePoster('Sakit', gSakit),
                                  _badgePoster('Mangkir', gMangkir),
                                  _badgePoster('Izin', gIzin),
                                  _badgePoster('Cuti', gCuti),
                                ],
                              ),
                              const SizedBox(height: 10),
                              ...rekap.entries.map((entry) {
                                final d = entry.value;
                                final t = d['tersedia'] ?? 0;
                                final h = d['hadir'] ?? 0;
                                final p =
                                    t > 0 ? ((h / t) * 100).round() : 0;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 5),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        entry.key,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      Text(
                                        'TK $t | H $h ($p%)',
                                        style: const TextStyle(
                                          color: Color(0xFFFACC15),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ],
                    ),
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
                            await _bagikanRekapanAsistenWa();
                          },
                          icon: const Icon(Icons.share, size: 17),
                          label: const Text('Share Asisten',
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

  Widget _badgePoster(String label, int nilai) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.25),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFFACC15).withOpacity(0.7)),
      ),
      child: Text(
        '$label: $nilai',
        style: const TextStyle(
          color: Color(0xFFFACC15),
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
// --- AKHIR BAGIAN 5 ---
    @override
  Widget build(BuildContext context) {
    final anggota = _currentAnggotaList();
    final kategoriList = _currentKategoriList();
    final tglLabel = DateFormat('dd-MM-yyyy').format(_tanggal);
    final rekapSemuaMandor = _hitungRekapSemuaMandor();

    final unitDropdownItems = <String>{
      ..._unitMasterList,
      _koperasi,
    }.toList();

    int hadirCount = 0;
    int sakitCount = 0;
    int mangkirCount = 0;
    int izinCount = 0;
    int cutiCount = 0;
    for (final nama in anggota) {
      final st = _kehadiranHarian[_absenKey(nama)] ?? 'Hadir';
      if (st == 'Sakit') {
        sakitCount++;
      } else if (st == 'Mangkir' || st == 'Alpha') {
        mangkirCount++;
      } else if (st == 'Izin') {
        izinCount++;
      } else if (st == 'Cuti') {
        cutiCount++;
      } else {
        hadirCount++;
      }
    }
    final persenAktif =
        anggota.isNotEmpty ? ((hadirCount / anggota.length) * 100) : 0.0;

    int grandTotalTk = 0;
    int grandHadirTk = 0;
    rekapSemuaMandor.forEach((_, d) {
      grandTotalTk += d['tersedia'] ?? 0;
      grandHadirTk += d['hadir'] ?? 0;
    });
    final grandPersen =
        grandTotalTk > 0 ? ((grandHadirTk / grandTotalTk) * 100) : 0.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF042F2E),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ABSENSI KEMANDORAN HUB',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
            Text(
              'Master Karyawan • Laporan Mandor • Rekap Asisten',
              style: TextStyle(fontSize: 10.5, color: Color(0xFFA7F3D0)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Pengaturan & Edit Master Data',
            onPressed: _bukaEditSeluruhMasterDialog,
            icon: const Icon(Icons.edit_note_rounded),
          ),
          IconButton(
            tooltip: 'Simpan & Sync Cloud',
            onPressed:
                _isSaving ? null : () => _sinkronCloud(showSnack: true),
            icon: const Icon(Icons.cloud_sync),
          ),
          IconButton(
            tooltip: 'Poster Dokumentasi & Kehadiran',
            onPressed: _bukaPosterAbsensi,
            icon: const Icon(Icons.image_outlined),
          ),
          IconButton(
            tooltip: 'Bagikan Rekapan Asisten',
            onPressed: _bagikanRekapanAsistenWa,
            icon: const Icon(Icons.share),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF064E3B)),
            )
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pilihTanggal,
                                icon: const Icon(Icons.calendar_today,
                                    size: 16),
                                label: Text('Tgl: $tglLabel'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _koperasi,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Kop / Afdeling',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                items: unitDropdownItems
                                    .map((u) => DropdownMenuItem(
                                          value: u,
                                          child: Text(u,
                                              overflow: TextOverflow.ellipsis),
                                        ))
                                    .toList(),
                                onChanged: (val) async {
                                  if (val == null) return;
                                  await _persistHubData();
                                  setState(() {
                                    _koperasi = val;
                                    _catatanController.text =
                                        _catatanHarian[_scopeKey()] ?? '';
                                    _fotoDokumentasiPath =
                                        _fotoDokumentasiHarian[_scopeKey()];
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _selectedMandor,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Kemandoran',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                items: _mandorList
                                    .map((m) => DropdownMenuItem(
                                          value: m,
                                          child: Text(m,
                                              overflow: TextOverflow.ellipsis),
                                        ))
                                    .toList(),
                                onChanged: (val) async {
                                  if (val == null) return;
                                  await _persistHubData();
                                  final kats =
                                      _kategoriPerMandor[val] ?? ['Umum'];
                                  setState(() {
                                    _selectedMandor = val;
                                    _selectedKategori = kats.first;
                                    _catatanController.text =
                                        _catatanHarian[_scopeKey()] ?? '';
                                    _fotoDokumentasiPath =
                                        _fotoDokumentasiHarian[_scopeKey()];
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: kategoriList.contains(_selectedKategori)
                                    ? _selectedKategori
                                    : kategoriList.first,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Kategori',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                items: kategoriList
                                    .map((k) => DropdownMenuItem(
                                          value: k,
                                          child: Text(k,
                                              overflow: TextOverflow.ellipsis),
                                        ))
                                    .toList(),
                                onChanged: (val) async {
                                  if (val == null) return;
                                  await _persistHubData();
                                  setState(() {
                                    _selectedKategori = val;
                                    _catatanController.text =
                                        _catatanHarian[_scopeKey()] ?? '';
                                    _fotoDokumentasiPath =
                                        _fotoDokumentasiHarian[_scopeKey()];
                                  });
                                },
                              ),
                            ),
                            IconButton(
                              tooltip: 'Tambah Kategori',
                              onPressed: _dialogTambahKategori,
                              icon: const Icon(Icons.add_circle,
                                  color: Color(0xFF064E3B)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF064E3B),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total TK: ${anggota.length} • Hadir: ${persenAktif.toStringAsFixed(1)}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFFACC15),
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            onPressed: _setSemuaHadir,
                            icon: const Icon(Icons.done_all, size: 16),
                            label: const Text('Semua Hadir',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Hadir: $hadirCount | Sakit: $sakitCount | Mangkir: $mangkirCount | Izin: $izinCount | Cuti: $cutiCount',
                        style: const TextStyle(
                          color: Color(0xFFA7F3D0),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _namaController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          hintText: 'Tambah nama ke master absensi...',
                          filled: true,
                          fillColor: Colors.white,
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _tambahAnggota(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF064E3B),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                      ),
                      onPressed: _tambahAnggota,
                      child: const Text('Tambah'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (anggota.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Text(
                      'Belum ada anggota di master data untuk kop, kemandoran, dan kategori ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54, fontSize: 12.5),
                    ),
                  )
                else
                  ...List.generate(anggota.length, (index) {
                    final nama = anggota[index];
                    final status = _kehadiranHarian[_absenKey(nama)] ?? 'Hadir';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${index + 1}. $nama',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            DropdownButton<String>(
                              value: _statusOptions.contains(status)
                                  ? status
                                  : 'Hadir',
                              underline: const SizedBox.shrink(),
                              items: _statusOptions
                                  .map((st) => DropdownMenuItem(
                                        value: st,
                                        child: Text(st,
                                            style:
                                                const TextStyle(fontSize: 12)),
                                      ))
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  _setStatusAnggota(nama, val);
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'Edit Nama',
                              icon: const Icon(Icons.edit_outlined,
                                  color: Color(0xFF1D4ED8), size: 20),
                              onPressed: () => _editNamaAnggota(index, nama),
                            ),
                            IconButton(
                              tooltip: 'Hapus Nama',
                              icon: const Icon(Icons.person_remove_outlined,
                                  color: Colors.red, size: 20),
                              onPressed: () => _hapusNamaAnggota(nama),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 10),
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'ABSENSI MANDOR ($_selectedMandor)',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF064E3B),
                              ),
                            ),
                            Text(
                              '${persenAktif.toStringAsFixed(1)}%',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF047857),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Total TK: ${anggota.length} | H:$hadirCount S:$sakitCount M:$mangkirCount I:$izinCount C:$cutiCount',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _bagikanLaporanMandorWa,
                            icon: const Icon(Icons.send, size: 16),
                            label: const Text(
                              'Kirim Laporan Absensi Mandor (WA)',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'REKAPAN ASISTEN (PER KEMANDORAN)',
                              style: TextStyle(
                   fontSize: 11.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF064E3B),
                              ),
                            ),
                            Text(
                              'TK: $grandTotalTk (${grandPersen.toStringAsFixed(1)}%)',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF047857),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        ...rekapSemuaMandor.entries.map((entry) {
                          final d = entry.value;
                          final tersedia = d['tersedia'] ?? 0;
                          final hadir = d['hadir'] ?? 0;
                          final persen = tersedia > 0
                              ? ((hadir / tersedia) * 100).round()
                              : 0;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    entry.key,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Text(
                                  'Tersedia: $tersedia hk | Hadir: $hadir hk ($persen%)',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF064E3B),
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
                    labelText: 'Catatan Lapangan / Keterangan Absensi',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (val) {
                    _catatanHarian[_scopeKey()] = val;
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF064E3B),
                          side: const BorderSide(color: Color(0xFF064E3B)),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _bukaPosterAbsensi,
                        icon: const Icon(Icons.image_outlined),
                        label: const Text(
                          'Poster',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _bagikanRekapanAsistenWa,
                        icon: const Icon(Icons.share),
                        label: const Text(
                          'Share Rekapan Asisten',
                          style: TextStyle(fontWeight: FontWeight.bold),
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
// --- AKHIR BAGIAN 6 ---
