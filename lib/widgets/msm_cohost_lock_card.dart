import 'package:flutter/material.dart';
import '../config/msm_isolation_config.dart';
import '../services/msm_cohost_access_service.dart';

class MsmCohostLockCard extends StatefulWidget {
  const MsmCohostLockCard({super.key, this.onLockStateChanged});

  final ValueChanged<bool>? onLockStateChanged;

  @override
  State<MsmCohostLockCard> createState() => _MsmCohostLockCardState();
}

class _MsmCohostLockCardState extends State<MsmCohostLockCard> {
  bool _isLocked = true;
  bool _loading = true;
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _newPinController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    final locked = await MsmCohostAccessService.isMasterLocked();
    if (!mounted) return;
    setState(() {
      _isLocked = locked;
      _loading = false;
    });
    widget.onLockStateChanged?.call(locked);
  }

  Future<void> _showUnlockDialog() async {
    _pinController.clear();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buka Kunci ${MsmIsolationConfig.cohostRoleName}'),
        content: TextField(
          controller: _pinController,
          keyboardType: TextInputType.number,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Masukkan PIN Co-Host'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final valid = await MsmCohostAccessService.unlockMaster(_pinController.text);
              if (ctx.mounted) Navigator.pop(ctx, valid);
            },
            child: const Text('Buka'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await _loadState();
    } else if (ok == false && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN Co-Host salah.')),
      );
    }
  }

  Future<void> _showChangePinDialog() async {
    _newPinController.clear();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ganti PIN ${MsmIsolationConfig.cohostRoleName}'),
        content: TextField(
          controller: _newPinController,
          keyboardType: TextInputType.number,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'PIN baru (minimal 4 digit)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final pin = _newPinController.text.trim();
              if (pin.length < 4) return;
              await MsmCohostAccessService.setPin(pin);
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN Co-Host berhasil diperbarui.')),
      );
    }
  }

  Future<void> _lockNow() async {
    await MsmCohostAccessService.lockMaster();
    await _loadState();
  }

  @override
  void dispose() {
    _pinController.dispose();
    _newPinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SizedBox.shrink();

    return Card(
      child: Column(
        children: [
          ListTile(
            leading: Icon(_isLocked ? Icons.lock : Icons.lock_open),
            title: const Text('Kunci Master (${MsmIsolationConfig.cohostRoleName})'),
            subtitle: Text(
              _isLocked ? 'Terkunci - akses edit dibatasi' : 'Terbuka - siap ubah master MSM',
            ),
            trailing: _isLocked
                ? ElevatedButton(onPressed: _showUnlockDialog, child: const Text('Buka'))
                : OutlinedButton(onPressed: _lockNow, child: const Text('Kunci')),
          ),
          if (!_isLocked)
            ListTile(
              leading: const Icon(Icons.password),
              title: const Text('Ganti PIN Co-Host'),
              onTap: _showChangePinDialog,
            ),
        ],
      ),
    );
  }
}
