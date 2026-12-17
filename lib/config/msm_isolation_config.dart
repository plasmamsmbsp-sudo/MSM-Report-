class MsmIsolationConfig {
  static const String workspaceId = 'PLASMA_MSM';
  static const String afdeling = 'MSM';
  static const String afdelingLabel = 'PLASMA MSM';
  static const String company = 'PT Kencana Agri';
  static const String region = 'Wanggarasi, Gorontalo';
  static const String supabaseSchema = 'plasma_msm';
  static const String tableProduksi = 'msm_produksi_panen_restan';
  static const String tablePerawatan = 'msm_perawatan_realisasi';
  static const String tableIpd = 'msm_inspeksi_ipd';
  static const String cohostRoleName = 'Asisten MSM';
  static const String cohostPrefsKey = 'msm_cohost_lock_state_v1';
  static const String cohostPinKey = 'msm_cohost_pin_v1';
  static const String cohostAuditKey = 'msm_cohost_audit_log_v1';
  static const List<String> blockedUnits = ['BSP', 'PLASMA_BSP'];

  static bool isAllowedUnit(String? value) {
    final v = (value ?? '').trim().toUpperCase();
    if (v.isEmpty) return false;
    return !blockedUnits.contains(v) && (v == 'MSM' || v == 'PLASMA_MSM');
  }
}
