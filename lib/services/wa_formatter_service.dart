import 'package:intl/intl.dart';
import '../models/ops_models.dart';

class WaFormatterService {
  static String fmtNum(double val, {int maxDec = 2}) {
    if (val == val.roundToDouble()) {
      return NumberFormat('#,##0', 'id_ID').format(val.round());
    }
    final fixed = double.parse(val.toStringAsFixed(maxDec));
    if (fixed == fixed.roundToDouble()) {
      return NumberFormat('#,##0', 'id_ID').format(fixed.round());
    }
    return NumberFormat('#,##0.##', 'id_ID').format(fixed);
  }

  static String generateWhatsAppText(RealisasiLaporan data) {
    switch (data.jenisTemplate) {
      case JenisTemplate.panenDual:
        return _formatPanenDual(data);
      case JenisTemplate.singleTarget:
        return _formatSingleTarget(data);
      case JenisTemplate.multiSubTarget:
        return _formatMultiSubTarget(data);
      case JenisTemplate.lhpPanen:
        return _formatLhpPanen(data);
      case JenisTemplate.restanPanen:
        return _formatRestanPanen(data);
      case JenisTemplate.lhpRestanGabungan:
        return _formatLhpRestanGabungan(data);
    }
  }

  // FORMAT 1: LHP HARIAN PER BLOK & PEMANEN
  static String _formatLhpPanen(RealisasiLaporan data) {
    final tgl = DateFormat('dd/MM/yyyy').format(data.tanggal);
    final sb = StringBuffer();
    sb.writeln('*LAPORAN HARIAN PANEN (LHP)*');
    sb.writeln('Tgl : $tgl');
    sb.writeln('Unit: ${data.koperasi}');
    if (data.mandor.isNotEmpty) {
      sb.writeln('Mandor: ${data.mandor}');
    }

    int grandJjg = 0;
    double grandHa = 0;
    double grandBrndl = 0;
    int grandHk = 0;

    for (final b in data.blokLhpList) {
      sb.writeln('');
      sb.writeln(
          '*BLOK ${b.kodeBlok}*${b.isScoutHarvesting ? ' _(Scout harvesting)_' : ''}');
      for (int i = 0; i < b.pemanenList.length; i++) {
        final p = b.pemanenList[i];
        sb.writeln(
            '${i + 1}. ${p.nama} = ${p.jjg} jjg | ${fmtNum(p.ha)} ha | brndl ${fmtNum(p.brndl)} kg');
      }
      sb.writeln(
          'Sub Total: ${b.totalJjg} jjg | ${fmtNum(b.totalHa)} ha | brndl ${fmtNum(b.totalBrndl)} kg | HK ${b.totalHk}');
      grandJjg += b.totalJjg;
      grandHa += b.totalHa;
      grandBrndl += b.totalBrndl;
      grandHk += b.totalHk;
    }

    sb.writeln('');
    sb.writeln('====================');
    sb.writeln('*TOTAL PANEN  : $grandJjg jjg*');
    sb.writeln('*TOTAL LUAS   : ${fmtNum(grandHa)} ha*');
    sb.writeln('*TOTAL BRNDL  : ${fmtNum(grandBrndl)} kg*');
    sb.writeln('*TOTAL HK     : $grandHk HK*');
    if (data.catatan.isNotEmpty) {
      sb.writeln('Catatan: ${data.catatan}');
    }
    return sb.toString().trim();
  }

