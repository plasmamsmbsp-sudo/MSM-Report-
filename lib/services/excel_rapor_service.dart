import 'dart:io';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import '../models/ops_models.dart';
import 'storage_service.dart';
import 'msm_cloud_sync_guard.dart';

class PemanenStatItem {
  final String nama;
  final String koperasi;
  final int totalJjg;
  final double totalKg;
  final double totalHa;
  final double totalBrndl;
  final int totalHk;
  final Set<String> blokSet;

  PemanenStatItem({
    required this.nama,
    required this.koperasi,
    required this.totalJjg,
    required this.totalKg,
    required this.totalHa,
    required this.totalBrndl,
    required this.totalHk,
    required this.blokSet,
  });

  double get avgJjgPerHk => totalHk > 0 ? totalJjg / totalHk : 0.0;
  double get avgKgPerHk => totalHk > 0 ? totalKg / totalHk : 0.0;
  double get avgHaPerHk => totalHk > 0 ? totalHa / totalHk : 0.0;
}

class BlokStatItem {
  final String kodeBlok;
  final double bjr;
  final int totalJjg;
  final double totalKg;
  final double totalHa;
  final double totalBrndl;
  final int totalHk;
  final Set<String> pemanenSet;

  BlokStatItem({
    required this.kodeBlok,
    required this.bjr,
    required this.totalJjg,
    required this.totalKg,
    required this.totalHa,
    required this.totalBrndl,
    required this.totalHk,
    required this.pemanenSet,
  });

  double get jjgPerHa => totalHa > 0 ? totalJjg / totalHa : 0.0;
}

class RaporDetailRow {
  final String tanggal;
  final String koperasi;
  final String mandor;
  final String blok;
  final double bjr;
  final String pemanen;
  final int jjg;
  final double kg;
  final double ha;
  final double brndl;

  RaporDetailRow({
    required this.tanggal,
    required this.koperasi,
    required this.mandor,
    required this.blok,
    required this.bjr,
    required this.pemanen,
    required this.jjg,
    required this.kg,
    required this.ha,
    required this.brndl,
  });
}

class RaporAggregationResult {
  final List<PemanenStatItem> pemanenRanking;
  final List<BlokStatItem> blokRekap;
  final List<RaporDetailRow> rawRows;
  final int grandJjg;
  final double grandKg;
  final double grandHa;
  final double grandBrndl;
  final int grandHk;

  RaporAggregationResult({
    required this.pemanenRanking,
    required this.blokRekap,
    required this.rawRows,
    required this.grandJjg,
    required this.grandKg,
    required this.grandHa,
    required this.grandBrndl,
    required this.grandHk,
  });
}

class ExcelRaporService {
  static String _normKey(String s) =>
      s.replaceAll('.', '').replaceAll(' ', '').toUpperCase().trim();

