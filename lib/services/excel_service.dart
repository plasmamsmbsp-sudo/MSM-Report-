import 'dart:io';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/ops_models.dart';

class ExcelService {
  static Future<void> exportToExcel(List<RealisasiLaporan> list) async {
    final excel = Excel.createExcel();
    excel.rename('Sheet1', 'Rekap Semua Realisasi');

    final headerStyle = CellStyle(
      bold: true,
      backgroundColorHex: ExcelColor.fromHexString('#1B5E20'),
      fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
    );

    final headers = [
      'Tanggal',
      'Unit / Koperasi',
      'Mandor',
      'Aktivitas Utama',
      'Sub Pekerjaan',
      'Periode',
      'Target Bulan',
      'Satuan',
      'HK Efektif',
      'Target/Hari',
      'Target SHI',
      'Actual HI',
      'Actual SHI',
      'Jjg HI',
      'Jjg SHI',
      'BJR',
      'Achievement (%)',
      'Sisa Target',
      'Sisa Hari',
      'Target Actual/Hari',
    ];

    void populateSheet(Sheet sheet, List<RealisasiLaporan> items) {
      sheet.appendRow(headers.map((h) => TextCellValue(h)).toList());
      for (int c = 0; c < headers.length; c++) {
        sheet
            .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0))
            .cellStyle = headerStyle;
      }

      for (final lap in items) {
        final tgl = DateFormat('dd/MM/yyyy').format(lap.tanggal);
        for (final sub in lap.items) {
          sheet.appendRow([
            TextCellValue(tgl),
            TextCellValue(lap.koperasi),
            TextCellValue(lap.mandor),
            TextCellValue(lap.namaAktivitas),
            TextCellValue(sub.subJudul),
            TextCellValue(sub.periodeLabel),
            DoubleCellValue(sub.targetBulan),
            TextCellValue(sub.satuan),
            DoubleCellValue(sub.hariKerjaEfektif),
            DoubleCellValue(double.parse(sub.targetPerHari.toStringAsFixed(2))),
            DoubleCellValue(sub.targetShi),
            DoubleCellValue(sub.actualHi),
            DoubleCellValue(sub.actualShi),
            IntCellValue(sub.jjgHi ?? 0),
            IntCellValue(sub.jjgShi ?? 0),
            DoubleCellValue(sub.bjr ?? 0),
            DoubleCellValue(double.parse(sub.achievement.toStringAsFixed(1))),
            DoubleCellValue(double.parse(sub.sisaTarget.toStringAsFixed(2))),
            DoubleCellValue(sub.sisaHari),
            DoubleCellValue(
                double.parse(sub.targetActualPerHari.toStringAsFixed(2))),
          ]);
        }
      }
    }

    populateSheet(excel['Rekap Semua Realisasi'], list);

    final kategoriUnik = list.map((e) => e.namaAktivitas).toSet();
    for (final kat in kategoriUnik) {
      final clean = kat.replaceAll(RegExp(r'[\\/*?:\[\]]'), '');
      final safeName =
          clean.length > 25 ? clean.substring(0, 25) : clean;
      if (safeName.isNotEmpty && safeName != 'Rekap Semua Realisasi') {
        populateSheet(
            excel[safeName], list.where((e) => e.namaAktivitas == kat).toList());
      }
    }

    final bytes = excel.encode();
    if (bytes == null) return;

    final dir = await getTemporaryDirectory();
    final fileName =
        'Rekap_Realisasi_Harian_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.xlsx';
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes);

    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'Rekap Realisasi Pekerjaan Harian - PT Kencana Agri (Plasma Wanggarasi)',
    );
  }
}