  // FORMAT 2: RESTAN & PANEN (FORMAT LAMA)
  static String _formatRestanPanen(RealisasiLaporan data) {
    final r = data.restanData ?? RestanData();
    final hari = DateFormat('EEEE', 'id_ID').format(data.tanggal);
    final hariCap = hari[0].toUpperCase() + hari.substring(1);
    final tgl = DateFormat('dd-MM-yyyy').format(data.tanggal);
    final kopClean = data.koperasi
        .replaceAll('KOP.', '')
        .replaceAll('KOP', '')
        .trim();

    final sb = StringBuffer();
    sb.writeln('Restan dan panen');
    sb.writeln('Hari / tgl : $hariCap, $tgl');
    sb.writeln('Kop : $kopClean');
    sb.writeln('');
    sb.writeln(
        'Restan kmrn : ${r.restanKmrnJjg} jjg (${fmtNum(r.restanKmrnKg)} kg)');
    sb.writeln('Panen Hi : ${r.panenHiJjg} jjg (${fmtNum(r.panenHiKg)} kg)');
    sb.writeln(
        'Kirim Hi : ${r.totalKirimJjg} jjg (${fmtNum(r.totalKirimKg)} kg)${r.totalKirimBrndlKg > 0 ? ' | Brdl ${fmtNum(r.totalKirimBrndlKg)} kg' : ''}');
    sb.writeln('Restan Hi : ${r.restanHiJjg} jjg (${fmtNum(r.restanHiKg)} kg)');
    sb.writeln('Brondol : ${fmtNum(r.brondolKg)} kg');

    if (r.kirimList.isNotEmpty) {
      sb.writeln('');
      sb.writeln('√ Kirim Hi');
      for (final k in r.kirimList) {
        final brdlInfo =
            k.brndlKg > 0 ? ' | Brdl ${fmtNum(k.brndlKg)} kg' : '';
        sb.writeln(
            '${k.blok.padRight(9)}= ${k.jjg} jjg (${fmtNum(k.kg)} kg)$brdlInfo');
      }
    }

    sb.writeln('');
    sb.writeln('√ Blok restan');
    if (r.blokRestanList.isEmpty) {
      sb.writeln('- Nihil (0 jjg)');
    } else {
      for (final b in r.blokRestanList) {
        final brdlInfo =
            b.brndlKg > 0 ? ' | Brdl ${fmtNum(b.brndlKg)} kg' : '';
        sb.writeln(
            '${b.blok.padRight(9)}= ${b.jjg} jjg (${fmtNum(b.kg)} kg)$brdlInfo');
      }
    }

    sb.writeln('');
    sb.writeln('√ Restan terminal = ${r.totalTerminalJjg} jjg');
    for (final t in r.terminalRestanList) {
      final brdlInfo =
          t.brndlKg > 0 ? ' | Brdl ${fmtNum(t.brndlKg)} kg' : '';
      sb.writeln(
          '${t.blok.padRight(9)}= ${t.jjg} jjg${t.kg > 0 ? ' (${fmtNum(t.kg)} kg)' : ''}$brdlInfo');
    }

    if (data.catatan.isNotEmpty) {
      sb.writeln('');
      sb.writeln('Catatan: ${data.catatan}');
    }
    return sb.toString().trim();
  }
    // FORMAT 3: LHP & RESTAN GABUNGAN (RINCIAN JJG, KG & BRDL PER BLOK + TOTAL)
  static String _formatLhpRestanGabungan(RealisasiLaporan data) {
    final r = data.restanData ?? RestanData();
    final hari = DateFormat('EEEE', 'id_ID').format(data.tanggal);
    final hariCap = hari[0].toUpperCase() + hari.substring(1);
    final tgl = DateFormat('dd-MM-yyyy').format(data.tanggal);
    final kopClean = data.koperasi
        .replaceAll('KOP.', '')
        .replaceAll('KOP', '')
        .trim();

    final sb = StringBuffer();
    sb.writeln('*LHP & RESTAN HARIAN*');
    sb.writeln('Hari/Tgl : $hariCap, $tgl');
    sb.writeln('Kop      : $kopClean');
    sb.writeln('==============================');

    // 1. RINCIAN PANEN HI PER BLOK
    sb.writeln('*1. PANEN HARI INI (LHP)*');
    if (r.panenPerBlokList.isEmpty) {
      sb.writeln('• Nihil (0 jjg / 0 kg)');
    } else {
      for (int i = 0; i < r.panenPerBlokList.length; i++) {
        final p = r.panenPerBlokList[i];
        final padBlok = '${i + 1}. ${p.blok}'.padRight(12);
        final brdlInfo =
            p.brndlKg > 0 ? ' | Brdl ${fmtNum(p.brndlKg)} kg' : '';
        sb.writeln('  $padBlok= ${p.jjg} jjg (${fmtNum(p.kg)} kg)$brdlInfo');
      }
    }
    sb.writeln(
        'Total Panen HI : *${r.panenHiJjg} jjg (${fmtNum(r.panenHiKg)} kg)*');
    sb.writeln('Brondolan      : *${fmtNum(r.brondolKg)} kg*');
    sb.writeln('------------------------------');

    // 2. RINCIAN KIRIM HI PER BLOK
    sb.writeln('*2. KIRIM PKS HARI INI*');
    if (r.kirimList.isEmpty) {
      sb.writeln('• Nihil (0 jjg / 0 kg)');
    } else {
      for (int i = 0; i < r.kirimList.length; i++) {
        final k = r.kirimList[i];
        final padBlok = '${i + 1}. ${k.blok}'.padRight(12);
        final brdlInfo =
            k.brndlKg > 0 ? ' | Brdl ${fmtNum(k.brndlKg)} kg' : '';
        sb.writeln('  $padBlok= ${k.jjg} jjg (${fmtNum(k.kg)} kg)$brdlInfo');
      }
    }
    sb.writeln(
        'Total Kirim HI : *${r.totalKirimJjg} jjg (${fmtNum(r.totalKirimKg)} kg)*');
    if (r.totalKirimBrndlKg > 0) {
      sb.writeln('Kirim Brdl HI  : *${fmtNum(r.totalKirimBrndlKg)} kg*');
    }
    sb.writeln('------------------------------');

    // 3. RINCIAN RESTAN BLOK (TPH)
    sb.writeln('*3. RESTAN BLOK (TPH)*');
    if (r.blokRestanList.isEmpty) {
      sb.writeln('• Nihil (0 jjg / 0 kg)');
    } else {
      for (int i = 0; i < r.blokRestanList.length; i++) {
        final b = r.blokRestanList[i];
        final padBlok = '${i + 1}. ${b.blok}'.padRight(12);
        final brdlInfo =
            b.brndlKg > 0 ? ' | Brdl ${fmtNum(b.brndlKg)} kg' : '';
        sb.writeln('  $padBlok= ${b.jjg} jjg (${fmtNum(b.kg)} kg)$brdlInfo');
      }
    }
    sb.writeln(
        'Total Restan Blok : *${r.totalBlokRestanJjg} jjg (${fmtNum(r.totalBlokRestanKg)} kg)*');
    sb.writeln('------------------------------');

    // 4. RINCIAN RESTAN TERMINAL
    sb.writeln('*4. RESTAN TERMINAL*');
    if (r.terminalRestanList.isEmpty) {
      sb.writeln('• Nihil (0 jjg / 0 kg)');
    } else {
      for (int i = 0; i < r.terminalRestanList.length; i++) {
        final t = r.terminalRestanList[i];
        final padBlok = '${i + 1}. ${t.blok}'.padRight(12);
        final brdlInfo =
            t.brndlKg > 0 ? ' | Brdl ${fmtNum(t.brndlKg)} kg' : '';
        sb.writeln('  $padBlok= ${t.jjg} jjg (${fmtNum(t.kg)} kg)$brdlInfo');
      }
    }
    sb.writeln(
        'Total Terminal    : *${r.totalTerminalJjg} jjg (${fmtNum(r.totalTerminalKg)} kg)*');
    sb.writeln('==============================');

    // 5. GRAND TOTAL KESELURUHAN
    sb.writeln(
        'Restan Kemarin : ${r.restanKmrnJjg} jjg (${fmtNum(r.restanKmrnKg)} kg)');
    sb.writeln(
        '*TOTAL RESTAN HI : ${r.restanHiJjg} jjg (${fmtNum(r.restanHiKg)} kg)*');

    if (data.catatan.isNotEmpty) {
      sb.writeln('\nCatatan: ${data.catatan}');
    }
    return sb.toString().trim();
  }

