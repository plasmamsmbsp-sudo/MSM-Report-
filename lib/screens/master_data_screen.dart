import 'package:flutter/material.dart';
import '../models/ops_models.dart';
import '../services/afdeling_lock_service.dart';
import '../services/host_bsp_lock_service.dart';
import '../services/master_data_afdeling_guard.dart';
import '../services/storage_service.dart';
import '../widgets/master_tab_guard_wrapper.dart';

class MasterDataScreen extends StatefulWidget {
  const MasterDataScreen({super.key});

  @override
  State<MasterDataScreen> createState() => _MasterDataScreenState();
}

class _MasterDataScreenState extends State<MasterDataScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  bool _loading = true;
  MasterDataAfdelingGuard _guard = const MasterDataAfdelingGuard(
    msmUnlocked: true,
    bspUnlocked: false,
  );

  List<BlokMasterConfig> _blokList = [];
  List<String> _pemanenList = [];
  List<String> _mandorList = [];
  List<String> _koperasiList = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final guard = await MasterDataAfdelingGuard.load();
      final rawBlok = await StorageService.getBlokMasterList();
      final rawPemanen = await StorageService.getPemanenList();
      final rawMandor = await StorageService.getMandorList();
      final rawKoperasi = await StorageService.getKoperasiList();

      if (!mounted) return;
      setState(() {
        _guard = guard;
        _blokList = guard.filter(rawBlok, (b) => b.kodeBlok);
        _pemanenList = guard.filter(rawPemanen, (p) => p);
        _mandorList = guard.filter(rawMandor, (m) => m);
        _koperasiList = guard.filter(rawKoperasi, (k) => k);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showSnack('Gagal memuat master data: $e', isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError ? Colors.red : const Color(0xFF0F3D2E),
        content: Text(msg),
      ),
    );
  }

  Future<void> _showAddBlokDialog() async {
    final kodeCtrl = TextEditingController();
    final bjrCtrl = TextEditingController(text: '9.0');
    AfdelingCode target =
        _guard.bspUnlocked ? AfdelingCode.bsp : AfdelingCode.msm;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Tambah Blok & Setting BJR'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: kodeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Kode Blok (contoh: A01 / BSP-B02)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bjrCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'BJR (kg)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<AfdelingCode>(
                value: target,
                decoration: const InputDecoration(
                  labelText: 'Afdeling',
                  border: OutlineInputBorder(),
                ),
                items: AfdelingCode.values
                    .map(
                      (a) => DropdownMenuItem(value: a, child: Text(a.label)),
                    )
                    .toList(),
                onChanged: (v) => setLocal(() => target = v ?? target),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    final kode = kodeCtrl.text.trim();
    final bjr = double.tryParse(bjrCtrl.text.replaceAll(',', '.')) ?? 9.0;
    kodeCtrl.dispose();
    bjrCtrl.dispose();
    if (ok != true || kode.isEmpty || !mounted) return;

    final err = _guard.validateNewEntry(
      namaOrKode: kode,
      targetAfdeling: target,
    );
    if (err != null) {
      _showSnack(err, isError: true);
      return;
    }

    try {
      final current = await StorageService.getBlokMasterList();
      final updated = [
        ...current,
        BlokMasterConfig(kodeBlok: kode, bjr: bjr),
      ];
      await StorageService.saveBlokMasterList(updated);
      await _loadAll();
      _showSnack('Blok $kode tersimpan.');
    } catch (e) {
      _showSnack('$e', isError: true);
    }
  }

  Future<void> _showAddStringDialog({
    required String title,
    required String label,
    required Future<List<String>> Function() getter,
    required Future<void> Function(List<String>) saver,
  }) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    final val = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || val.isEmpty || !mounted) return;

    final isBsp = HostBspLockService.containsBspLabel(val);
    final err = _guard.validateNewEntry(
      namaOrKode: val,
      targetAfdeling: isBsp ? AfdelingCode.bsp : AfdelingCode.msm,
    );
    if (err != null) {
      _showSnack(err, isError: true);
      return;
    }

    try {
      final current = await getter();
      if (!current.contains(val)) {
        await saver([...current, val]);
      }
      await _loadAll();
      _showSnack('$val tersimpan.');
    } catch (e) {
      _showSnack('$e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeAfdeling =
        _guard.bspUnlocked ? AfdelingCode.bsp : AfdelingCode.msm;
    final activeUnlocked =
        _guard.bspUnlocked ? _guard.bspUnlocked : _guard.msmUnlocked;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F3D2E),
        foregroundColor: const Color(0xFFD4AF37),
        title: const Text('Master Data & BJR'),
        actions: [
          IconButton(
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFD4AF37),
          labelColor: const Color(0xFFD4AF37),
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'Blok & BJR'),
            Tab(text: 'Pemanen'),
            Tab(text: 'Mandor'),
            Tab(text: 'Koperasi'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                MasterTabGuardWrapper(
                  tabTitle: 'Blok & BJR',
                  activeAfdeling: activeAfdeling,
                  isUnlocked: activeUnlocked,
                  visibleCount: _blokList.length,
                  onAccessChanged: _loadAll,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0F3D2E),
                              foregroundColor: const Color(0xFFD4AF37),
                            ),
                            onPressed: _showAddBlokDialog,
                            icon: const Icon(Icons.add),
                            label: const Text('Tambah Blok & Setting BJR'),
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: _blokList.length,
                          itemBuilder: (_, i) {
                            final b = _blokList[i];
                            return ListTile(
                              title: Text(b.kodeBlok),
                              subtitle: Text('BJR: ${b.bjr} kg'),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                MasterTabGuardWrapper(
                  tabTitle: 'Pemanen',
                  activeAfdeling: activeAfdeling,
                  isUnlocked: activeUnlocked,
                  visibleCount: _pemanenList.length,
                  onAccessChanged: _loadAll,
                  child: ListView.builder(
                    itemCount: _pemanenList.length,
                    itemBuilder: (_, i) => ListTile(title: Text(_pemanenList[i])),
                  ),
                ),
                MasterTabGuardWrapper(
                  tabTitle: 'Mandor',
                  activeAfdeling: activeAfdeling,
                  isUnlocked: activeUnlocked,
                  visibleCount: _mandorList.length,
                  onAccessChanged: _loadAll,
                  child: ListView.builder(
                    itemCount: _mandorList.length,
                    itemBuilder: (_, i) => ListTile(title: Text(_mandorList[i])),
                  ),
                ),
                MasterTabGuardWrapper(
                  tabTitle: 'Koperasi',
                  activeAfdeling: activeAfdeling,
                  isUnlocked: activeUnlocked,
                  visibleCount: _koperasiList.length,
                  onAccessChanged: _loadAll,
                  child: ListView.builder(
                    itemCount: _koperasiList.length,
                    itemBuilder: (_, i) =>
                        ListTile(title: Text(_koperasiList[i])),
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF0F3D2E),
        foregroundColor: const Color(0xFFD4AF37),
        onPressed: () {
          switch (_tabController.index) {
            case 0:
              _showAddBlokDialog();
              break;
            case 1:
              _showAddStringDialog(
                title: 'Tambah Pemanen',
                label: 'Nama Pemanen',
                getter: StorageService.getPemanenList,
                saver: StorageService.savePemanenList,
              );
              break;
            case 2:
              _showAddStringDialog(
                title: 'Tambah Mandor',
                label: 'Nama Mandor',
                getter: StorageService.getMandorList,
                saver: StorageService.saveMandorList,
              );
              break;
            default:
              _showAddStringDialog(
                title: 'Tambah Koperasi',
                label: 'Nama Koperasi',
                getter: StorageService.getKoperasiList,
                saver: StorageService.saveKoperasiList,
              );
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
