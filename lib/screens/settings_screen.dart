import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../models/ops_models.dart';
import '../services/cloud_sync_service.dart';
import '../services/storage_service.dart';
import '../widgets/msm_cohost_lock_card.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  List<BlokMasterConfig> _blokList = [];
  List<String> _pemanenList = [];
  List<String> _mandorList = [];
  List<String> _koperasiList = [];
  List<KategoriPekerjaanConfig> _kategoriList = [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 5, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await CloudSyncService.isMasterDataUnlocked();
    await CloudSyncService.isHostMode();
    final bloks = await StorageService.getBlokMasterList();
    final pems = await StorageService.getPemanenList();
    final mands = await StorageService.getMandorList();
    final kops = await StorageService.getKoperasiList();
    final kats = await StorageService.getKategoriList();
    if (!mounted) return;
    setState(() {
      _blokList = bloks;
      _pemanenList = pems;
      _mandorList = mands;
      _koperasiList = kops;
      _kategoriList = kats;
    });
  }

  Future<void> _shareMasterJson() async {
    final map = {
      'kategori': _kategoriList.map((e) => e.toMap()).toList(),
      'koperasi': _koperasiList,
      'mandor': _mandorList,
      'blokMaster': _blokList.map((e) => e.toMap()).toList(),
      'pemanen': _pemanenList,
    };
    await Share.share(const JsonEncoder.withIndent('  ').convert(map));
  }

  Future<void> _importMasterDialog() async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import Master JSON'),
        content: TextField(
          controller: ctrl,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'Tempel teks JSON Master Data di sini...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                final map =
                    json.decode(ctrl.text.trim()) as Map<String, dynamic>;
                if (map['kategori'] != null) {
                  await StorageService.saveKategoriList(
                    List<KategoriPekerjaanConfig>.from(
                      (map['kategori'] as List).map(
                        (x) => KategoriPekerjaanConfig.fromMap(
                            Map<String, dynamic>.from(x)),
                      ),
                    ),
                  );
                }
                if (map['koperasi'] != null) {
                  await StorageService.saveKoperasiList(
                      List<String>.from(map['koperasi']));
                }
                if (map['mandor'] != null) {
                  await StorageService.saveMandorList(
                      List<String>.from(map['mandor']));
                }
                if (map['blokMaster'] != null) {
                  await StorageService.saveBlokMasterList(
                    List<BlokMasterConfig>.from(
                      (map['blokMaster'] as List).map(
                        (x) => BlokMasterConfig.fromMap(
                            Map<String, dynamic>.from(x)),
                      ),
                    ),
                  );
                }
                if (map['pemanen'] != null) {
                  await StorageService.savePemanenList(
                      List<String>.from(map['pemanen']));
                }
                await CloudSyncService.pushMasterDataToCloud();
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadAll();
              } catch (_) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        backgroundColor: Colors.red,
                        content: Text('Format JSON tidak valid!')),
                  );
                }
              }
            },
            child: const Text('Import'),
          ),
        ],
      ),
    );
  }

  Future<void> _blokDialog({int? editIndex}) async {
    final isEdit = editIndex != null;
    final kodeCtrl = TextEditingController(
        text: isEdit ? _blokList[editIndex].kodeBlok : '');
    final bjrCtrl = TextEditingController(
        text: isEdit ? _blokList[editIndex].bjr.toString() : '15.0');

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit Blok & BJR' : 'Tambah Blok & BJR'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: kodeCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Kode Blok (Misal: MSM-A01)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bjrCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'BJR (kg/jjg)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final kode = kodeCtrl.text.trim().toUpperCase();
              final bjr =
                  double.tryParse(bjrCtrl.text.trim().replaceAll(',', '.')) ??
                      0;
              if (kode.isEmpty) return;
              if (isEdit) {
                _blokList[editIndex] =
                    BlokMasterConfig(kodeBlok: kode, bjr: bjr);
              } else {
                _blokList.add(BlokMasterConfig(kodeBlok: kode, bjr: bjr));
              }
              await StorageService.saveBlokMasterList(_blokList);
              await CloudSyncService.pushMasterDataToCloud();
              if (ctx.mounted) Navigator.pop(ctx);
              setState(() {});
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _tambahTextDialog(
      String title, String hint, Future<void> Function(String) onSave) async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          decoration: InputDecoration(
            hintText: hint,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final val = ctrl.text.trim();
              if (val.isEmpty) return;
              await onSave(val);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _tambahKategoriDialog() async {
    final namaCtrl = TextEditingController();
    final satuanCtrl = TextEditingController(text: 'Ha');
    JenisTemplate selectedTemplate = JenisTemplate.values.first;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Tambah Jenis Pekerjaan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: namaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Pekerjaan (Misal: Chemis)',
                  border: OutlineInputBorder(),
                  ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bjrCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'BJR (kg/jjg)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final kode = kodeCtrl.text.trim().toUpperCase();
              final bjr =
                  double.tryParse(bjrCtrl.text.trim().replaceAll(',', '.')) ??
                      0;
              if (kode.isEmpty) return;
              if (isEdit) {
                _blokList[editIndex] =
                    BlokMasterConfig(kodeBlok: kode, bjr: bjr);
              } else {
                _blokList.add(BlokMasterConfig(kodeBlok: kode, bjr: bjr));
              }
              await StorageService.saveBlokMasterList(_blokList);
              await CloudSyncService.pushMasterDataToCloud();
              if (ctx.mounted) Navigator.pop(ctx);
              setState(() {});
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _tambahTextDialog(
      String title, String hint, Future<void> Function(String) onSave) async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          decoration: InputDecoration(
            hintText: hint,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final val = ctrl.text.trim();
              if (val.isEmpty) return;
              await onSave(val);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _tambahKategoriDialog() async {
    final namaCtrl = TextEditingController();
    final satuanCtrl = TextEditingController(text: 'Ha');
    JenisTemplate selectedTemplate = JenisTemplate.values.first;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Tambah Jenis Pekerjaan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: namaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Pekerjaan (Misal: Chemis)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: satuanCtrl,
                decoration: const InputDecoration(
                  labelText: 'Satuan Default (Ha / Kg / Pokok)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<JenisTemplate>(
                value: selectedTemplate,
                decoration: const InputDecoration(
                  labelText: 'Format Form',
                  border: OutlineInputBorder(),
                ),
                items: JenisTemplate.values
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setSt(() => selectedTemplate = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                final nama = namaCtrl.text.trim();
                if (nama.isEmpty) return;
                _kategoriList.add(
                  KategoriPekerjaanConfig(
                    id: 'kat_${DateTime.now().millisecondsSinceEpoch}',
                    nama: nama,
                    template: selectedTemplate,
                    defaultSatuan: satuanCtrl.text.trim().isEmpty
                        ? 'Ha'
                        : satuanCtrl.text.trim(),
                  ),
                );
                await StorageService.saveKategoriList(_kategoriList);
                await CloudSyncService.pushMasterDataToCloud();
                if (ctx.mounted) Navigator.pop(ctx);
                setState(() {});
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F3D2E),
        foregroundColor: Colors.white,
        title: const Text('Master Data & BJR (MSM)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'Share Master JSON',
            onPressed: _shareMasterJson,
          ),
          IconButton(
            icon: const Icon(Icons.download_rounded),
            tooltip: 'Import Master JSON',
            onPressed: _importMasterDialog,
          ),
          IconButton(
            icon: const Icon(Icons.cloud_upload_rounded),
            tooltip: 'Upload Master Data ke Cloud (MSM)',
            onPressed: () async {
              final ok = await CloudSyncService.pushMasterDataToCloud();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: ok ? const Color(0xFF15803D) : Colors.red,
                  content: Text(ok
                      ? 'Master Data & BJR berhasil di-upload ke Cloud MSM!'
                      : 'Gagal upload Master Data: ${CloudSyncService.lastSyncError}'),
                ),
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          indicatorColor: const Color(0xFFD4AF37),
          labelColor: const Color(0xFFFACC15),
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'Blok & BJR'),
            Tab(text: 'Pemanen'),
            Tab(text: 'Mandor'),
            Tab(text: 'Koperasi'),
            Tab(text: 'Pekerjaan'),
          ],
        ),
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: MsmCohostLockCard(),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: [
                // TAB 1: BLOK & BJR
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _blokDialog(),
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah Blok & Setting BJR'),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1B5E20),
                          foregroundColor: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    ..._blokList.asMap().entries.map((entry) {
                      final b = entry.value;
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.grid_on_rounded,
                              color: Color(0xFF1B5E20)),
                          title: Text('Blok ${b.kodeBlok}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle:
                              Text('BJR: ${b.bjr.toStringAsFixed(2)} kg/jjg'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit BJR',
                                icon: const Icon(Icons.edit,
                                    color: Color(0xFFD4AF37)),
                                onPressed: () =>
                                    _blokDialog(editIndex: entry.key),
                              ),
                              IconButton(
                                icon:
                                    const Icon(Icons.delete, color: Colors.red),
                                onPressed: () async {
                                  _blokList.removeAt(entry.key);
                                  await StorageService.saveBlokMasterList(
                                      _blokList);
                                  await CloudSyncService.pushMasterDataToCloud();
                                  setState(() {});
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),

                // TAB 2: PEMANEN
                _buildSimpleMasterList(
                  items: _pemanenList,
                  icon: Icons.agriculture_rounded,
                  btnLabel: 'Tambah Nama Pemanen',
                  onAdd: () => _tambahTextDialog(
                      'Tambah Pemanen', 'Contoh: Arnoldus', (val) async {
                    _pemanenList.add(val);
                    await StorageService.savePemanenList(_pemanenList);
                    await CloudSyncService.pushMasterDataToCloud();
                    setState(() {});
                  }),
                  onDelete: (idx) async {
                    _pemanenList.removeAt(idx);
                    await StorageService.savePemanenList(_pemanenList);
                    await CloudSyncService.pushMasterDataToCloud();
                    setState(() {});
                  },
                ),

                // TAB 3: MANDOR
                _buildSimpleMasterList(
                  items: _mandorList,
                  icon: Icons.person,
                  btnLabel: 'Tambah Nama Mandor',
                  onAdd: () => _tambahTextDialog(
                      'Tambah Mandor', 'Nama Mandor', (val) async {
                    _mandorList.add(val);
                    await StorageService.saveMandorList(_mandorList);
                    await CloudSyncService.pushMasterDataToCloud();
                    setState(() {});
                  }),
                  onDelete: (idx) async {
                    _mandorList.removeAt(idx);
                    await StorageService.saveMandorList(_mandorList);
                    await CloudSyncService.pushMasterDataToCloud();
                    setState(() {});
                  },
                ),

                // TAB 4: KOPERASI
                _buildSimpleMasterList(
                  items: _koperasiList,
                  icon: Icons.business,
                  btnLabel: 'Tambah Koperasi / Unit MSM',
                  onAdd: () => _tambahTextDialog(
                      'Tambah Koperasi / Unit', 'Contoh: KOP. MSM', (val) async {
                    _koperasiList.add(val);
                    await StorageService.saveKoperasiList(_koperasiList);
                    await CloudSyncService.pushMasterDataToCloud();
                    setState(() {});
                  }),
                  onDelete: (idx) async {
                    _koperasiList.removeAt(idx);
                    await StorageService.saveKoperasiList(_koperasiList);
                    await CloudSyncService.pushMasterDataToCloud();
                    setState(() {});
                  },
                ),

                // TAB 5: JENIS PEKERJAAN
                ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    ElevatedButton.icon(
                      onPressed: _tambahKategoriDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah Jenis Pekerjaan Baru'),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1B5E20),
                          foregroundColor: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    ..._kategoriList.asMap().entries.map((entry) {
                      final k = entry.value;
                      return Card(
                        child: ListTile(
                          title: Text(k.nama,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(
                              'Format: ${k.template.name} • Satuan: ${k.defaultSatuan}'),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () async {
                              _kategoriList.removeAt(entry.key);
                              await StorageService.saveKategoriList(
                                  _kategoriList);
                              await CloudSyncService.pushMasterDataToCloud();
                              setState(() {});
                            },
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleMasterList({
    required List<String> items,
    required IconData icon,
    required String btnLabel,
    required VoidCallback onAdd,
    required Function(int) onDelete,
  }) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        ElevatedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: Text(btnLabel),
          style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1B5E20),
              foregroundColor: Colors.white),
        ),
        const SizedBox(height: 12),
        ...items.asMap().entries.map((entry) => Card(
              child: ListTile(
                leading: Icon(icon, color: const Color(0xFF1B5E20)),
                title: Text(entry.value,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => onDelete(entry.key),
                ),
              ),
            )),
      ],
    );
  }
 }