  // FORMAT 4: TARGET DUAL (HA & TONASE PANEN)
  static String _formatPanenDual(RealisasiLaporan data) {
    final tgl = DateFormat('dd/MM/yyyy').format(data.tanggal);
    final sb = StringBuffer();
    sb.writeln('*REALISASI ${data.namaAktivitas.toUpperCase()}*');
    sb.writeln('Tgl : $tgl');
    sb.writeln('Unit: ${data.koperasi} | Mandor: ${data.mandor}');

    for (final s in data.items) {
      sb.writeln('');
      sb.writeln('*${s.subJudul.toUpperCase()} (${s.periodeLabel})*');
      sb.writeln('• Target Bln  : ${fmtNum(s.targetBulan)} ${s.satuan}');
      sb.writeln('• Target/Hari : ${fmtNum(s.targetPerHari)} ${s.satuan}');
      sb.writeln('• Target SHI  : ${fmtNum(s.targetShi)} ${s.satuan}');
      sb.writeln('• Actual HI   : ${fmtNum(s.actualHi)} ${s.satuan}');
      sb.writeln('• Actual SHI  : ${fmtNum(s.actualShi)} ${s.satuan}');
      sb.writeln('• Achievement : *${fmtNum(s.achievement, maxDec: 1)}%*');
      sb.writeln('• Sisa Target : ${fmtNum(s.sisaTarget)} ${s.satuan}');
      sb.writeln(
          '• Tgt Act/Hari: ${fmtNum(s.targetActualPerHari)} ${s.satuan}/HK (${fmtNum(s.sisaHari)} HK)');
      if (s.satuan.toLowerCase() == 'ton' && (s.bjr ?? 0) > 0) {
        sb.writeln(
            '• BJR: ${fmtNum(s.bjr!)} | Jjg HI: ${s.jjgHi ?? 0} | Jjg SHI: ${s.jjgShi ?? 0}');
      }
    }
    if (data.catatan.isNotEmpty) {
      sb.writeln('\nCatatan: ${data.catatan}');
    }
    return sb.toString().trim();
  }

