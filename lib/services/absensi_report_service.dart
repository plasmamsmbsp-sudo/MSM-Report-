import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/ops_models.dart';

class RekapKategoriSummary {
  final KategoriAbsensi kategori;
  final String judul;
  final String subInfo;
  final int tersediaHk;
  final int hadirHk;
  final int sakitHk;
  final int izinHk;
  final int cutiHk;
  final int mangkirHk;
  final int trainingHk;
  final int masukBaruHk;
  final int keluarHk;

  const RekapKategoriSummary({
    required this.kategori,
    required this.judul,
    this.subInfo = '',
    this.tersediaHk = 0,
    this.hadirHk = 0,
    this.sakitHk = 0,
    this.izinHk = 0,
    this.cutiHk = 0,
    this.mangkirHk = 0,
    this.trainingHk = 0,
    this.masukBaruHk = 0,
    this.keluarHk = 0,
  });

  double get persenHadir =>
      tersediaHk > 0 ? (hadirHk / tersediaHk) * 100.0 : 0.0;

  String get persenLabel => '${persenHadir.round()}%';
}

class AbsensiReportService {
  static const List<String> _hariIndo = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static String namaHari(DateTime d) =>
      _hariIndo[(d.weekday - 1).clamp(0, 6)];

  static String formatTglGaris(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd-$mm-${d.year}';
  }

  static String _hkOrDash(int val) => val > 0 ? '$val HK' : '- HK';
  static String _hkLowerOrDash(int val) => val > 0 ? '$val hk' : '- hk';

  static String labelKategori(KategoriAbsensi k) {
    switch (k) {
      case KategoriAbsensi.supervisi:
        return '1. SUPERVISI';
      case KategoriAbsensi.tkPanen:
        return '2. TK PANEN';
      case KategoriAbsensi.tkRawat:
        return '3. TK RAWAT Semprot & TK Manual';
      case KategoriAbsensi.tkLoading:
        return '4. TK LOADING';
    }
  }

  static List<RekapKategoriSummary> hitungRekapKategori(
    List<LaporanAbsensiHarian> daftar,
  ) {
    RekapKategoriSummary bangun(KategoriAbsensi kat, String judul, String sub) {
      final cocok = daftar.where((e) => e.kategori == kat).toList();
      int tersedia = 0;
      int hadir = 0;
      int sakit = 0;
      int izin = 0;
      int cuti = 0;
      int mangkir = 0;
      int training = 0;
      int masukBaru = 0;
      int keluar = 0;

      for (final lap in cocok) {
        tersedia += lap.tersediaHk;
        hadir += lap.hadirHk;
        sakit += lap.sakitHk;
        izin += lap.izinHk;
        cuti += lap.cutiHk;
        mangkir += lap.mangkirHk;
        training += lap.trainingHk;
        masukBaru += lap.masukBaruHk;
        keluar += lap.keluarHk;
      }

      return RekapKategoriSummary(
        kategori: kat,
        judul: judul,
        subInfo: sub,
        tersediaHk: tersedia,
        hadirHk: hadir,
        sakitHk: sakit,
        izinHk: izin,
        cutiHk: cuti,
        mangkirHk: mangkir,
        trainingHk: training,
        masukBaruHk: masukBaru,
        keluarHk: keluar,
      );
    }

    return [
      bangun(KategoriAbsensi.supervisi, '1. SUPERVISI', ''),
      bangun(KategoriAbsensi.tkPanen, '2. TK PANEN', ''),
      bangun(
          KategoriAbsensi.tkRawat, '3. TK RAWAT', 'Semprot & TK Manual'),
      bangun(KategoriAbsensi.tkLoading, '4. TK LOADING', ''),
    ];
  }

