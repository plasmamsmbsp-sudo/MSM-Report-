import 'afdeling_lock_service.dart';
import 'host_bsp_lock_service.dart';

class MasterDataAfdelingGuard {
  final bool msmUnlocked;
  final bool bspUnlocked;

  const MasterDataAfdelingGuard({
    required this.msmUnlocked,
    required this.bspUnlocked,
  });

  static Future<MasterDataAfdelingGuard> load() async {
    final states = await AfdelingLockService.getStates();
    return MasterDataAfdelingGuard(
      msmUnlocked: states[AfdelingCode.msm] ?? true,
      bspUnlocked: states[AfdelingCode.bsp] ?? false,
    );
  }

  bool isVisible(String? rawLabel) {
    final isBsp = HostBspLockService.containsBspLabel(rawLabel);
    return isBsp ? bspUnlocked : msmUnlocked;
  }

  List<T> filter<T>(
    List<T> items,
    String Function(T item) labelSelector,
  ) {
    return items.where((item) => isVisible(labelSelector(item))).toList();
  }

  /// Validasi sebelum simpan/tambah master baru (Blok, Pemanen, Mandor, Koperasi)
  String? validateNewEntry({
    required String namaOrKode,
    AfdelingCode? targetAfdeling,
  }) {
    final isBsp = targetAfdeling == AfdelingCode.bsp ||
        HostBspLockService.containsBspLabel(namaOrKode);

    if (isBsp && !bspUnlocked) {
      return 'Data master BSP terkunci. Buka akses BSP lewat Host Utama terlebih dahulu.';
    }
    if (!isBsp && !msmUnlocked) {
      return 'Data master MSM terkunci. Buka akses MSM lewat Host Utama terlebih dahulu.';
    }
    return null;
  }
}