  // FORMAT 5: SINGLE TARGET (PUPUK / CHEMIS / MANUAL)
  static String _formatSingleTarget(RealisasiLaporan data) {
    final tgl = DateFormat('dd/MM/yyyy').format(data.tanggal);
    final sb = StringBuffer();
    sb.writeln('*REALISASI ${data.namaAktivitas.toUpperCase()}*');
    sb.writeln('Tgl : $tgl');
    sb.writeln('Unit: ${data.koperasi} | Mandor: ${data.mandor}');

    if (data.items.isNotEmpty) {
      final s = data.items.first;
      sb.writeln('');
      sb.writeln('• Periode     : ${s.periodeLabel} ${s.ketHari}'.trim());
      sb.writeln('• Target Bln  : ${fmtNum(s.targetBulan)} ${s.satuan}');
      sb.writeln('• Target/Hari : ${fmtNum(s.targetPerHari)} ${s.satuan}');
      sb.writeln('• Target SHI  : ${fmtNum(s.targetShi)} ${s.satuan}');
      sb.writeln('• Actual HI   : ${fmtNum(s.actualHi)} ${s.satuan}');
      sb.writeln('• Actual SHI  : ${fmtNum(s.actualShi)} ${s.satuan}');
      sb.writeln('• Achievement : *${fmtNum(s.achievement, maxDec: 1)}%*');
      sb.writeln('• Sisa Target : ${fmtNum(s.sisaTarget)} ${s.satuan}');
      sb.writeln(
          '• Tgt Act/Hari: ${fmtNum(s.targetActualPerHari)} ${s.satuan}/HK');
    }
    if (data.catatan.isNotEmpty) {
      sb.writeln('\nCatatan: ${data.catatan}');
    }
    return sb.toString().trim();
  }

  // FORMAT 6: MULTI SUB TARGET
  static String _formatMultiSubTarget(RealisasiLaporan data) {
    final tgl = DateFormat('dd/MM/yyyy').format(data.tanggal);
    final sb = StringBuffer();
    sb.writeln('*REALISASI ${data.namaAktivitas.toUpperCase()}*');
    sb.writeln('Tgl : $tgl');
    sb.writeln('Unit: ${data.koperasi} | Mandor: ${data.mandor}');

    for (final s in data.items) {
      sb.writeln('');
      sb.writeln('*${s.subJudul}*');
      sb.writeln('• Target Bln  : ${fmtNum(s.targetBulan)} ${s.satuan}');
      sb.writeln('• Target SHI  : ${fmtNum(s.targetShi)} ${s.satuan}');
      sb.writeln('• Actual HI   : ${fmtNum(s.actualHi)} ${s.satuan}');
      sb.writeln('• Actual SHI  : ${fmtNum(s.actualShi)} ${s.satuan}');
      sb.writeln('• Achievement : *${fmtNum(s.achievement, maxDec: 1)}%*');
      sb.writeln('• Sisa Target : ${fmtNum(s.sisaTarget)} ${s.satuan}');
    }
    if (data.catatan.isNotEmpty) {
      sb.writeln('\nCatatan: ${data.catatan}');
    }
    return sb.toString().trim();
  }
}
