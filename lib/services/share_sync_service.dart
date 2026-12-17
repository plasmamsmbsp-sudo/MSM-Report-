import 'dart:convert';
import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/ops_models.dart';
import 'storage_service.dart';

class ShareSyncService {
  /// 1. Share 1 Laporan sebagai Kode Teks WhatsApp (praktis untuk 1 laporan cepat)
  static Future<void> shareSingleAsText(RealisasiLaporan lap) async {
    final payload = {
      'app': 'REALISASI_KENCANA',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'items': [lap.toMap()],
    };
    final code = 'KENCANA_LAPORAN:${json.encode(payload)}';
    await Share.share(code);
  }

  /// 2. Share 1 atau Banyak Laporan sebagai File .JSON via WhatsApp (anti terpotong)
  static Future<void> shareLaporanAsFile(List<RealisasiLaporan> list) async {
    if (list.isEmpty) return;
    final payload = {
      'app': 'REALISASI_KENCANA',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'items': list.map((e) => e.toMap()).toList(),
    };

    final dir = await getTemporaryDirectory();
    final tgl = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final fileName = list.length == 1
        ? 'Realisasi_${list.first.namaAktivitas.replaceAll(' ', '_')}_$tgl.json'
        : 'Backup_Realisasi_Kencana_${list.length}Data_$tgl.json';

    final file = File('${dir.path}/$fileName');
    await file.writeAsString(json.encode(payload));

    await Share.shareXFiles(
      [XFile(file.path)],
      text:
          'Data Realisasi Harian PT Kencana Agri (${list.length} laporan). Buka file ini atau salin isinya untuk Import di aplikasi Realisasi Harian.',
    );
  }

  /// 3. Import dari Teks WA atau Isi File JSON
  static Future<int> importFromRawContent(String rawContent) async {
    try {
      String clean = rawContent.trim();
      final prefixIdx = clean.indexOf('KENCANA_LAPORAN:');
      if (prefixIdx >= 0) {
        clean = clean.substring(prefixIdx).replaceFirst('KENCANA_LAPORAN:', '').trim();
      } else {
        final jsonStart = clean.indexOf('{');
        if (jsonStart > 0) {
          clean = clean.substring(jsonStart);
        }
      }

      final map = json.decode(clean) as Map<String, dynamic>;
      final rawItems = map['items'] as List?;
      if (rawItems == null) return -1;

      int count = 0;
      for (final item in rawItems) {
        final lap = RealisasiLaporan.fromMap(
            Map<String, dynamic>.from(item as Map));
        await StorageService.saveLaporan(lap);
        count++;
      }
      return count;
    } catch (_) {
      return -1;
    }
  }
}
