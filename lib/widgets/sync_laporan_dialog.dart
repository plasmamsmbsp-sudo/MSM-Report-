import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/ops_models.dart';
import '../services/cloud_sync_service.dart';
import '../services/storage_service.dart';

class SyncLaporanDialog {
  static Future<void> showShareOptions(
    BuildContext context, {
    required List<RealisasiLaporan> targetList,
    String title = 'Share Backup Data Realisasi',
  }) async {
    if (targetList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada data laporan untuk dibagikan')),
      );
      return;
    }

    final jsonPayload = json.encode({
      'type': 'kencana_ops_laporan_backup',
      'exportedAt': DateTime.now().toIso8601String(),
      'count': targetList.length,
      'laporan': targetList.map((e) => e.toMap()).toList(),
    });

    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Color(0xFF1B5E20))),
              const SizedBox(height: 6),
              Text('Total ${targetList.length} laporan siap dibagikan.',
                  style: const TextStyle(fontSize: 12, color: Colors.black54)),
              const Divider(height: 20),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFDCFCE7),
                  child: Icon(Icons.insert_drive_file, color: Color(0xFF166534)),
                ),
                title: const Text('Kirim File .JSON via WhatsApp'),
                subtitle: const Text('Bisa langsung diimpor dari galeri/dokumen WA'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final dir = await getTemporaryDirectory();
                  final stamp = DateTime.now().millisecondsSinceEpoch;
                  final file =
                      File('${dir.path}/backup_realisasi_kencana_$stamp.json');
                  await file.writeAsString(jsonPayload);
                  await Share.shareXFiles(
                    [XFile(file.path)],
                    text:
                        'Backup Data Realisasi Kencana (${targetList.length} laporan)',
                  );
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFFEF9C3),
                  child: Icon(Icons.copy_all, color: Color(0xFF854D0E)),
                ),
                title: const Text('Salin Teks Kode JSON'),
                subtitle: const Text('Untuk tempel manual jika diperlukan'),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: jsonPayload));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Kode JSON disalin ke clipboard!')),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> showImportDialog(
    BuildContext context, {
    required VoidCallback onImported,
  }) async {
    final ctrl = TextEditingController();
    bool isProcessing = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) {
          Future<void> prosesRawJson(String raw) async {
            final clean = raw.trim();
            if (clean.isEmpty) return;
            setStateDialog(() => isProcessing = true);

            try {
              final decoded = json.decode(clean);

              // 1. Cek jika format adalah Master Data & BJR
              if (decoded is Map<String, dynamic> &&
                  (decoded.containsKey('blokMaster') ||
                      decoded.containsKey('koperasi') ||
                      decoded.containsKey('pemanen')) &&
                  !decoded.containsKey('laporan')) {
                final ok = await StorageService.importMasterJson(clean);
                setStateDialog(() => isProcessing = false);
                if (ok) {
                  if (ctx.mounted) Navigator.pop(ctx);
                  onImported();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: Color(0xFF15803D),
                        content:
                            Text('Berhasil impor file JSON Master Data & BJR!'),
                      ),
                    );
                  }
                  return;
                }
              }

              // 2. Format Backup Laporan Realisasi (Map dengan key 'laporan' atau langsung List)
              List rawList = [];
              if (decoded is Map<String, dynamic> &&
                  decoded['laporan'] is List) {
                rawList = decoded['laporan'] as List;
              } else if (decoded is List) {
                rawList = decoded;
              } else if (decoded is Map<String, dynamic> &&
                  decoded.containsKey('id') &&
                  decoded.containsKey('namaAktivitas')) {
                rawList = [decoded];
              }

              if (rawList.isEmpty) {
                throw Exception('Format JSON tidak dikenali');
              }

              final currentList = await StorageService.getLaporanList();
              final Map<String, RealisasiLaporan> merged = {
                for (final item in currentList) item.id: item
              };

              int importedCount = 0;
              for (final itemMap in rawList) {
                if (itemMap is Map) {
                  final lap = RealisasiLaporan.fromMap(
                      Map<String, dynamic>.from(itemMap));
                  merged[lap.id] = lap;
                  importedCount++;
                  CloudSyncService.pushLaporanToCloud(lap);
                }
              }

              final sorted = merged.values.toList()
                ..sort((a, b) => b.tanggal.compareTo(a.tanggal));
              await StorageService.replaceAllLaporan(sorted);

              setStateDialog(() => isProcessing = false);
              if (ctx.mounted) Navigator.pop(ctx);
              onImported();

              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: const Color(0xFF15803D),
                    content: Text(
                        'Berhasil mengimpor $importedCount laporan dari file JSON!'),
                  ),
                );
              }
            } catch (_) {
              setStateDialog(() => isProcessing = false);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: Colors.red,
                    content: Text(
                        'File / teks JSON tidak valid atau rusak. Pastikan file .json benar.'),
                  ),
                );
              }
            }
          }

          return AlertDialog(
            title: const Text('Import Backup File JSON'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B5E20),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: isProcessing
                        ? null
                        : () async {
                            final result = await FilePicker.platform.pickFiles(
                              type: FileType.custom,
                              allowedExtensions: ['json', 'txt'],
                            );
                            if (result != null &&
                                result.files.single.path != null) {
                              final file = File(result.files.single.path!);
                              final content = await file.readAsString();
                              await prosesRawJson(content);
                            }
                          },
                    icon: const Icon(Icons.folder_open_rounded),
                    label: const Text(
                      'Pilih File (.json) dari HP / WA',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('ATAU TEMPEL TEKS JSON',
                            style:
                                TextStyle(fontSize: 10, color: Colors.black54)),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: ctrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'Tempel teks kode JSON di sini...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  if (isProcessing) ...[
                    const SizedBox(height: 12),
                    const Center(child: CircularProgressIndicator()),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isProcessing ? null : () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              OutlinedButton(
                onPressed: isProcessing
                    ? null
                    : () async {
                        final clip = await Clipboard.getData('text/plain');
                        if (clip?.text != null) {
                          ctrl.text = clip!.text!;
                        }
                      },
                child: const Text('Tempel'),
              ),
              ElevatedButton(
                onPressed:
                    isProcessing ? null : () => prosesRawJson(ctrl.text),
                child: const Text('Import Teks'),
              ),
            ],
          );
        },
      ),
    );
  }
}