  static String buildTeksRekapAsisten({
    required DateTime tanggal,
    required String afdeling,
    required String estate,
    required List<LaporanAbsensiHarian> laporanHariIni,
    int totalFoto = 0,
  }) {
    final rekapList = hitungRekapKategori(laporanHariIni);
    final sup = rekapList[0];
    final pan = rekapList[1];
    final raw = rekapList[2];
    final lod = rekapList[3];

    final totalTersedia =
        sup.tersediaHk + pan.tersediaHk + raw.tersediaHk + lod.tersediaHk;
    final totalHadir =
        sup.hadirHk + pan.hadirHk + raw.hadirHk + lod.hadirHk;
    final totalPersen = totalTersedia > 0
        ? '${((totalHadir / totalTersedia) * 100).round()}%'
        : '0%';

    final sb = StringBuffer()
      ..writeln('*LAPORAN ABSENSI*')
      ..writeln('Afdeling : $afdeling')
      ..writeln('Estate : $estate')
      ..writeln('Hari : ${namaHari(tanggal)}')
      ..writeln('Tgl : ${formatTglGaris(tanggal)}');

    if (totalFoto > 0) {
      sb.writeln('Foto Absensi : $totalFoto Foto (Terlampir di Poster)');
    }

    sb
      ..writeln('____________________________')
      ..writeln('1. SUPERVISI')
      ..writeln('Tersedia : ${_hkLowerOrDash(sup.tersediaHk)}')
      ..writeln('Hadir : ${_hkLowerOrDash(sup.hadirHk)}')
      ..writeln('% : ${sup.persenLabel}')
      ..writeln('Mangkir : ${_hkOrDash(sup.mangkirHk)}')
      ..writeln('Sakit : ${_hkOrDash(sup.sakitHk)}')
      ..writeln('Izin : ${_hkOrDash(sup.izinHk)}')
      ..writeln('___________________________')
      ..writeln('2. TK PANEN')
      ..writeln('Tersedia : ${_hkLowerOrDash(pan.tersediaHk)}')
      ..writeln('Hadir : ${_hkLowerOrDash(pan.hadirHk)}')
      ..writeln('% : ${pan.persenLabel}')
      ..writeln('Cuti : ${_hkOrDash(pan.cutiHk)}')
      ..writeln('Sakit : ${_hkOrDash(pan.sakitHk)}')
      ..writeln('Mangkir : ${_hkOrDash(pan.mangkirHk)}')
      ..writeln('Izin : ${_hkOrDash(pan.izinHk)}')
      ..writeln('Training : ${_hkOrDash(pan.trainingHk)}')
      ..writeln('Keluar : ${_hkOrDash(pan.keluarHk)}')
      ..writeln('____________________________')
      ..writeln('3. TK RAWAT Semprot & TK Manual')
      ..writeln('Tersedia : ${_hkLowerOrDash(raw.tersediaHk)}')
      ..writeln('Hadir : ${_hkLowerOrDash(raw.hadirHk)}')
      ..writeln('% : ${raw.persenLabel}')
      ..writeln('Sakit : ${_hkOrDash(raw.sakitHk)}')
      ..writeln('Cuti : ${_hkOrDash(raw.cutiHk)}')
      ..writeln('Mangkir : ${_hkOrDash(raw.mangkirHk)}')
      ..writeln('Izin : ${_hkOrDash(raw.izinHk)}')
      ..writeln('Masuk (Baru) : ${_hkOrDash(raw.masukBaruHk)}')
      ..writeln('___________________________')
      ..writeln('4. TK LOADING')
      ..writeln('Tersedia : ${_hkLowerOrDash(lod.tersediaHk)}')
      ..writeln('Hadir : ${_hkLowerOrDash(lod.hadirHk)}')
      ..writeln('% : ${lod.persenLabel}')
      ..writeln('____________________________')
      ..writeln('*REKAP TOTAL ABSENSI*')
      ..writeln('Total Tersedia : $totalTersedia HK')
      ..writeln('Total Hadir : $totalHadir HK')
      ..writeln('Persentase Hadir : $totalPersen');

    return sb.toString().trim();
  }

  static Future<File?> capturePosterPng(GlobalKey boundaryKey) async {
    try {
      final ctx = boundaryKey.currentContext;
      if (ctx == null) return null;
      final boundary = ctx.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;

      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/poster_absensi_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(byteData.buffer.asUint8List());
      return file;
    } catch (_) {
      return null;
    }
  }

  static Future<void> sharePosterAndText({
    required GlobalKey boundaryKey,
    required String captionText,
  }) async {
    final pngFile = await capturePosterPng(boundaryKey);
    if (pngFile != null && await pngFile.exists()) {
      await Share.shareXFiles(
        [XFile(pngFile.path)],
        text: captionText,
      );
    } else {
      await Share.share(captionText);
    }
  }
}
class PosterAbsensiPortraitWidget extends StatelessWidget {
  final DateTime tanggal;
  final String afdeling;
  final String estate;
  final String judulSub;
  final List<String> fotoPaths; // minimal 1, maksimal 4 foto
  final List<RekapKategoriSummary> kategoriSummaries;

