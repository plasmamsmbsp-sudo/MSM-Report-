import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../models/ops_models.dart';
import '../services/excel_rapor_service.dart';
import '../services/storage_service.dart';
import '../services/wa_formatter_service.dart';

class RaporPanenScreen extends StatefulWidget {
  const RaporPanenScreen({super.key});

  @override
  State<RaporPanenScreen> createState() => _RaporPanenScreenState();
}

class _RaporPanenScreenState extends State<RaporPanenScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<RealisasiLaporan> _allLaporan = [];
  List<BlokMasterConfig> _blokMaster = [];
  List<String> _koperasiList = ['SEMUA'];

  String _selectedUnit = 'SEMUA';
  String _selectedPeriode = 'BULAN_INI'; // HARI_INI, BULAN_INI, SEMUA
  bool _isLoading = true;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final laps = await StorageService.getLaporanList();
    final bloks = await StorageService.getBlokMasterList();
    final kops = await StorageService.getKoperasiList();

    final unitSet = <String>{'SEMUA', ...kops};
    for (final l in laps) {
      if (l.koperasi.trim().isNotEmpty) {
        unitSet.add(l.koperasi.trim());
      }
    }

    if (!mounted) return;
    setState(() {
      _allLaporan = laps;
      _blokMaster = bloks;
      _koperasiList = unitSet.toList();
      if (!_koperasiList.contains(_selectedUnit)) {
        _selectedUnit = 'SEMUA';
      }
      _isLoading = false;
    });
  }

  List<RealisasiLaporan> get _filteredLaporan {
    final now = DateTime.now();
    return _allLaporan.where((lap) {
      if (lap.jenisTemplate != JenisTemplate.lhpPanen) return false;
      if (_selectedUnit != 'SEMUA' && lap.koperasi != _selectedUnit) {
        return false;
      }
      if (_selectedPeriode == 'HARI_INI') {
        return lap.tanggal.year == now.year &&
            lap.tanggal.month == now.month &&
            lap.tanggal.day == now.day;
      } else if (_selectedPeriode == 'BULAN_INI') {
        return lap.tanggal.year == now.year && lap.tanggal.month == now.month;
      }
      return true;
    }).toList();
  }

  String get _periodeDisplayLabel {
    final now = DateTime.now();
    if (_selectedPeriode == 'HARI_INI') {
      return DateFormat('dd/MM/yyyy').format(now);
    } else if (_selectedPeriode == 'BULAN_INI') {
      return DateFormat('MMMM yyyy', 'id_ID').format(now);
    }
    return 'Semua Periode';
  }

  Future<void> _exportAndShareExcel(RaporAggregationResult agg) async {
    if (agg.pemanenRanking.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada data LHP Panen pada filter ini.')),
      );
      return;
    }
    setState(() => _isExporting = true);
    try {
      final file = await ExcelRaporService.generateExcelFile(
        agg: agg,
        periodeLabel: _periodeDisplayLabel,
        unitLabel: _selectedUnit,
      );
      await Share.shareXFiles(
        [XFile(file.path)],
        text:
            'Rapor Produktivitas Pemanen & Blok ($_selectedUnit - $_periodeDisplayLabel)',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              backgroundColor: Colors.red,
              content: Text('Gagal membuat Excel: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _shareWhatsAppSummary(RaporAggregationResult agg) async {
    if (agg.pemanenRanking.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada data LHP Panen pada filter ini.')),
      );
      return;
    }
    final sb = StringBuffer();
    sb.writeln('*RAPOR PRODUKTIVITAS PEMANEN & BLOK*');
    sb.writeln('Unit    : $_selectedUnit');
    sb.writeln('Periode : $_periodeDisplayLabel');
    sb.writeln('==============================');
    sb.writeln(
        'Total Panen : *${agg.grandJjg} jjg (${WaFormatterService.fmtNum(agg.grandKg)} kg)*');
    sb.writeln('Total Luas  : *${WaFormatterService.fmtNum(agg.grandHa)} ha*');
    sb.writeln(
        'Total Brdl  : *${WaFormatterService.fmtNum(agg.grandBrndl)} kg* | HK: *${agg.grandHk}*');
    sb.writeln('------------------------------');
    sb.writeln('*PERINGKAT PEMANEN:*');
    for (int i = 0; i < agg.pemanenRanking.length; i++) {
      final p = agg.pemanenRanking[i];
      final medal = i == 0
          ? '🥇'
          : i == 1
              ? '🥈'
              : i == 2
                  ? '🥉'
                  : '${i + 1}.';
      sb.writeln(
          '$medal *${p.nama}* = ${p.totalJjg} jjg (${WaFormatterService.fmtNum(p.totalKg)} kg) | ${p.totalHk} HK (${WaFormatterService.fmtNum(p.avgJjgPerHk, maxDec: 1)} jjg/HK)');
    }
    sb.writeln('------------------------------');
    sb.writeln('*REKAP PER BLOK:*');
    for (int i = 0; i < agg.blokRekap.length; i++) {
      final b = agg.blokRekap[i];
      sb.writeln(
          '${i + 1}. *Blok ${b.kodeBlok}* = ${b.totalJjg} jjg (${WaFormatterService.fmtNum(b.totalKg)} kg) | ${WaFormatterService.fmtNum(b.totalHa)} ha | Brdl ${WaFormatterService.fmtNum(b.totalBrndl)} kg');
    }

    await Share.share(sb.toString().trim());
  }
    @override
  Widget build(BuildContext context) {
    final agg = ExcelRaporService.aggregateLhp(
      laporanList: _filteredLaporan,
      blokMasterList: _blokMaster,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF064E3B),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Rapor Produktivitas Panen',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text('Peringkat Pemanen & Data Per Blok',
                style: TextStyle(fontSize: 11, color: Color(0xFFA7F3D0))),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Bagikan Teks WhatsApp',
            onPressed: () => _shareWhatsAppSummary(agg),
            icon: const Icon(Icons.share),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ElevatedButton.icon(
              onPressed:
                  _isExporting ? null : () => _exportAndShareExcel(agg),
              icon: _isExporting
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.table_view, size: 17),
              label: const Text('Excel',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFACC15),
                foregroundColor: const Color(0xFF064E3B),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFFACC15),
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: const Color(0xFFA7F3D0),
          tabs: [
            Tab(
                icon: const Icon(Icons.emoji_events, size: 18),
                text: 'Peringkat (${agg.pemanenRanking.length})'),
            Tab(
                icon: const Icon(Icons.grid_view_rounded, size: 18),
                text: 'Per Blok (${agg.blokRekap.length})'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildFilterAndSummaryHeader(agg),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildPeringkatTab(agg),
                      _buildPerBlokTab(agg),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildFilterAndSummaryHeader(RaporAggregationResult agg) {
    final avgJjgHk = agg.grandHk > 0 ? (agg.grandJjg / agg.grandHk) : 0.0;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedUnit,
                  isDense: true,
                  decoration: const InputDecoration(
                    labelText: 'Unit / Koperasi',
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  items: _koperasiList
                      .map((u) => DropdownMenuItem(
                          value: u,
                          child: Text(u, style: const TextStyle(fontSize: 12))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedUnit = v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedPeriode,
                  isDense: true,
                  decoration: const InputDecoration(
                    labelText: 'Periode',
                    border: OutlineInputBorder(),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: 'HARI_INI',
                        child:
                            Text('Hari Ini', style: TextStyle(fontSize: 12))),
                    DropdownMenuItem(
                        value: 'BULAN_INI',
                        child:
                            Text('Bulan Ini', style: TextStyle(fontSize: 12))),
                    DropdownMenuItem(
                        value: 'SEMUA',
                        child: Text('Semua Data',
                            style: TextStyle(fontSize: 12))),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedPeriode = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF064E3B), Color(0xFF047857)],
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _kpiMini('TOTAL JJG',
                    WaFormatterService.fmtNum(agg.grandJjg.toDouble())),
                _kpiMini('EST. KG', WaFormatterService.fmtNum(agg.grandKg)),
                _kpiMini('LUAS HA', WaFormatterService.fmtNum(agg.grandHa)),
                _kpiMini('BRDL KG', WaFormatterService.fmtNum(agg.grandBrndl)),
                _kpiMini(
                    'JJG/HK', WaFormatterService.fmtNum(avgJjgHk, maxDec: 1)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiMini(String label, String val) {
    return Column(
      children: [
        Text(label,
            style: const TextStyle(
                color: Color(0xFFA7F3D0),
                fontSize: 9.5,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(val,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold)),
      ],
    );
  }
    Widget _buildPeringkatTab(RaporAggregationResult agg) {
    if (agg.pemanenRanking.isEmpty) {
      return const Center(
        child: Text(
          'Belum ada data LHP Panen untuk periode & unit ini.\nSilakan input LHP Panen terlebih dahulu.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.black54),
        ),
      );
    }

    final topJjg = agg.pemanenRanking.first.totalJjg > 0
        ? agg.pemanenRanking.first.totalJjg
        : 1;

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: agg.pemanenRanking.length,
      itemBuilder: (context, idx) {
        final item = agg.pemanenRanking[idx];
        final progress = (item.totalJjg / topJjg).clamp(0.05, 1.0);
        final isTop3 = idx < 3;

        Color badgeBg = const Color(0xFFE2E8F0);
        Color badgeFg = const Color(0xFF334155);
        String rankText = '#${idx + 1}';

        if (idx == 0) {
          badgeBg = const Color(0xFFFEF3C7);
          badgeFg = const Color(0xFFB45309);
          rankText = '🥇 #1';
        } else if (idx == 1) {
          badgeBg = const Color(0xFFF1F5F9);
          badgeFg = const Color(0xFF475569);
          rankText = '🥈 #2';
        } else if (idx == 2) {
          badgeBg = const Color(0xFFFFEDD5);
          badgeFg = const Color(0xFFC2410C);
          rankText = '🥉 #3';
        }

        String predikat = 'STANDAR';
        Color predBg = const Color(0xFFF1F5F9);
        Color predFg = const Color(0xFF475569);
        if (item.avgJjgPerHk >= 90) {
          predikat = 'TOP PERFORMER';
          predBg = const Color(0xFFDCFCE7);
          predFg = const Color(0xFF15803D);
        } else if (item.avgJjgPerHk >= 70) {
          predikat = 'DI ATAS BASIS';
          predBg = const Color(0xFFDBEAFE);
          predFg = const Color(0xFF1D4ED8);
        }

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          elevation: isTop3 ? 2 : 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: isTop3
                ? const BorderSide(color: Color(0xFFFACC15), width: 1.2)
                : BorderSide.none,
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(rankText,
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: badgeFg)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.nama,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 14)),
                          Text(
                              '${item.koperasi} • Blok: ${item.blokSet.join(', ')}',
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.black54)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: predBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(predikat,
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: predFg)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isTop3
                          ? const Color(0xFF059669)
                          : const Color(0xFF10B981),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _statChip('Total', '${item.totalJjg} Jjg'),
                    _statChip(
                        'Est. Kg', '${WaFormatterService.fmtNum(item.totalKg)} kg'),
                    _statChip('HK', '${item.totalHk} HK'),
                    _statChip('Rata2/HK',
                        '${WaFormatterService.fmtNum(item.avgJjgPerHk, maxDec: 1)} Jjg'),
                    _statChip('Brdl',
                        '${WaFormatterService.fmtNum(item.totalBrndl)} kg'),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    }
    Widget _buildPerBlokTab(RaporAggregationResult agg) {
    if (agg.blokRekap.isEmpty) {
      return const Center(
        child: Text(
          'Belum ada rekap blok pada filter ini.',
          style: TextStyle(color: Colors.black54),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: agg.blokRekap.length,
      itemBuilder: (context, idx) {
        final b = agg.blokRekap[idx];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF064E3B),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text('BLOK ${b.kodeBlok}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13)),
                        ),
                        const SizedBox(width: 8),
                        Text('BJR: ${b.bjr.toStringAsFixed(2)} kg',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF047857))),
                      ],
                    ),
                    Text(
                        '${WaFormatterService.fmtNum(b.jjgPerHa, maxDec: 1)} Jjg/Ha',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1D4ED8))),
                  ],
                ),
                const Divider(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _statChip('Janjang', '${b.totalJjg} Jjg'),
                    _statChip(
                        'Est. Kg', '${WaFormatterService.fmtNum(b.totalKg)} kg'),
                    _statChip(
                        'Luas', '${WaFormatterService.fmtNum(b.totalHa)} Ha'),
                    _statChip('Brdl',
                        '${WaFormatterService.fmtNum(b.totalBrndl)} kg'),
                    _statChip('HK', '${b.totalHk} HK'),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Pemanen (${b.pemanenSet.length}): ${b.pemanenSet.join(', ')}',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statChip(String label, String val) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 10, color: Colors.black54)),
        Text(val,
            style:
                const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
