import 'package:flutter/material.dart';
import '../services/host_bsp_lock_service.dart';

class HostBspLockCard extends StatefulWidget {
  final VoidCallback? onChanged;

  const HostBspLockCard({super.key, this.onChanged});

  @override
  State<HostBspLockCard> createState() => _HostBspLockCardState();
}

class _HostBspLockCardState extends State<HostBspLockCard> {
  bool _hideBsp = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final hidden = await HostBspLockService.isBspHidden();
    if (!mounted) return;
    setState(() {
      _hideBsp = hidden;
      _loading = false;
    });
  }

  Future<void> _askPinAndToggle(bool targetHide) async {
    final pinCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Verifikasi Host Utama'),
        content: TextField(
          controller: pinCtrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'PIN Host Utama',
            hintText: targetHide
                ? 'Masukkan PIN untuk mengunci/menyembunyikan BSP'
                : 'Masukkan PIN untuk membuka tampilan BSP',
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
            child: const Text('Konfirmasi'),
          ),
        ],
      ),
    );

    final pin = pinCtrl.text;
    pinCtrl.dispose();
    if (confirmed != true || !mounted) return;

    final ok = await HostBspLockService.setBspHidden(
      hostPin: pin,
      hideBsp: targetHide,
    );
    if (!mounted) return;

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('PIN Host Utama salah. Status BSP tidak berubah.'),
        ),
      );
      return;
    }

    setState(() => _hideBsp = targetHide);
    widget.onChanged?.call();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF0F3D2E),
        content: Text(
          targetHide
              ? 'Data BSP dikunci & disembunyikan di MSM.'
              : 'Mode Host Utama aktif: BSP ditampilkan sementara.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SizedBox.shrink();

    return Card(
      color: const Color(0xFF0F3D2E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFD4AF37), width: 1.2),
      ),
      child: SwitchListTile(
        value: _hideBsp,
        activeThumbColor: const Color(0xFFD4AF37),
        activeTrackColor: const Color(0xFF1B5E20),
        secondary: Icon(
          _hideBsp ? Icons.lock_rounded : Icons.lock_open_rounded,
          color: const Color(0xFFD4AF37),
        ),
        title: const Text(
          'Kunci & Sembunyikan Data BSP (Host Utama)',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          _hideBsp
              ? 'Aktif • Hanya Host Utama yang dapat mengubah'
              : 'Nonaktif sementara • Periksa kembali setelah selesai',
          style: const TextStyle(color: Colors.white70),
        ),
        onChanged: (val) => _askPinAndToggle(val),
      ),
    );
  }
}