  const PosterAbsensiPortraitWidget({
    super.key,
    required this.tanggal,
    required this.afdeling,
    required this.estate,
    required this.judulSub,
    required this.fotoPaths,
    required this.kategoriSummaries,
  });

  @override
  Widget build(BuildContext context) {
    final validFotos = fotoPaths
        .where((p) => p.trim().isNotEmpty && File(p).existsSync())
        .take(4)
        .toList();

    final totalTersedia =
        kategoriSummaries.fold<int>(0, (s, e) => s + e.tersediaHk);
    final totalHadir =
        kategoriSummaries.fold<int>(0, (s, e) => s + e.hadirHk);
    final persenTotal = totalTersedia > 0
        ? '${((totalHadir / totalTersedia) * 100).round()}%'
        : '0%';

    return AspectRatio(
      aspectRatio: 9 / 16,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF042F2E),
              Color(0xFF064E3B),
              Color(0xFF0F172A),
            ],
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Poster
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PT KENCANA AGRI • PLASMA AREA 4',
                        style: TextStyle(
                          color: Color(0xFFFACC15),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'LAPORAN ABSENSI HARIAN',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        'Afd: $afdeling • Estate: $estate',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFACC15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text(
                        persenTotal,
                        style: const TextStyle(
                          color: Color(0xFF042F2E),
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Text(
                        'HADIR',
                        style: TextStyle(
                          color: Color(0xFF042F2E),
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${AbsensiReportService.namaHari(tanggal)}, ${AbsensiReportService.formatTglGaris(tanggal)} • $judulSub',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),

            // Frame Foto Bukti (1 s/d 4 Foto)
            Expanded(
              flex: 5,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white24),
                ),
                clipBehavior: Clip.antiAlias,
                child: validFotos.isEmpty
                    ? const Center(
                        child: Text(
                          'Foto Absensi (Min. 1 - Maks. 4 Foto)',
                          style: TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      )
                    : _buildPhotoGrid(validFotos),
              ),
            ),
            const SizedBox(height: 10),

            // Kartu Ringkasan Kategori & Rekap Total
            Expanded(
              flex: 5,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ...kategoriSummaries.map(
                      (k) => Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  k.judul,
                                  style: const TextStyle(
                                    color: Color(0xFF0F172A),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (k.subInfo.isNotEmpty)
                                  Text(
                                    k.subInfo,
                                    style: const TextStyle(
                                      color: Color(0xFF64748B),
                                      fontSize: 9,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            '${k.hadirHk}/${k.tersediaHk} HK (${k.persenLabel})',
                            style: const TextStyle(
                              color: Color(0xFF065F46),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'REKAP TOTAL ABSENSI',
                          style: TextStyle(
                            color: Color(0xFF042F2E),
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'Hadir $totalHadir / $totalTersedia HK ($persenTotal)',
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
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
    );
  }

  Widget _buildPhotoGrid(List<String> fotos) {
    if (fotos.length == 1) {
      return Image.file(File(fotos[0]), fit: BoxFit.cover, width: double.infinity);
    }
    if (fotos.length == 2) {
      return Row(
        children: [
          Expanded(child: Image.file(File(fotos[0]), fit: BoxFit.cover, height: double.infinity)),
          const SizedBox(width: 2),
          Expanded(child: Image.file(File(fotos[1]), fit: BoxFit.cover, height: double.infinity)),
        ],
      );
    }
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(child: Image.file(File(fotos[0]), fit: BoxFit.cover, height: double.infinity)),
              const SizedBox(width: 2),
              Expanded(child: Image.file(File(fotos[1]), fit: BoxFit.cover, height: double.infinity)),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Expanded(
          child: Row(
            children: [
              Expanded(child: Image.file(File(fotos[2]), fit: BoxFit.cover, height: double.infinity)),
              const SizedBox(width: 2),
              Expanded(
                child: fotos.length >= 4
                    ? Image.file(File(fotos[3]), fit: BoxFit.cover, height: double.infinity)
                    : Container(
                        color: Colors.black38,
                        alignment: Alignment.center,
                        child: const Text(
                          '3 Foto',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