  static RaporAggregationResult aggregateLhp({
    required List<RealisasiLaporan> laporanList,
    required List<BlokMasterConfig> blokMasterList,
  }) {
    final Map<String, _TempPem> pemMap = {};
    final Map<String, _TempBlok> blokMap = {};
    final List<RaporDetailRow> rawRows = [];

    int grandJjg = 0;
    double grandKg = 0.0;
    double grandHa = 0.0;
    double grandBrndl = 0.0;
    int grandHk = 0;

    final sortedLaps = List<RealisasiLaporan>.from(laporanList)
      ..sort((a, b) => a.tanggal.compareTo(b.tanggal));

    for (final lap in sortedLaps) {
      if (lap.jenisTemplate != JenisTemplate.lhpPanen) continue;
      final tglStr = DateFormat('dd/MM/yyyy').format(lap.tanggal);

      for (final b in lap.blokLhpList) {
        final bjr = StorageService.getBjrForBlok(blokMasterList, b.kodeBlok);
        final bKey = _normKey(b.kodeBlok);

        for (final p in b.pemanenList) {
          final namaClean = p.nama.trim();
          if (namaClean.isEmpty) continue;
          if (p.jjg == 0 && p.ha == 0 && p.brndl == 0) continue;

          final double estKg = double.parse((p.jjg * bjr).toStringAsFixed(1));
          const int hk = 1;

          grandJjg += p.jjg;
          grandKg += estKg;
          grandHa += p.ha;
          grandBrndl += p.brndl;
          grandHk += hk;

          final pKey = '${namaClean.toUpperCase()}_${lap.koperasi}';
          pemMap.putIfAbsent(
              pKey, () => _TempPem(nama: namaClean, koperasi: lap.koperasi));
          pemMap[pKey]!.totalJjg += p.jjg;
          pemMap[pKey]!.totalKg += estKg;
          pemMap[pKey]!.totalHa += p.ha;
          pemMap[pKey]!.totalBrndl += p.brndl;
          pemMap[pKey]!.totalHk += hk;
          pemMap[pKey]!.blokSet.add(b.kodeBlok.trim());

          blokMap.putIfAbsent(
              bKey, () => _TempBlok(kodeBlok: b.kodeBlok.trim(), bjr: bjr));
          blokMap[bKey]!.totalJjg += p.jjg;
          blokMap[bKey]!.totalKg += estKg;
          blokMap[bKey]!.totalHa += p.ha;
          blokMap[bKey]!.totalBrndl += p.brndl;
          blokMap[bKey]!.totalHk += hk;
          blokMap[bKey]!.pemanenSet.add(namaClean);

          rawRows.add(RaporDetailRow(
            tanggal: tglStr,
            koperasi: lap.koperasi,
            mandor: lap.mandor,
            blok: b.kodeBlok.trim(),
            bjr: bjr,
            pemanen: namaClean,
            jjg: p.jjg,
            kg: estKg,
            ha: p.ha,
            brndl: p.brndl,
          ));
        }
      }
    }

    final pemList = pemMap.values
        .map((e) => PemanenStatItem(
              nama: e.nama,
              koperasi: e.koperasi,
              totalJjg: e.totalJjg,
              totalKg: e.totalKg,
              totalHa: e.totalHa,
              totalBrndl: e.totalBrndl,
              totalHk: e.totalHk,
              blokSet: e.blokSet,
            ))
        .toList()
      ..sort((a, b) => b.totalJjg.compareTo(a.totalJjg));

    final blokList = blokMap.values
        .map((e) => BlokStatItem(
              kodeBlok: e.kodeBlok,
              bjr: e.bjr,
              totalJjg: e.totalJjg,
              totalKg: e.totalKg,
              totalHa: e.totalHa,
              totalBrndl: e.totalBrndl,
              totalHk: e.totalHk,
              pemanenSet: e.pemanenSet,
            ))
        .toList()
      ..sort((a, b) => b.totalJjg.compareTo(a.totalJjg));

    return RaporAggregationResult(
      pemanenRanking: pemList,
      blokRekap: blokList,
      rawRows: rawRows,
      grandJjg: grandJjg,
      grandKg: grandKg,
      grandHa: grandHa,
      grandBrndl: grandBrndl,
      grandHk: grandHk,
    );
  }
    static Future<File> generateExcelFile({
    required RaporAggregationResult agg,
    required String periodeLabel,
    required String unitLabel,
  }) async {
    final excel = Excel.createExcel();
    const s1Name = 'PERINGKAT PEMANEN';
    const s2Name = 'REKAP PER BLOK';
    const s3Name = 'RINCIAN HARIAN';

    final defaultSheet = excel.getDefaultSheet() ?? 'Sheet1';
    excel.rename(defaultSheet, s1Name);

    final s1 = excel[s1Name];
    final s2 = excel[s2Name];
    final s3 = excel[s3Name];

    final cEmeraldDark = ExcelColor.fromHexString('#FF064E3B');
    final cEmeraldMed = ExcelColor.fromHexString('#FF047857');
    final cEmeraldSoft = ExcelColor.fromHexString('#FFD1FAE5');
    final cGoldSoft = ExcelColor.fromHexString('#FFFEF3C7');
    final cGoldText = ExcelColor.fromHexString('#FF92400E');
    final cZebra = ExcelColor.fromHexString('#FFF8FAFC');
    final cBorder = ExcelColor.fromHexString('#FFCBD5E1');
    final cWhite = ExcelColor.fromHexString('#FFFFFFFF');
    final cDarkText = ExcelColor.fromHexString('#FF0F172A');

    final thinBorder =
        Border(borderStyle: BorderStyle.Thin, borderColorHex: cBorder);

    CellStyle styleTitle = CellStyle(
      backgroundColorHex: cEmeraldDark,
      fontColorHex: cWhite,
      bold: true,
      fontSize: 13,
      horizontalAlign: HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
    );

    CellStyle styleSubTitle = CellStyle(
      backgroundColorHex: cEmeraldMed,
      fontColorHex: cWhite,
      bold: false,
      fontSize: 10,
      horizontalAlign: HorizontalAlign.Left,
      verticalAlign: VerticalAlign.Center,
    );

    CellStyle styleHeader = CellStyle(
      backgroundColorHex: cEmeraldDark,
      fontColorHex: cWhite,
      bold: true,
      fontSize: 10,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
      topBorder: thinBorder,
      bottomBorder: thinBorder,
      leftBorder: thinBorder,
      rightBorder: thinBorder,
    );

    CellStyle styleKpiLabel = CellStyle(
      backgroundColorHex: cEmeraldSoft,
      fontColorHex: cDarkText,
      bold: true,
      fontSize: 9,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
      topBorder: thinBorder,
      bottomBorder: thinBorder,
      leftBorder: thinBorder,
      rightBorder: thinBorder,
    );

    CellStyle styleKpiVal = CellStyle(
      backgroundColorHex: cWhite,
      fontColorHex: cEmeraldDark,
      bold: true,
      fontSize: 12,
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
      topBorder: thinBorder,
      bottomBorder: thinBorder,
      leftBorder: thinBorder,
      rightBorder: thinBorder,
    );

    CellStyle dataStyle({
      bool alt = false,
      HorizontalAlign align = HorizontalAlign.Center,
      bool bold = false,
      ExcelColor? bg,
      ExcelColor? fg,
    }) {
      return CellStyle(
        backgroundColorHex: bg ?? (alt ? cZebra : cWhite),
        fontColorHex: fg ?? cDarkText,
        bold: bold,
        fontSize: 10,
        horizontalAlign: align,
        verticalAlign: VerticalAlign.Center,
        topBorder: thinBorder,
        bottomBorder: thinBorder,
        leftBorder: thinBorder,
        rightBorder: thinBorder,
      );
    }

    CellStyle styleTotalRow({HorizontalAlign align = HorizontalAlign.Right}) {
      return CellStyle(
        backgroundColorHex: cEmeraldSoft,
        fontColorHex: cEmeraldDark,
        bold: true,
        fontSize: 10,
        horizontalAlign: align,
        verticalAlign: VerticalAlign.Center,
        topBorder: thinBorder,
        bottomBorder: thinBorder,
        leftBorder: thinBorder,
        rightBorder: thinBorder,
      );
    }

    // SHEET 1: PERINGKAT PEMANEN
    s1.merge(CellIndex.indexByString('A1'), CellIndex.indexByString('J1'));
    s1.cell(CellIndex.indexByString('A1'))
      ..value = TextCellValue('RAPOR PRODUKTIVITAS & PERINGKAT PEMANEN')
      ..cellStyle = styleTitle;
    s1.setRowHeight(0, 28);

    s1.merge(CellIndex.indexByString('A2'), CellIndex.indexByString('J2'));
    s1.cell(CellIndex.indexByString('A2'))
      ..value = TextCellValue(
          'PT KENCANA AGRI - PLASMA AREA 4  |  Unit: $unitLabel  |  Periode: $periodeLabel')
      ..cellStyle = styleSubTitle;
    s1.setRowHeight(1, 20);

    final kpiHeaders = [
      'TOTAL JANJANG',
      'EST. TONASE (KG)',
      'TOTAL LUAS (HA)',
      'BRONDOLAN (KG)',
      'RATA2 JJG / HK'
    ];
    final double avgJjgHk =
        agg.grandHk > 0 ? (agg.grandJjg / agg.grandHk) : 0.0;
    final kpiVals = [
      '${NumberFormat('#,##0', 'id_ID').format(agg.grandJjg)} Jjg',
      '${NumberFormat('#,##0', 'id_ID').format(agg.grandKg.round())} Kg',
      '${agg.grandHa.toStringAsFixed(2)} Ha',
      '${agg.grandBrndl.toStringAsFixed(1)} Kg',
      '${avgJjgHk.toStringAsFixed(1)} Jjg/HK',
    ];
    for (int i = 0; i < kpiHeaders.length; i++) {
      final int cStart = i * 2;
      final int cEnd = cStart + 1;
      s1.merge(CellIndex.indexByColumnRow(columnIndex: cStart, rowIndex: 3),
          CellIndex.indexByColumnRow(columnIndex: cEnd, rowIndex: 3));
      s1.cell(CellIndex.indexByColumnRow(columnIndex: cStart, rowIndex: 3))
        ..value = TextCellValue(kpiHeaders[i])
        ..cellStyle = styleKpiLabel;

      s1.merge(CellIndex.indexByColumnRow(columnIndex: cStart, rowIndex: 4),
          CellIndex.indexByColumnRow(columnIndex: cEnd, rowIndex: 4));
      s1.cell(CellIndex.indexByColumnRow(columnIndex: cStart, rowIndex: 4))
        ..value = TextCellValue(kpiVals[i])
        ..cellStyle = styleKpiVal;
    }
    s1.setRowHeight(3, 19);
    s1.setRowHeight(4, 24);

    final h1 = [
      'RANK',
      'NAMA PEMANEN',
      'UNIT',
      'HK',
      'TOTAL JJG',
      'EST. KG',
      'LUAS (HA)',
      'BRDL (KG)',
      'JJG / HK',
      'PREDIKAT'
    ];
    for (int c = 0; c < h1.length; c++) {
      s1.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 6))
        ..value = TextCellValue(h1[c])
        ..cellStyle = styleHeader;
    }
    s1.setRowHeight(6, 24);

    for (int i = 0; i < agg.pemanenRanking.length; i++) {
      final int rIdx = 7 + i;
      final int rowNum = rIdx + 1;
      final item = agg.pemanenRanking[i];
      final bool alt = i % 2 == 1;
      final bool isTop3 = i < 3;
      final rankLabel = i == 0
          ? '#1 GOLD'
          : i == 1
              ? '#2 SILVER'
              : i == 2
                  ? '#3 BRONZE'
                  : '#${i + 1}';

      String predikat = 'STANDAR';
      if (item.avgJjgPerHk >= 90) {
        predikat = 'TOP PERFORMER';
      } else if (item.avgJjgPerHk >= 70) {
        predikat = 'DI ATAS BASIS';
      }

      s1.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rIdx))
        ..value = TextCellValue(rankLabel)
        ..cellStyle = dataStyle(
            alt: alt,
            bold: isTop3,
            bg: isTop3 ? cGoldSoft : null,
            fg: isTop3 ? cGoldText : null);
      s1.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rIdx))
        ..value = TextCellValue(item.nama)
        ..cellStyle =
            dataStyle(alt: alt, align: HorizontalAlign.Left, bold: isTop3);
      s1.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rIdx))
        ..value = TextCellValue(item.koperasi)
        ..cellStyle = dataStyle(alt: alt);
      s1.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rIdx))
        ..value = IntCellValue(item.totalHk)
        ..cellStyle = dataStyle(alt: alt);
      s1.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: rIdx))
        ..value = IntCellValue(item.totalJjg)
        ..cellStyle =
            dataStyle(alt: alt, align: HorizontalAlign.Right, bold: true);
      s1.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: rIdx))
        ..value = DoubleCellValue(double.parse(item.totalKg.toStringAsFixed(1)))
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s1.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: rIdx))
        ..value = DoubleCellValue(double.parse(item.totalHa.toStringAsFixed(2)))
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s1.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: rIdx))
        ..value =
            DoubleCellValue(double.parse(item.totalBrndl.toStringAsFixed(1)))
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s1.cell(CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: rIdx))
        ..value = FormulaCellValue('ROUND(E$rowNum/D$rowNum, 1)')
        ..cellStyle =
            dataStyle(alt: alt, align: HorizontalAlign.Right, bold: true);
      s1.cell(CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: rIdx))
        ..value = TextCellValue(predikat)
        ..cellStyle = dataStyle(
            alt: alt,
            bold: true,
            bg: item.avgJjgPerHk >= 90 ? cEmeraldSoft : null,
            fg: item.avgJjgPerHk >= 90 ? cEmeraldDark : null);
      s1.setRowHeight(rIdx, 21);
    }

    final int totIdx1 = 7 + agg.pemanenRanking.length;
    final int lastRow1 = totIdx1;
    s1.merge(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: totIdx1),
        CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: totIdx1));
    s1.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: totIdx1))
      ..value = TextCellValue('TOTAL KESELURUHAN')
      ..cellStyle = styleTotalRow(align: HorizontalAlign.Center);
    s1.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: totIdx1))
      ..value = agg.pemanenRanking.isEmpty
          ? IntCellValue(0)
          : FormulaCellValue('SUM(D8:D$lastRow1)')
      ..cellStyle = styleTotalRow(align: HorizontalAlign.Center);
    s1.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: totIdx1))
      ..value = agg.pemanenRanking.isEmpty
          ? IntCellValue(0)
          : FormulaCellValue('SUM(E8:E$lastRow1)')
      ..cellStyle = styleTotalRow();
    s1.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: totIdx1))
      ..value = agg.pemanenRanking.isEmpty
          ? DoubleCellValue(0)
          : FormulaCellValue('SUM(F8:F$lastRow1)')
      ..cellStyle = styleTotalRow();
    s1.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: totIdx1))
      ..value = agg.pemanenRanking.isEmpty
          ? DoubleCellValue(0)
          : FormulaCellValue('SUM(G8:G$lastRow1)')
      ..cellStyle = styleTotalRow();
    s1.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: totIdx1))
      ..value = agg.pemanenRanking.isEmpty
          ? DoubleCellValue(0)
          : FormulaCellValue('SUM(H8:H$lastRow1)')
      ..cellStyle = styleTotalRow();
    s1.cell(CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: totIdx1))
      ..value = agg.pemanenRanking.isEmpty
          ? DoubleCellValue(0)
          : FormulaCellValue('ROUND(E${totIdx1 + 1}/D${totIdx1 + 1}, 1)')
      ..cellStyle = styleTotalRow();
    s1.cell(CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: totIdx1))
      ..value = TextCellValue('${agg.pemanenRanking.length} Pemanen')
      ..cellStyle = styleTotalRow(align: HorizontalAlign.Center);
    s1.setRowHeight(totIdx1, 24);

    final colWidths1 = [
      11.0,
      22.0,
      12.0,
      7.0,
      12.0,
      13.0,
      11.0,
      11.0,
      11.0,
      16.0
    ];
    for (int c = 0; c < colWidths1.length; c++) {
      s1.setColumnWidth(c, colWidths1[c]);
    }
       // SHEET 2: REKAP PER BLOK
    s2.merge(CellIndex.indexByString('A1'), CellIndex.indexByString('I1'));
    s2.cell(CellIndex.indexByString('A1'))
      ..value = TextCellValue('REKAP PRODUKSI PANEN PER BLOK')
      ..cellStyle = styleTitle;
    s2.setRowHeight(0, 28);

    s2.merge(CellIndex.indexByString('A2'), CellIndex.indexByString('I2'));
    s2.cell(CellIndex.indexByString('A2'))
      ..value = TextCellValue('Unit: $unitLabel  |  Periode: $periodeLabel')
      ..cellStyle = styleSubTitle;
    s2.setRowHeight(1, 20);

    final h2 = [
      'NO',
      'KODE BLOK',
      'BJR (KG)',
      'TOTAL JJG',
      'EST. KG',
      'LUAS (HA)',
      'BRDL (KG)',
      'TOTAL HK',
      'JJG / HA'
    ];
    for (int c = 0; c < h2.length; c++) {
      s2.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 3))
        ..value = TextCellValue(h2[c])
        ..cellStyle = styleHeader;
    }
    s2.setRowHeight(3, 24);

    for (int i = 0; i < agg.blokRekap.length; i++) {
      final int rIdx = 4 + i;
      final int rowNum = rIdx + 1;
      final b = agg.blokRekap[i];
      final bool alt = i % 2 == 1;

      s2.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rIdx))
        ..value = IntCellValue(i + 1)
        ..cellStyle = dataStyle(alt: alt);
      s2.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rIdx))
        ..value = TextCellValue(b.kodeBlok)
        ..cellStyle = dataStyle(alt: alt, bold: true);
      s2.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rIdx))
        ..value = DoubleCellValue(double.parse(b.bjr.toStringAsFixed(2)))
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s2.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rIdx))
        ..value = IntCellValue(b.totalJjg)
        ..cellStyle =
            dataStyle(alt: alt, align: HorizontalAlign.Right, bold: true);
      s2.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: rIdx))
        ..value = DoubleCellValue(double.parse(b.totalKg.toStringAsFixed(1)))
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s2.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: rIdx))
        ..value = DoubleCellValue(double.parse(b.totalHa.toStringAsFixed(2)))
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s2.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: rIdx))
        ..value =
            DoubleCellValue(double.parse(b.totalBrndl.toStringAsFixed(1)))
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s2.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: rIdx))
        ..value = IntCellValue(b.totalHk)
        ..cellStyle = dataStyle(alt: alt);
      s2.cell(CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: rIdx))
        ..value =
            FormulaCellValue('IF(F$rowNum>0, ROUND(D$rowNum/F$rowNum, 1), 0)')
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s2.setRowHeight(rIdx, 21);
    }

    final int totIdx2 = 4 + agg.blokRekap.length;
    final int lastRow2 = totIdx2;
    s2.merge(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: totIdx2),
        CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: totIdx2));
    s2.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: totIdx2))
      ..value = TextCellValue('TOTAL SELURUH BLOK')
      ..cellStyle = styleTotalRow(align: HorizontalAlign.Center);
    s2.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: totIdx2))
      ..value = agg.blokRekap.isEmpty
          ? IntCellValue(0)
          : FormulaCellValue('SUM(D5:D$lastRow2)')
      ..cellStyle = styleTotalRow();
    s2.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: totIdx2))
      ..value = agg.blokRekap.isEmpty
          ? DoubleCellValue(0)
          : FormulaCellValue('SUM(E5:E$lastRow2)')
      ..cellStyle = styleTotalRow();
    s2.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: totIdx2))
      ..value = agg.blokRekap.isEmpty
          ? DoubleCellValue(0)
          : FormulaCellValue('SUM(F5:F$lastRow2)')
      ..cellStyle = styleTotalRow();
    s2.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: totIdx2))
      ..value = agg.blokRekap.isEmpty
          ? DoubleCellValue(0)
          : FormulaCellValue('SUM(G5:G$lastRow2)')
      ..cellStyle = styleTotalRow();
    s2.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: totIdx2))
      ..value = agg.blokRekap.isEmpty
          ? IntCellValue(0)
          : FormulaCellValue('SUM(H5:H$lastRow2)')
      ..cellStyle = styleTotalRow(align: HorizontalAlign.Center);
    s2.cell(CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: totIdx2))
      ..value = agg.blokRekap.isEmpty
          ? DoubleCellValue(0)
          : FormulaCellValue(
              'IF(F${totIdx2 + 1}>0, ROUND(D${totIdx2 + 1}/F${totIdx2 + 1}, 1), 0)')
      ..cellStyle = styleTotalRow();
    s2.setRowHeight(totIdx2, 24);

    final colWidths2 = [7.0, 14.0, 10.0, 12.0, 13.0, 11.0, 11.0, 10.0, 11.0];
    for (int c = 0; c < colWidths2.length; c++) {
      s2.setColumnWidth(c, colWidths2[c]);
    }
          // SHEET 3: RINCIAN HARIAN LHP
    s3.merge(CellIndex.indexByString('A1'), CellIndex.indexByString('J1'));
    s3.cell(CellIndex.indexByString('A1'))
      ..value = TextCellValue('LOG RINCIAN HARIAN LHP PANEN')
      ..cellStyle = styleTitle;
    s3.setRowHeight(0, 28);

    final h3 = [
      'TANGGAL',
      'UNIT',
      'MANDOR',
      'BLOK',
      'BJR',
      'PEMANEN',
      'JJG',
      'EST. KG',
      'HA',
      'BRDL (KG)'
    ];
    for (int c = 0; c < h3.length; c++) {
      s3.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 2))
        ..value = TextCellValue(h3[c])
        ..cellStyle = styleHeader;
    }
    s3.setRowHeight(2, 24);

    for (int i = 0; i < agg.rawRows.length; i++) {
      final int rIdx = 3 + i;
      final row = agg.rawRows[i];
      final bool alt = i % 2 == 1;

      s3.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rIdx))
        ..value = TextCellValue(row.tanggal)
        ..cellStyle = dataStyle(alt: alt);
      s3.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rIdx))
        ..value = TextCellValue(row.koperasi)
        ..cellStyle = dataStyle(alt: alt);
      s3.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rIdx))
        ..value = TextCellValue(row.mandor)
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Left);
      s3.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rIdx))
        ..value = TextCellValue(row.blok)
        ..cellStyle = dataStyle(alt: alt, bold: true);
      s3.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: rIdx))
        ..value = DoubleCellValue(row.bjr)
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s3.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: rIdx))
        ..value = TextCellValue(row.pemanen)
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Left);
      s3.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: rIdx))
        ..value = IntCellValue(row.jjg)
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s3.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: rIdx))
        ..value = DoubleCellValue(row.kg)
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s3.cell(CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: rIdx))
        ..value = DoubleCellValue(row.ha)
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s3.cell(CellIndex.indexByColumnRow(columnIndex: 9, rowIndex: rIdx))
        ..value = DoubleCellValue(row.brndl)
        ..cellStyle = dataStyle(alt: alt, align: HorizontalAlign.Right);
      s3.setRowHeight(rIdx, 20);
    }

    final colWidths3 = [12.0, 12.0, 16.0, 10.0, 8.0, 20.0, 9.0, 11.0, 9.0, 11.0];
    for (int c = 0; c < colWidths3.length; c++) {
      s3.setColumnWidth(c, colWidths3[c]);
    }

    final dir = await getTemporaryDirectory();
    final safeUnit = unitLabel.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File('${dir.path}/Rapor_Panen_${safeUnit}_$stamp.xlsx');
    final bytes = excel.save();
    if (bytes != null) {
      await file.writeAsBytes(bytes, flush: true);
    }
    return file;
  }
}

class _TempPem {
  final String nama;
  final String koperasi;
  int totalJjg = 0;
  double totalKg = 0.0;
  double totalHa = 0.0;
  double totalBrndl = 0.0;
  int totalHk = 0;
  final Set<String> blokSet = {};
  _TempPem({required this.nama, required this.koperasi});
}

class _TempBlok {
  final String kodeBlok;
  final double bjr;
  int totalJjg = 0;
  double totalKg = 0.0;
  double totalHa = 0.0;
  double totalBrndl = 0.0;
  int totalHk = 0;
  final Set<String> pemanenSet = {};
  _TempBlok({required this.kodeBlok, required this.bjr});
}
