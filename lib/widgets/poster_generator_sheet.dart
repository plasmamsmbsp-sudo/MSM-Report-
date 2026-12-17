import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/ops_models.dart';
import '../services/wa_formatter_service.dart';

class PosterGeneratorSheet extends StatefulWidget {
  final RealisasiLaporan laporan;
  const PosterGeneratorSheet({super.key, required this.laporan});

  @override
  State<PosterGeneratorSheet> createState() => _PosterGeneratorSheetState();
}

class _PosterGeneratorSheetState extends State<PosterGeneratorSheet> {
  final GlobalKey _posterKey = GlobalKey();
  bool _isExporting = false;
  int _selectedTheme = 0;

  final List<List<Color>> _themes = [
    [const Color(0xFF14532D), const Color(0xFF166534)],
    [const Color(0xFF1E3A8A), const Color(0xFF1D4ED8)],
    [const Color(0xFF18181B), const Color(0xFF27272A)],
  ];

  Future<void> _bagikanGambarPoster() async {
    setState(() => _isExporting = true);
    try {
      await Future.delayed(const Duration(milliseconds: 120));
      final boundary = _posterKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final Uint8List pngBytes = byteData.buffer.asUint8List();
      final dir = await getTemporaryDirectory();
      final file = File(
          '${dir.path}/Laporan_Kencana_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(pngBytes);

      await Share.shareXFiles(
        [XFile(file.path)],
        text:
            'Laporan ${widget.laporan.namaAktivitas} - ${widget.laporan.koperasi}',
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lap = widget.laporan;
    final tgl = DateFormat('dd MMMM yyyy', 'id_ID').format(lap.tanggal);
    final colors = _themes[_selectedTheme];

    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('AI Poster Infografis Laporan',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Row(
                  children: [
                    _themeDot(0, const Color(0xFF166534)),
                    _themeDot(1, const Color(0xFF1D4ED8)),
                    _themeDot(2, const Color(0xFF27272A)),
                  ],
                )
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: RepaintBoundary(
                key: _posterKey,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: colors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Image.asset(
                              'assets/logo_kencana.png',
                              width: 34,
                              height: 34,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('PT KENCANA AGRI',
                                    style: TextStyle(
                                        color: Color(0xFFFACC15),
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13,
                                        letterSpacing: 1)),
                                Text(lap.koperasi,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 17)),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(tgl,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600)),
                          )
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(lap.namaAktivitas.toUpperCase(),
                                style: const TextStyle(
                                    color: Color(0xFFFEF08A),
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16)),
                            if (lap.jenisTemplate != JenisTemplate.lhpPanen &&
                                lap.jenisTemplate !=
                                    JenisTemplate.restanPanen) ...[
                              const SizedBox(height: 4),
                              Text('Mandor Lapangan: ${lap.mandor}',
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 13)),
                            ]
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (lap.jenisTemplate == JenisTemplate.lhpPanen)
                        _buildLhpPosterBody(lap)
                      else if (lap.jenisTemplate == JenisTemplate.restanPanen)
                        _buildRestanPosterBody(lap)
                      else
                        ...lap.items.map((item) => _buildTargetPosterCard(item)),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text(
                          'PLASMA WANGGARASI • DIGITAL FIELD REPORT',
                          style: TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.bold),
                        ),
                      )
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isExporting ? null : _bagikanGambarPoster,
                icon: const Icon(Icons.share),
                label: Text(
                  _isExporting
                      ? 'Merender Gambar HD...'
                      : 'BAGIKAN GAMBAR LAPORAN KE WA',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1B5E20),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          )
        ],
      ),
    );
  }
    Widget _buildLhpPosterBody(RealisasiLaporan lap) {
    final totalJjg =
        lap.blokLhpList.fold<int>(0, (s, b) => s + b.totalJjg);
    final totalBrndl =
        lap.blokLhpList.fold<double>(0, (s, b) => s + b.totalBrndl);
    final totalHk =
        lap.blokLhpList.fold<int>(0, (s, b) => s + b.totalHk);
    final totalHa =
        lap.blokLhpList.fold<double>(0, (s, b) => s + b.totalHa);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _statChip('Hasil Panen', '$totalJjg Jjg'),
              _statChip(
                  'Brondolan', '${WaFormatterService.fmtNum(totalBrndl)} kg'),
              _statChip('Luas / HK',
                  '${WaFormatterService.fmtNum(totalHa)} Ha / $totalHk'),
            ],
          ),
          const Divider(height: 18),
          ...lap.blokLhpList.map((b) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${b.isScoutHarvesting ? "[Scout] " : ""}Blok ${b.kodeBlok}',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    Text(
                      '${b.totalJjg} Jjg • ${WaFormatterService.fmtNum(b.totalHa)} Ha • ${b.totalHk} HK',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildRestanPosterBody(RealisasiLaporan lap) {
    final r = lap.restanData ?? RestanData();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _statChip('Restan Kmrn',
                  '${r.restanKmrnJjg} Jjg (${WaFormatterService.fmtNum(r.restanKmrnKg)} kg)'),
              _statChip('Panen HI',
                  '${r.panenHiJjg} Jjg (${WaFormatterService.fmtNum(r.panenHiKg)} kg)'),
              _statChip('Kirim HI',
                  '${r.totalKirimJjg} Jjg (${WaFormatterService.fmtNum(r.totalKirimKg)} kg)'),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'RESTAN HI: ${r.restanHiJjg} Jjg (${WaFormatterService.fmtNum(r.restanHiKg)} kg) • Brondol: ${WaFormatterService.fmtNum(r.brondolKg)} kg',
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Color(0xFF14532D)),
            ),
          ),

          // RINCIAN BLOK KIRIM HI
          const Divider(height: 16),
          Text(
              'Rincian Kirim HI (${r.totalKirimJjg} jjg / ${WaFormatterService.fmtNum(r.totalKirimKg)} kg):',
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Color(0xFF1B5E20))),
          const SizedBox(height: 4),
          if (r.kirimList.isEmpty)
            const Text('• Tidak ada pengiriman (0 jjg)',
                style: TextStyle(fontSize: 12, color: Colors.black54))
          else
            ...r.kirimList.map((k) => Text(
                  '• Blok ${k.blok} = ${k.jjg} jjg (est ${WaFormatterService.fmtNum(k.kg)} kg)',
                  style: const TextStyle(fontSize: 12),
                )),

          // RINCIAN BLOK RESTAN TPH
          const Divider(height: 16),
          const Text('Rincian Blok Restan TPH:',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Color(0xFF1B5E20))),
          const SizedBox(height: 4),
          if (r.blokRestanList.isEmpty)
            const Text('• Nihil (0 jjg)',
                style: TextStyle(fontSize: 12, color: Colors.black54))
          else
            ...r.blokRestanList.map((b) => Text(
                  '• ${b.blok} = ${b.jjg} jjg (${WaFormatterService.fmtNum(b.kg)} kg)',
                  style: const TextStyle(fontSize: 12),
                )),

          // RINCIAN BLOK RESTAN TERMINAL
          const Divider(height: 16),
          Text('Rincian Blok Restan Terminal = ${r.totalTerminalJjg} jjg:',
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: Color(0xFF1B5E20))),
          const SizedBox(height: 4),
          if (r.terminalRestanList.isEmpty)
            const Text('• Nihil (0 jjg)',
                style: TextStyle(fontSize: 12, color: Colors.black54))
          else
            ...r.terminalRestanList.map((t) => Text(
                  '• ${t.blok} = ${t.jjg} jjg${t.kg > 0 ? ' (${WaFormatterService.fmtNum(t.kg)} kg)' : ''}',
                  style: const TextStyle(fontSize: 12),
                )),
        ],
      ),
    );
  }

  Widget _buildTargetPosterCard(SubRealisasiItem item) {
    final ach = item.achievement.clamp(0, 100).toDouble();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(item.subJudul.toUpperCase(),
                  style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      color: Color(0xFF14532D))),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Ach: ${WaFormatterService.fmtNum(item.achievement, maxDec: 1)}%',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Color(0xFF15803D)),
                ),
              )
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ach / 100,
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              color: const Color(0xFF16A34A),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _statChip('Target Bln',
                  '${WaFormatterService.fmtNum(item.targetBulan)} ${item.satuan}'),
              _statChip('Actual HI',
                  '${WaFormatterService.fmtNum(item.actualHi)} ${item.satuan}'),
              _statChip('Actual SHI',
                  '${WaFormatterService.fmtNum(item.actualShi)} ${item.satuan}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _themeDot(int idx, Color c) {
    return GestureDetector(
      onTap: () => setState(() => _selectedTheme = idx),
      child: Container(
        margin: const EdgeInsets.only(left: 6),
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: c,
          shape: BoxShape.circle,
          border: Border.all(
            color: _selectedTheme == idx ? Colors.amber : Colors.transparent,
            width: 2.5,
          ),
        ),
      ),
    );
  }

  Widget _statChip(String label, String val) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 10, color: Colors.black54)),
        Text(val,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.black87)),
      ],
    );
  }
}
