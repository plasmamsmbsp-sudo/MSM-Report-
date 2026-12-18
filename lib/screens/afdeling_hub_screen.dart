import 'package:flutter/material.dart';
import '../services/afdeling_lock_service.dart';
import '../services/afdeling_registry_service.dart';
import '../services/cloud_sync_service.dart';
import '../services/host_bsp_lock_service.dart';
import 'home_screen.dart';

class AfdelingHubScreen extends StatefulWidget {
  const AfdelingHubScreen({super.key});

  @override
  State<AfdelingHubScreen> createState() => _AfdelingHubScreenState();
}

class _AfdelingHubScreenState extends State<AfdelingHubScreen> {
  static const Color _darkGreen = Color(0xFF14452F);
  static const Color _gold = Color(0xFFD4AF37);

  List<AfdelingProfile> _profiles = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    await HostBspLockService.ensureInitialized();
    await AfdelingLockService.ensureDefaults();
    final list = await AfdelingRegistryService.getProfiles();
    if (!mounted) return;
    setState(() {
      _profiles = list;
      _loading = false;
    });
  }

  Future<void> _openAfdeling(AfdelingProfile profile) async {
    if (profile.isProtectedByHostPin) {
      final hidden = await HostBspLockService.isBspHidden();
      final unlocked = await AfdelingLockService.isUnlocked(AfdelingCode.bsp);
      if (hidden || !unlocked) {
        final ok = await _promptHostPin();
        if (!ok) return;
      }
    }

    await AfdelingRegistryService.setActiveAfdelingId(profile.id);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          afdelingId: profile.id,
          afdelingNama: profile.nama,
        ),
      ),
    );
    _load();
  }

  Future<bool> _promptHostPin() async {
    final ctrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buka Akses Plasma BSP'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 4,
          decoration: const InputDecoration(
            labelText: 'PIN Host Utama',
            hintText: 'Contoh: 9901',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final ok = await CloudSyncService.verifyAndEnableHost(ctrl.text);
              if (ctx.mounted) Navigator.pop(ctx, ok);
            },
            child: const Text('Buka'),
          ),
        ],
      ),
    );
    if (result != true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN Host salah atau dibatalkan')),
      );
    }
    return result == true;
  }

  Future<void> _showAddAfdelingDialog() async {
    final namaCtrl = TextEditingController();
    final kodeCtrl = TextEditingController();
    final estateCtrl = TextEditingController(text: 'PT.STN');
    final kopCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Afdeling Baru'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: namaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Afdeling',
                  hintText: 'Misal: Plasma Kencana 3',
                ),
              ),
              TextField(
                controller: kodeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Kode Singkat',
                  hintText: 'Misal: PK3',
                ),
              ),
              TextField(
                controller: estateCtrl,
                decoration: const InputDecoration(labelText: 'Estate'),
              ),
              TextField(
                controller: kopCtrl,
                decoration: const InputDecoration(
                  labelText: 'Koperasi Default (opsional)',
                  hintText: 'Misal: KOP. PK3',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (namaCtrl.text.trim().isEmpty) return;
              await AfdelingRegistryService.addAfdeling(
                nama: namaCtrl.text,
                kode: kodeCtrl.text,
                estate: estateCtrl.text,
                koperasiDefault: kopCtrl.text,
              );
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _darkGreen,
        foregroundColor: Colors.white,
        title: const Text('Menu Utama Afdeling'),
        actions: [
          IconButton(
            onPressed: _showAddAfdelingDialog,
            icon: const Icon(Icons.add_business),
            tooltip: 'Tambah Afdeling',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _profiles.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                if (index == _profiles.length) {
                  return OutlinedButton.icon(
                    onPressed: _showAddAfdelingDialog,
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah Afdeling Lain'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  );
                }
                final p = _profiles[index];
                return Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: p.id == 'msm' ? _gold : Colors.black12,
                    ),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: _darkGreen,
                      foregroundColor: _gold,
                      child: Text(p.kode.characters.take(3).toString()),
                    ),
                    title: Text(
                      p.nama,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${p.estate} • ${p.koperasiDefault.isEmpty ? 'KOP. ${p.kode}' : p.koperasiDefault}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (p.isProtectedByHostPin)
                          const Padding(
                            padding: EdgeInsets.only(right: 8),
                            child: Icon(Icons.lock_outline, color: Colors.orange),
                          ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    onTap: () => _openAfdeling(p),
                  ),
                );
              },
            ),
    );
  }
}
