import '../config/msm_isolation_config.dart';

class MsmCloudSyncGuard {
  static Map<String, dynamic> prepareMsmPayload(Map<String, dynamic> raw) {
    final unit = (raw['afdeling'] ?? raw['workspace_id'] ?? 'MSM').toString();
    final blok = (raw['blok'] ?? '').toString().toUpperCase();

    if (!MsmIsolationConfig.isAllowedUnit(unit) || blok.contains('BSP')) {
      throw StateError('Isolasi MSM aktif: data BSP atau unit non-MSM ditolak.');
    }

    return {
      ...raw,
      'workspace_id': MsmIsolationConfig.workspaceId,
      'afdeling': MsmIsolationConfig.afdeling,
    };
  }

  static String get schema => MsmIsolationConfig.supabaseSchema;
  static String get produksiTable => MsmIsolationConfig.tableProduksi;
  static String get perawatanTable => MsmIsolationConfig.tablePerawatan;
  static String get ipdTable => MsmIsolationConfig.tableIpd;
  static String get auditTable => MsmIsolationConfig.tableAudit;
}
