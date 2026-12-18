import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../models/ops_models.dart';
import '../services/afdeling_registry_service.dart';
import '../services/cloud_sync_service.dart';
import '../services/excel_rapor_service.dart';
import '../services/excel_service.dart';
import '../services/storage_service.dart';
import '../services/wa_formatter_service.dart';
import '../widgets/poster_generator_sheet.dart';
import '../widgets/sync_laporan_dialog.dart';
import 'absensi_kemandoran_hub_screen.dart';
import 'afdeling_hub_screen.dart';
import 'crash_program_menu_button.dart';
import 'input_realisasi_screen.dart';
import 'material_work_home_screen.dart';
import 'rapor_panen_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  final String? afdelingId;
  final String? afdelingNama;

  const HomeScreen({
    super.key,
    this.afdelingId,
    this.afdelingNama,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<RealisasiLaporan> _laporanList = [];
  List<KategoriPekerjaanConfig> _kategoriList = [];
  List<BlokMasterConfig> _blokMasterList = [];
  List<String> _unitList = ['SEMUA'];

  String _filterKategori = 'SEMUA';
  String _filterUnit = 'SEMUA';
  bool _isHost = false;
  bool _isSyncing = false;
  bool _isQuickExcel = false;
  String _userName = 'Tim Lapangan';
  String _activeAfdelingId = 'msm';
  String _activeAfdelingNama = 'Plasma MSM';

  String _fmtInt(num v) => NumberFormat('#,##0', 'id_ID').format(v.round());
  String _fmtDec(num v) => NumberFormat('#,##0.##', 'id_ID').format(v);

  @override
  void initState() {
    super.initState();
    _initAll();
  }

  Future<void> _syncActiveAfdeling() async {
    if (widget.afdelingId != null && widget.afdelingId!.trim().isNotEmpty) {
      await AfdelingRegistryService.setActiveAfdelingId(widget.afdelingId!);
    }
    final active = await AfdelingRegistryService.getActiveAfdeling();
    _activeAfdelingId = active.id;
    _activeAfdelingNama =
        (widget.afdelingNama != null && widget.afdelingNama!.trim().isNotEmpty)
            ? widget.afdelingNama!.trim()
            : active.nama;
  }

  Future<void> _initAll() async {
    await _syncActiveAfdeling();
    await _loadData();
    await _syncCloud(silent: true);
  }

  Future<void> _loadData() async {
    await _syncActiveAfdeling();
    final afdId = _activeAfdelingId;
    final laps = await StorageService.getLaporanList(afdelingId: afdId);
    final kats = await StorageService.getKategoriList(afdelingId: afdId);
    final bloks = await StorageService.getBlokMasterList(afdelingId: afdId);
    final kops = await StorageService.getKoperasiList(afdelingId: afdId);
    final host = await CloudSyncService.isHostMode();
    final uName = await CloudSyncService.getDeviceUserName();

    final units = <String>{'SEMUA', ...kops};
    for (final l in laps) {
      if (l.koperasi.trim().isNotEmpty) {
        units.add(l.koperasi.trim());
      }
    }

    if (!mounted) return;
    setState(() {
      _laporanList = laps;
      _kategoriList = kats;
      _blokMasterList = bloks;
      _unitList = units.toList();
      if (!_unitList.contains(_filterUnit)) {
        _filterUnit = 'SEMUA';
      }
      _isHost = host;
      _userName = uName;
    });
  }

  Future<void> _bukaModulAbsensi() async {
    final unitAktif =
        _filterUnit.trim().isEmpty || _filterUnit.toUpperCase() == 'SEMUA'
            ? _activeAfdelingNama
            : _filterUnit.trim();

    String koperasi = unitAktif;
    String estate = 'PT.STN';

    final upper = unitAktif.toUpperCase();
    if (upper.contains('MSM')) {
      koperasi = upper.contains('KOP') ? 'KOP. MSM' : 'Plasma MSM';
      estate = 'KOP. MSM';
    } else if (upper.contains('STN')) {
      koperasi = 'PT. STN';
      estate = 'PT.STN';
    } else if (upper.contains('BSP')) {
      koperasi = upper.contains('KOP') ? 'KOP. BSP' : 'Plasma BSP';
      estate = 'PT.STN';
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AbsensiKemandoranHubScreen(
          initialTanggal: DateTime.now(),
          initialKoperasi: koperasi,
          initialEstate: estate,
        ),
      ),
    );
    if (mounted) {
      await _loadData();
    }
  }

  Future<void> _bukaModulMaterial() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MaterialWorkHomeScreen(
          initialUnit: _filterUnit == 'SEMUA' ? null : _filterUnit,
        ),
      ),
    );
    if (mounted) {
      await _loadData();
    }
  }

  Future<void> _syncCloud({bool silent = false}) async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    final count = await CloudSyncService.pullAndMergeFromCloud(
      afdelingId: _activeAfdelingId,
    );
    await _loadData();
    if (!mounted) return;
    setState(() => _isSyncing = false);

    if (!silent) {
      final errDetail = CloudSyncService.lastSyncError.isNotEmpty
          ? '\nDetail: ${CloudSyncService.lastSyncError}'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 5),
          backgroundColor:
              count >= 0 ? const Color(0xFF065F46) : Colors.orange.shade800,
          content: Text(
            count >= 0
                ? 'Sinkronisasi $_activeAfdelingNama Berhasil ($count data diperbarui)'
                : 'Gagal terhubung ke server.$errDetail',
          ),
        ),
      );
    }
  }

  Future<void> _toggleHostModeDialog() async {
    if (_isHost) {
      final action = await showDialog<String>(
        context: context,
        builder: (ctx) {
          final pinCtrl = TextEditingController();
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text('Mode HOST Aktif (Bro Sukri)'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                    'Anda masuk sebagai HOST. Anda dapat mengunci atau membuka kunci seluruh laporan lapangan.'),
                const SizedBox(height: 12),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Ubah PIN Host Baru (Opsional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  if (pinCtrl.text.trim().length >= 4) {
                    await CloudSyncService.setHostPin(pinCtrl.text.trim());
                    if (ctx.mounted) Navigator.pop(ctx, 'pin_changed');
                  }
                },
                child: const Text('Simpan PIN'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'logout'),
                child: const Text('Keluar Host',
                    style: TextStyle(color: Colors.red)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF064E3B),
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tutup'),
              ),
            ],
          );
        },
      );
      if (action == 'logout') {
        await CloudSyncService.disableHostMode();
        await _loadData();
      } else if (action == 'pin_changed' && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PIN Host berhasil diperbarui!')),
        );
      }
      return;
    }

    final pinCtrl = TextEditingController();
    final nameCtrl = TextEditingController(text: _userName);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Identitas & Kunci Host'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('1. Nama Perangkat / Mandor / Kerani:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 6),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                hintText: 'Misal: Ebhy / Mas Budi / Meti',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const Divider(height: 24),
            const Text('2. Masuk Mode HOST (Khusus Asisten):',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 6),
            TextField(
              controller: pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Masukkan PIN Host (Default: 9901)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isNotEmpty) {
                await CloudSyncService.saveDeviceUserName(nameCtrl.text.trim());
              }
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadData();
            },
            child: const Text('Simpan Nama'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF064E3B),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final ok =
                  await CloudSyncService.verifyAndEnableHost(pinCtrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadData();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: ok ? Colors.green : Colors.red,
                    content: Text(ok
                        ? 'Mode HOST Aktif! Anda dapat mengunci/membuka data.'
                        : 'PIN Host salah!'),
                  ),
                );
              }
            },
            icon: const Icon(Icons.admin_panel_settings, size: 18),
            label: const Text('Aktifkan Host'),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleLockLaporan(RealisasiLaporan lap) async {
    if (!_isHost) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('Hanya HOST yang bisa mengunci atau membuka kunci data!'),
        ),
      );
      return;
    }
    lap.isLockedByHost = !lap.isLockedByHost;
    lap.updatedAtIso = DateTime.now().toIso8601String();
    await StorageService.saveLaporan(lap, afdelingId: _activeAfdelingId);
    await CloudSyncService.pushLaporanToCloud(lap, afdelingId: _activeAfdelingId);
    await _loadData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor:
              lap.isLockedByHost ? Colors.amber.shade800 : Colors.green,
          content: Text(lap.isLockedByHost
              ? 'Data DIKUNCI oleh Host (User lain tidak bisa edit)'
              : 'Kunci data DIBUKA oleh Host'),
        ),
      );
    }
  }

  Future<void> _hapusLaporan(RealisasiLaporan lap) async {
    if (lap.isLockedByHost && !_isHost) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('Data sudah dikunci HOST, tidak dapat dihapus!'),
        ),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Laporan?'),
        content: Text(
            'Hapus laporan ${lap.namaAktivitas} tanggal ${DateFormat('dd/MM/yyyy').format(lap.tanggal)}?'),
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
    if (ok == true) {
      await StorageService.deleteLaporan(lap.id, afdelingId: _activeAfdelingId);
      await CloudSyncService.deleteLaporanFromCloud(
        lap.id,
        afdelingId: _activeAfdelingId,
      );
      await _loadData();
    }
  }

  void _kirimTeksWA(RealisasiLaporan lap) {
    final text = WaFormatterService.generateWhatsAppText(lap);
    Share.share(text);
  }

  void _bukaPosterAI(RealisasiLaporan lap) {
    final teksAktivitas = lap.namaAktivitas.toLowerCase();
    if (teksAktivitas.contains('absen') ||
        teksAktivitas.contains('kemandoran')) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AbsensiKemandoranHubScreen(
            initialTanggal: lap.tanggal,
            initialKoperasi: lap.koperasi.trim().isNotEmpty
                ? lap.koperasi.trim()
                : _activeAfdelingNama,
            initialEstate: 'PT.STN',
          ),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PosterGeneratorSheet(laporan: lap),
    );
  }

  Future<void> _bukaRaporPanen() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RaporPanenScreen()),
    );
    _loadData();
  }

  Future<void> _quickExportRaporBulanIni() async {
    if (_isQuickExcel) return;
    final now = DateTime.now();
    final lhpBulanIni = _laporanList.where((l) {
      if (l.jenisTemplate != JenisTemplate.lhpPanen) return false;
      if (_filterUnit != 'SEMUA' && l.koperasi != _filterUnit) return false;
      return l.tanggal.year == now.year && l.tanggal.month == now.month;
    }).toList();

    if (lhpBulanIni.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Belum ada data LHP Panen ($_filterUnit) di bulan ini.')),
      );
      return;
    }

    setState(() => _isQuickExcel = true);
    try {
      final agg = ExcelRaporService.aggregateLhp(
        laporanList: lhpBulanIni,
        blokMasterList: _blokMasterList,
      );
      final periodeStr = DateFormat('MMMM yyyy', 'id_ID').format(now);
      final file = await ExcelRaporService.generateExcelFile(
        agg: agg,
        periodeLabel: periodeStr,
        unitLabel: _filterUnit,
      );
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Rapor Produktivitas Pemanen & Blok ($_filterUnit - $periodeStr)',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: Colors.red, content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isQuickExcel = false);
    }
  }

  void _tampilkanOpsiLaporan(RealisasiLaporan lap) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final tglStr = DateFormat('dd MMM yyyy', 'id_ID').format(lap.tanggal);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  lap.namaAktivitas.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF064E3B),
                  ),
                ),
                Text(
                  '$tglStr  •  ${lap.koperasi}  •  Mandor: ${lap.mandor}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const Divider(height: 22),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDBEAFE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.visibility_rounded,
                        color: Color(0xFF1D4ED8)),
                  ),
                  title: const Text('Lihat Detail Laporan',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text(
                      'Tampilan baca-saja untuk cek rincian data tanpa mengubah',
                      style: TextStyle(fontSize: 11.5)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _bukaLihatDetailDialog(lap);
                  },
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.edit_document,
                        color: Color(0xFF047857)),
                  ),
                  title: const Text('Edit Laporan Ini (Tanggal Sama)',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text(
                      'Ubah/tambah data & simpan menimpa di baris yang sama',
                      style: TextStyle(fontSize: 11.5)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _editLaporanSama(lap);
                  },
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.fast_forward_rounded,
                        color: Color(0xFFB45309)),
                  ),
                  title: const Text('Lanjut ke Tanggal Berikutnya',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text(
                      'Bawa saldo/struktur pekerjaan ini ke laporan hari baru',
                      style: TextStyle(fontSize: 11.5)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _lanjutTanggalBerikutnya(lap);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _bukaLihatDetailDialog(RealisasiLaporan lap) {
    final teksRincian = WaFormatterService.generateWhatsAppText(lap);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.assignment_turned_in_rounded,
                color: Color(0xFF064E3B)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Detail ${lap.namaAktivitas}',
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Container(
            width: double.maxFinite,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: SelectableText(
              teksRincian,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                height: 1.4,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF064E3B),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _editLaporanSama(lap);
            },
            icon: const Icon(Icons.edit, size: 16),
            label: const Text('Edit Data'),
          ),
        ],
      ),
    );
  }

  Future<void> _editLaporanSama(RealisasiLaporan lap) async {
    if (lap.isLockedByHost && !_isHost) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('Data dikunci HOST. Hubungi Asisten untuk membuka kunci.'),
        ),
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => InputRealisasiScreen(existing: lap),
      ),
    );
    _loadData();
  }

  Future<void> _lanjutTanggalBerikutnya(RealisasiLaporan lap) async {
    if (lap.isLockedByHost && !_isHost) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('Data dikunci HOST. Hubungi Asisten untuk membuka kunci.'),
        ),
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => InputRealisasiScreen(continueFrom: lap),
      ),
    );
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final unitFiltered = _filterUnit == 'SEMUA'
        ? _laporanList
        : _laporanList.where((e) => e.koperasi == _filterUnit).toList();

    final filtered = _filterKategori == 'SEMUA'
        ? unitFiltered
        : unitFiltered
            .where((e) => e.namaAktivitas == _filterKategori)
            .toList();

    final now = DateTime.now();
    final todayStr = DateFormat('EEEE, dd MMM yyyy', 'id_ID').format(now);

    int panenHiJjg = 0;
    double panenHiKg = 0;
    int kirimHiJjg = 0;
    double kirimHiKg = 0;
    int restanHiJjg = 0;
    double restanHiKg = 0;

    final List<RealisasiLaporan> todayLhpList = [];

    final Map<String, RealisasiLaporan> uniqueTodayById = {};
    for (final lap in unitFiltered) {
      final isToday = lap.tanggal.year == now.year &&
          lap.tanggal.month == now.month &&
          lap.tanggal.day == now.day;
      if (!isToday) continue;
      final key = lap.id.trim().isNotEmpty
          ? lap.id.trim()
          : '${lap.jenisTemplate.name}_${lap.koperasi.trim()}_${lap.mandor.trim()}_${lap.namaAktivitas.trim()}';
      uniqueTodayById[key] = lap;
    }

    int panenLhpJjg = 0;
    double panenLhpKg = 0;
    int panenRestanFallbackJjg = 0;
    double panenRestanFallbackKg = 0;

    for (final lap in uniqueTodayById.values) {
      if (lap.jenisTemplate == JenisTemplate.lhpPanen) {
        todayLhpList.add(lap);
        for (final b in lap.blokLhpList) {
          final bjr = StorageService.getBjrForBlok(_blokMasterList, b.kodeBlok);
          panenLhpJjg += b.totalJjg;
          panenLhpKg += b.totalJjg * bjr;
        }
      } else if (lap.jenisTemplate == JenisTemplate.restanPanen ||
          lap.jenisTemplate == JenisTemplate.lhpRestanGabungan) {
        final r = lap.restanData;
        if (r != null) {
          kirimHiJjg += r.totalKirimJjg;
          kirimHiKg += r.totalKirimKg;
          restanHiJjg += r.restanHiJjg;
          restanHiKg += r.restanHiKg;
          panenRestanFallbackJjg += r.panenHiJjg;
          panenRestanFallbackKg += r.panenHiKg;
        }
      }
    }

    if (panenLhpJjg > 0 || todayLhpList.isNotEmpty) {
      panenHiJjg = panenLhpJjg;
      panenHiKg = panenLhpKg;
    } else {
      panenHiJjg = panenRestanFallbackJjg;
      panenHiKg = panenRestanFallbackKg;
    }

    final int totalStokSiapAngkut = kirimHiJjg + restanHiJjg;
    final double persenEvakuasi = totalStokSiapAngkut > 0
        ? (kirimHiJjg / totalStokSiapAngkut).clamp(0.0, 1.0)
        : (panenHiJjg > 0 ? 0.0 : 1.0);

    final todayAgg = ExcelRaporService.aggregateLhp(
      laporanList: todayLhpList,
      blokMasterList: _blokMasterList,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF042F2E),
        foregroundColor: Colors.white,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(11),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Image.asset(
                'assets/logo_kencana.png',
                width: 28,
                height: 28,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _activeAfdelingNama.toUpperCase(),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14.5,
                      letterSpacing: 0.6,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: _isHost
                              ? const Color(0xFFFACC15)
                              : const Color(0xFF34D399),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          _isHost
                              ? 'HOST • ${_activeAfdelingId.toUpperCase()}'
                              : '$_userName • ${_activeAfdelingId.toUpperCase()}',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: _isHost
                                ? const Color(0xFFFACC15)
                                : const Color(0xFFA7F3D0),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Ganti Afdeling',
            icon: const Icon(Icons.swap_horiz_rounded, size: 22),
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const AfdelingHubScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Mode Host / Kunci Keamanan',
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                _isHost ? Icons.verified_user : Icons.lock_person_outlined,
                size: 19,
                color: _isHost ? const Color(0xFFFACC15) : Colors.white,
              ),
            ),
            onPressed: _toggleHostModeDialog,
          ),
          PopupMenuButton<String>(
            tooltip: 'Menu Lainnya',
            onSelected: (val) async {
              if (val == 'ganti_afdeling') {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const AfdelingHubScreen()),
                );
              } else if (val == 'rapor_panen') {
                await _bukaRaporPanen();
              } else if (val == 'excel') {
                if (_laporanList.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Belum ada data untuk di-export')),
                  );
                  return;
                }
                ExcelService.exportToExcel(_laporanList);
              } else if (val == 'import_json') {
                SyncLaporanDialog.showImportDialog(
                  context,
                  onImported: _loadData,
                );
              } else if (val == 'share_all') {
                SyncLaporanDialog.showShareOptions(
                  context,
                  targetList: _laporanList,
                  title: 'Share Semua Data Realisasi ($_activeAfdelingNama)',
                );
              } else if (val == 'settings') {
                if (!_isHost) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: Colors.orange,
                      content: Text(
                          'Aktifkan Mode HOST dulu untuk mengubah Master Data & BJR'),
                    ),
                  );
                  return;
                }
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
                _loadData();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'ganti_afdeling',
                child: Row(
                  children: [
                    Icon(Icons.swap_horiz_rounded,
                        color: Color(0xFF064E3B), size: 20),
                    SizedBox(width: 8),
                    Text('Ganti Afdeling'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'rapor_panen',
                child: Row(
                  children: [
                    Icon(Icons.emoji_events_rounded,
                        color: Color(0xFFB45309), size: 20),
                    SizedBox(width: 8),
                    Text('Rapor Pemanen & Excel'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings, color: Color(0xFF064E3B), size: 20),
                    SizedBox(width: 8),
                    Text('Master Data & BJR (Host)'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'excel',
                child: Row(
                  children: [
                    Icon(Icons.table_view_rounded,
                        color: Color(0xFF064E3B), size: 20),
                    SizedBox(width: 8),
                    Text('Export Rekap Semua'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'import_json',
                child: Row(
                  children: [
                    Icon(Icons.download_for_offline_rounded,
                        color: Color(0xFF064E3B), size: 20),
                    SizedBox(width: 8),
                    Text('Import Backup JSON'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'share_all',
                child: Row(
                  children: [
                    Icon(Icons.send_to_mobile,
                        color: Color(0xFF064E3B), size: 20),
                    SizedBox(width: 8),
                    Text('Share Backup JSON'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        color: const Color(0xFF064E3B),
        onRefresh: () => _syncCloud(silent: false),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF042F2E),
                      Color(0xFF064E3B),
                      Color(0xFF065F46),
                    ],
                  ),
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(28),
                    bottomRight: Radius.circular(28),
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _unitList.map((u) {
                          final active = _filterUnit == u;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: GestureDetector(
                              onTap: () => setState(() => _filterUnit = u),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 11, vertical: 5),
                                decoration: BoxDecoration(
                                  color: active
                                      ? const Color(0xFFFACC15)
                                      : Colors.white.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: active
                                        ? const Color(0xFFFACC15)
                                        : Colors.white.withOpacity(0.2),
                                  ),
                                ),
                                child: Text(
                                  u,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: active
                                        ? const Color(0xFF042F2E)
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.09),
                        borderRadius: BorderRadius.circular(18),
                        border:
                            Border.all(color: Colors.white.withOpacity(0.18)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.calendar_month_rounded,
                                      size: 14, color: Color(0xFFA7F3D0)),
                                  const SizedBox(width: 5),
                                  Text(
                                    todayStr,
                                    style: const TextStyle(
                                      color: Color(0xFFECFDF5),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 3),
                                decoration: BoxDecoration(
                                  color: restanHiJjg > 0
                                      ? const Color(0xFFFEF3C7)
                                      : const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  restanHiJjg > 0
                                      ? 'RESTAN: ${_fmtInt(restanHiJjg)} JJG'
                                      : 'EVAKUASI BERSIH',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                    color: restanHiJjg > 0
                                        ? const Color(0xFFB45309)
                                        : const Color(0xFF15803D),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _heroKpiItem(
                                  'PANEN HI',
                                  '${_fmtInt(panenHiJjg)} Jjg',
                                  '${_fmtDec(panenHiKg)} kg',
                                  const Color(0xFFFACC15),
                                ),
                              ),
                              Container(
                                  width: 1,
                                  height: 38,
                                  color: Colors.white.withOpacity(0.18)),
                              Expanded(
                                child: _heroKpiItem(
                                  'KIRIM PKS',
                                  '${_fmtInt(kirimHiJjg)} Jjg',
                                  '${_fmtDec(kirimHiKg)} kg',
                                  Colors.white,
                                ),
                              ),
                              Container(
                                  width: 1,
                                  height: 38,
                                  color: Colors.white.withOpacity(0.18)),
                              Expanded(
                                child: _heroKpiItem(
                                  'SISA RESTAN',
                                  '${_fmtInt(restanHiJjg)} Jjg',
                                  '${_fmtDec(restanHiKg)} kg',
                                  restanHiJjg > 0
                                      ? const Color(0xFFFDE047)
                                      : const Color(0xFF6EE7B7),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Rasio Evakuasi ke PKS',
                                    style: TextStyle(
                                        fontSize: 10,
                                        color: Color(0xFFA7F3D0),
                                        fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    '${(persenEvakuasi * 100).round()}% Terangkut',
                                    style: const TextStyle(
                                        fontSize: 10.5,
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: persenEvakuasi,
                                  minHeight: 6,
                                  backgroundColor:
                                      Colors.white.withOpacity(0.15),
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                          Color(0xFFFACC15)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _quickActionTile(
                            icon: Icons.add_circle_rounded,
                            label: 'Input Baru',
                            iconBg: const Color(0xFFFACC15),
                            iconColor: const Color(0xFF042F2E),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const InputRealisasiScreen()),
                              );
                              _loadData();
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _quickActionTile(
                            icon: Icons.fact_check_rounded,
                            label: 'Absensi',
                            iconBg: const Color(0xFFFEF08A),
                            iconColor: const Color(0xFF042F2E),
                            onTap: _bukaModulAbsensi,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _quickActionTile(
                            icon: Icons.emoji_events_rounded,
                            label: 'Rapor & Rank',
                            iconBg: const Color(0xFFFEF3C7),
                            iconColor: const Color(0xFFB45309),
                            onTap: _bukaRaporPanen,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _quickActionTile(
                            icon: _isQuickExcel
                                ? Icons.hourglass_top_rounded
                                : Icons.table_view_rounded,
                            label:
                                _isQuickExcel ? 'Proses...' : 'Excel Rapor',
                            iconBg: const Color(0xFFDCFCE7),
                            iconColor: const Color(0xFF15803D),
                            onTap: _quickExportRaporBulanIni,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _quickActionTile(
                            icon: _isSyncing
                                ? Icons.hourglass_top_rounded
                                : Icons.cloud_sync_rounded,
                            label: _isSyncing ? 'Sync...' : 'Sync Cloud',
                            iconBg: const Color(0xFFDBEAFE),
                            iconColor: const Color(0xFF1D4ED8),
                            onTap: () => _syncCloud(silent: false),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: CrashProgramMenuButton(
                  unit: _filterUnit == 'SEMUA' ? null : _filterUnit,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFF064E3B),
                      child: Icon(Icons.inventory_2_rounded,
                          color: Color(0xFFFACC15)),
                    ),
                    title: const Text(
                      'Pekerjaan Material & Perawatan',
                      style:
                          TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
                    ),
                    subtitle: const Text(
                      'Chemis Gawangan, Chemis CPT, Pemupukan & Oles Anak Kayu',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _bukaModulMaterial,
                  ),
                ),
              ),
            ),
            if (todayAgg.pemanenRanking.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: InkWell(
                    onTap: _bukaRaporPanen,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.workspace_premium_rounded,
                                      color: Color(0xFFD97706), size: 18),
                                  SizedBox(width: 6),
                                  Text(
                                    'TOP PERFORMER PANEN HARI INI',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF92400E),
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                'Lihat Semua ›',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF047857),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: List.generate(
                                todayAgg.pemanenRanking.length > 3
                                    ? 3
                                    : todayAgg.pemanenRanking.length,
                                (i) {
                                  final p = todayAgg.pemanenRanking[i];
                                  final medal = i == 0
                                      ? '🥇'
                                      : i == 1
                                          ? '🥈'
                                          : '🥉';
                                  return Container(
                                    margin: const EdgeInsets.only(right: 8),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: i == 0
                                          ? const Color(0xFFFEF3C7)
                                          : const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: i == 0
                                            ? const Color(0xFFF59E0B)
                                            : const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Text(medal,
                                            style:
                                                const TextStyle(fontSize: 15)),
                                        const SizedBox(width: 6),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              p.nama,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                            Text(
                                              '${_fmtInt(p.totalJjg)} Jjg (${_fmtDec(p.totalKg)} kg)',
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF047857),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'RIWAYAT LAPORAN OPERASIONAL',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF334155),
                            letterSpacing: 0.4,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${filtered.length} Laporan',
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF047857)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _chipFilter('SEMUA'),
                          ..._kategoriList.map((k) => _chipFilter(k.nama)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (filtered.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.cloud_done_outlined,
                        size: 56, color: Colors.grey.shade400),
                    const SizedBox(height: 10),
                    const Text('Belum ada laporan pada filter ini',
                        style: TextStyle(
                            color: Colors.black54,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    const Text(
                        'Tarik layar ke bawah untuk sinkronisasi real-time',
                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 92),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => _buildLaporanCard(filtered[i]),
                    childCount: filtered.length,
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        elevation: 4,
        backgroundColor: const Color(0xFF064E3B),
        foregroundColor: Colors.white,
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const InputRealisasiScreen()),
          );
          _loadData();
        },
        icon: const Icon(Icons.add_circle_outline),
        label: const Text('Input Realisasi',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _heroKpiItem(
      String title, String primaryVal, String subVal, Color accent) {
    return Column(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFFA7F3D0),
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          primaryVal,
          style: TextStyle(
            color: accent,
            fontSize: 13.5,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          subVal,
          style: TextStyle(
            color: Colors.white.withOpacity(0.88),
            fontSize: 10.5,
          ),
        ),
      ],
    );
  }

  Widget _quickActionTile({
    required IconData icon,
    required String label,
    required Color iconBg,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconBg,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipFilter(String label) {
    final active = _filterKategori == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        onSelected: (_) => setState(() => _filterKategori = label),
        selectedColor: const Color(0xFF064E3B),
        backgroundColor: Colors.white,
        side: BorderSide(
          color: active ? const Color(0xFF064E3B) : const Color(0xFFCBD5E1),
        ),
        labelStyle: TextStyle(
          color: active ? Colors.white : const Color(0xFF334155),
          fontWeight: FontWeight.bold,
          fontSize: 11.5,
        ),
      ),
    );
  }

  Widget _buildLaporanCard(RealisasiLaporan lap) {
    final tglStr = DateFormat('dd MMM yyyy', 'id_ID').format(lap.tanggal);

    Color accentColor = const Color(0xFF047857);
    Color badgeBg = const Color(0xFFECFDF5);
    if (lap.jenisTemplate == JenisTemplate.restanPanen ||
        lap.jenisTemplate == JenisTemplate.lhpRestanGabungan) {
      accentColor = const Color(0xFFB45309);
      badgeBg = const Color(0xFFFEF3C7);
    } else if (lap.jenisTemplate != JenisTemplate.lhpPanen) {
      accentColor = const Color(0xFF1D4ED8);
      badgeBg = const Color(0xFFDBEAFE);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: lap.isLockedByHost
              ? Colors.amber.shade600
              : const Color(0xFFE2E8F0),
          width: lap.isLockedByHost ? 1.6 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _tampilkanOpsiLaporan(lap),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 5, color: accentColor),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: badgeBg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    lap.namaAktivitas.toUpperCase(),
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 11.5,
                                      color: accentColor,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (lap.isLockedByHost)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.lock,
                                          size: 11, color: Color(0xFFB45309)),
                                      SizedBox(width: 3),
                                      Text('TERKUNCI',
                                          style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFFB45309))),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.calendar_today_rounded,
                                  size: 12.5, color: Color(0xFF64748B)),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  '$tglStr  •  ${lap.koperasi}  •  Mandor: ${lap.mandor}',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF475569)),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                          _buildCardRingkasan(lap),
                          const Divider(height: 18),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF064E3B),
                                  side: const BorderSide(
                                      color: Color(0xFF064E3B)),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _tampilkanOpsiLaporan(lap),
                                icon: const Icon(Icons.tune_rounded, size: 16),
                                label: const Text('Lihat / Edit / Lanjut',
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold)),
                              ),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  elevation: 0,
                                  backgroundColor: const Color(0xFF059669),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _kirimTeksWA(lap),
                                icon: const Icon(Icons.share, size: 16),
                                label: const Text('Kirim WA',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold)),
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _bukaPosterAI(lap),
                                icon:
                                    const Icon(Icons.image_outlined, size: 16),
                                label: const Text('Poster',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              IconButton(
                                tooltip: lap.isLockedByHost
                                    ? 'Buka Kunci'
                                    : 'Kunci Laporan',
                                icon: Icon(
                                  lap.isLockedByHost
                                      ? Icons.lock
                                      : Icons.lock_open,
                                  size: 20,
                                  color: lap.isLockedByHost
                                      ? Colors.amber.shade800
                                      : Colors.grey,
                                ),
                                onPressed: () => _toggleLockLaporan(lap),
                              ),
                              IconButton(
                                tooltip: 'Hapus Laporan',
                                icon: const Icon(Icons.delete_outline,
                                    size: 20, color: Colors.red),
                                onPressed: () => _hapusLaporan(lap),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardRingkasan(RealisasiLaporan lap) {
    if (lap.jenisTemplate == JenisTemplate.lhpPanen) {
      final totalJjg =
          lap.blokLhpList.fold<int>(0, (s, b) => s + b.totalJjg);
      final totalBrndl =
          lap.blokLhpList.fold<double>(0, (s, b) => s + b.totalBrndl);
      final totalHk =
          lap.blokLhpList.fold<int>(0, (s, b) => s + b.totalHk);
      final totalHa =
          lap.blokLhpList.fold<double>(0, (s, b) => s + b.totalHa);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF064E3B),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total: ${_fmtInt(totalJjg)} Jjg  |  ${_fmtDec(totalHa)} Ha',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white),
                ),
                Text(
                  'Brdl: ${_fmtDec(totalBrndl)} kg • $totalHk HK',
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFFACC15)),
                ),
              ],
            ),
          ),
          if (lap.blokLhpList.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...lap.blokLhpList.map((b) {
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Blok ${b.kodeBlok}${b.isScoutHarvesting ? " (Scout)" : ""} • ${_fmtInt(b.totalJjg)} Jjg | ${_fmtDec(b.totalHa)} Ha | Brdl ${_fmtDec(b.totalBrndl)} kg',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF064E3B)),
                    ),
                    const SizedBox(height: 3),
                    ...b.pemanenList.map((p) => Padding(
                          padding: const EdgeInsets.only(left: 6, top: 2),
                          child: Text(
                            '- ${p.nama}: ${_fmtInt(p.jjg)} Jjg | ${_fmtDec(p.ha)} Ha | Brdl ${_fmtDec(p.brndl)} kg',
                            style: const TextStyle(
                                fontSize: 11.5, color: Color(0xFF334155)),
                          ),
                        )),
                  ],
                ),
              );
            }),
          ],
        ],
      );
    }

    if (lap.jenisTemplate == JenisTemplate.restanPanen ||
        lap.jenisTemplate == JenisTemplate.lhpRestanGabungan) {
      final r = lap.restanData ?? RestanData();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '• Panen HI: ${_fmtInt(r.panenHiJjg)} Jjg (${_fmtDec(r.panenHiKg)} kg) | Kirim: ${_fmtInt(r.totalKirimJjg)} Jjg (${_fmtDec(r.totalKirimKg)} kg)',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            '• Restan Blok: ${_fmtInt(r.totalBlokRestanJjg)} Jjg (${_fmtDec(r.totalBlokRestanKg)} kg) | Terminal: ${_fmtInt(r.totalTerminalJjg)} Jjg (${_fmtDec(r.totalTerminalKg)} kg)',
            style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Text(
              'TOTAL RESTAN HI: ${_fmtInt(r.restanHiJjg)} Jjg (${_fmtDec(r.restanHiKg)} kg)',
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF064E3B)),
            ),
          ),
        ],
      );
    }

    return Column(
      children: lap.items
          .map((sub) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '• ${sub.subJudul}: HI ${_fmtDec(sub.actualHi)} | SHI ${_fmtDec(sub.actualShi)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ))
          .toList(),
    );
  }
}
