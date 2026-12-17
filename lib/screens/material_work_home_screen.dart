import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:excel/excel.dart' as xls;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloud_material_sync.dart';

enum ModeSatuanBlok { ha, pokok, haDanPokok }

enum PosterTemplateStyle {
  executiveEmerald,
  cleanScorecard,
  highImpactBanner,
}

String modeSatuanBlokLabel(ModeSatuanBlok m) {
  switch (m) {
    case ModeSatuanBlok.ha:
      return 'Ha';
    case ModeSatuanBlok.pokok:
      return 'Pokok';
    case ModeSatuanBlok.haDanPokok:
      return 'Ha & Pokok';
  }
}

ModeSatuanBlok modeSatuanBlokFromStr(String? s) {
  switch ((s ?? '').toLowerCase()) {
    case 'pokok':
      return ModeSatuanBlok.pokok;
    case 'hadanpokok':
    case 'ha_dan_pokok':
    case 'ha & pokok':
      return ModeSatuanBlok.haDanPokok;
    case 'ha':
    default:
      return ModeSatuanBlok.ha;
  }
}

String posterTemplateLabel(PosterTemplateStyle s) {
  switch (s) {
    case PosterTemplateStyle.executiveEmerald:
      return '1. Executive Emerald';
    case PosterTemplateStyle.cleanScorecard:
      return '2. Clean Scorecard';
    case PosterTemplateStyle.highImpactBanner:
      return '3. High-Impact Banner';
  }
}

class MaterialTambahanItem {
  final String id;
  final String nama;
  final String satuan;
  final double dosis;
  final double kebutuhan;
  final double pakaiHi;
  final double pakaiShi;

  const MaterialTambahanItem({
    required this.id,
    required this.nama,
    required this.satuan,
    required this.dosis,
    required this.kebutuhan,
    required this.pakaiHi,
    required this.pakaiShi,
  });

  double get kebutuhanEfektif => kebutuhan > 0 ? kebutuhan : dosis;

  double get pakaiHiAman => kebutuhanEfektif > 0
      ? pakaiHi.clamp(0.0, kebutuhanEfektif)
      : (pakaiHi < 0 ? 0.0 : pakaiHi);

  double get pakaiShiAman {
    final raw = pakaiShi >= pakaiHiAman ? pakaiShi : pakaiHiAman;
    return kebutuhanEfektif > 0
        ? raw.clamp(0.0, kebutuhanEfektif)
        : (raw < 0 ? 0.0 : raw);
  }

  double get sisaMaterial => (kebutuhanEfektif - pakaiShiAman) < 0
      ? 0.0
      : (kebutuhanEfektif - pakaiShiAman);

  double get persenPakai => kebutuhanEfektif <= 0
      ? 0.0
      : ((pakaiShiAman / kebutuhanEfektif) * 100.0).clamp(0.0, 100.0);

  MaterialTambahanItem copyWith({
    String? nama,
    String? satuan,
    double? dosis,
    double? kebutuhan,
    double? pakaiHi,
    double? pakaiShi,
  }) =>
      MaterialTambahanItem(
        id: id,
        nama: nama ?? this.nama,
        satuan: satuan ?? this.satuan,
        dosis: dosis ?? this.dosis,
        kebutuhan: kebutuhan ?? this.kebutuhan,
        pakaiHi: pakaiHi ?? this.pakaiHi,
        pakaiShi: pakaiShi ?? this.pakaiShi,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nama': nama,
        'satuan': satuan,
        'dosis': dosis,
        'kebutuhan': kebutuhan,
        'pakaiHi': pakaiHiAman,
        'pakaiShi': pakaiShiAman,
      };

  factory MaterialTambahanItem.fromJson(Map<String, dynamic> j) =>
      MaterialTambahanItem(
        id: (j['id'] ?? '').toString(),
        nama: (j['nama'] ?? 'Material').toString(),
        satuan: (j['satuan'] ?? 'L').toString(),
        dosis: (j['dosis'] as num?)?.toDouble() ?? 0,
        kebutuhan: (j['kebutuhan'] as num?)?.toDouble() ?? 0,
        pakaiHi: (j['pakaiHi'] as num?)?.toDouble() ?? 0,
        pakaiShi: (j['pakaiShi'] as num?)?.toDouble() ?? 0,
      );
}

class MaterialKolomDef {
  final String key;
  final String label;
  final bool isNumeric;
  final bool enabled;

  const MaterialKolomDef({
    required this.key,
    required this.label,
    this.isNumeric = true,
    this.enabled = true,
  });

  MaterialKolomDef copyWith({
    String? label,
    bool? isNumeric,
    bool? enabled,
  }) =>
      MaterialKolomDef(
        key: key,
        label: label ?? this.label,
        isNumeric: isNumeric ?? this.isNumeric,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'label': label,
        'isNumeric': isNumeric,
        'enabled': enabled,
      };

  factory MaterialKolomDef.fromJson(Map<String, dynamic> j) =>
      MaterialKolomDef(
        key: (j['key'] ?? '').toString(),
        label: (j['label'] ?? '').toString(),
        isNumeric: j['isNumeric'] != false,
        enabled: j['enabled'] != false,
      );
}

class MasterMaterialDosis {
  final String id;
  final String nama;
  final String satuan;
  final double dosis;
  final String basisDosis;

  const MasterMaterialDosis({
    required this.id,
    required this.nama,
    required this.satuan,
    required this.dosis,
    this.basisDosis = 'Ha',
  });

  double hitungKebutuhan({
    required double luasHa,
    required int pokok,
    required double rencanaUtama,
  }) {
    if (basisDosis.toLowerCase() == 'pokok') {
      final acuanPokok = pokok > 0 ? pokok.toDouble() : rencanaUtama;
      return acuanPokok * dosis;
    }
    final acuanHa = luasHa > 0 ? luasHa : rencanaUtama;
    return acuanHa * dosis;
  }

  MasterMaterialDosis copyWith({
    String? nama,
    String? satuan,
    double? dosis,
    String? basisDosis,
  }) =>
      MasterMaterialDosis(
        id: id,
        nama: nama ?? this.nama,
        satuan: satuan ?? this.satuan,
        dosis: dosis ?? this.dosis,
        basisDosis: basisDosis ?? this.basisDosis,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nama': nama,
        'satuan': satuan,
        'dosis': dosis,
        'basisDosis': basisDosis,
      };

  factory MasterMaterialDosis.fromJson(Map<String, dynamic> j) =>
      MasterMaterialDosis(
        id: (j['id'] ?? '').toString(),
        nama: (j['nama'] ?? 'Material').toString(),
        satuan: (j['satuan'] ?? 'L').toString(),
        dosis: (j['dosis'] as num?)?.toDouble() ?? 0,
        basisDosis: (j['basisDosis'] ?? 'Ha').toString(),
      );
}

class MasterBlokKerja {
  final String id;
  final String afdeling;
  final String kemandoran;
  final String pekerjaan;
  final String kodeBlok;
  final ModeSatuanBlok modeSatuan;
  final double luasHa;
  final int pokok;
  final double rencanaPekerjaan;
  final String satuanRencana;
  final List<MasterMaterialDosis> materialList;

  const MasterBlokKerja({
    required this.id,
    required this.afdeling,
    required this.kemandoran,
    required this.pekerjaan,
    required this.kodeBlok,
    this.modeSatuan = ModeSatuanBlok.ha,
    this.luasHa = 0,
    this.pokok = 0,
    this.rencanaPekerjaan = 0,
    this.satuanRencana = 'Ha',
    this.materialList = const [],
  });

  double get rencanaEfektif {
    if (rencanaPekerjaan > 0) return rencanaPekerjaan;
    if (modeSatuan == ModeSatuanBlok.pokok) return pokok.toDouble();
    return luasHa;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'afdeling': afdeling,
        'kemandoran': kemandoran,
        'pekerjaan': pekerjaan,
        'kodeBlok': kodeBlok,
        'modeSatuan': modeSatuan.name,
        'luasHa': luasHa,
        'pokok': pokok,
        'rencanaPekerjaan': rencanaPekerjaan,
        'satuanRencana': satuanRencana,
        'materialList': materialList.map((e) => e.toJson()).toList(),
      };

  factory MasterBlokKerja.fromJson(Map<String, dynamic> j) => MasterBlokKerja(
        id: (j['id'] ?? '').toString(),
        afdeling: (j['afdeling'] ?? 'Plasma BSP').toString(),
        kemandoran: (j['kemandoran'] ?? 'Kemandoran 1').toString(),
        pekerjaan: (j['pekerjaan'] ?? 'Chemis Gawangan').toString(),
        kodeBlok: (j['kodeBlok'] ?? '').toString().toUpperCase(),
        modeSatuan: modeSatuanBlokFromStr(j['modeSatuan']?.toString()),
        luasHa: (j['luasHa'] as num?)?.toDouble() ?? 0,
        pokok: (j['pokok'] as num?)?.toInt() ?? 0,
        rencanaPekerjaan: (j['rencanaPekerjaan'] as num?)?.toDouble() ?? 0,
        satuanRencana: (j['satuanRencana'] ?? 'Ha').toString(),
        materialList: (j['materialList'] is List)
            ? (j['materialList'] as List)
                .whereType<Map>()
                .map((e) => MasterMaterialDosis.fromJson(
                    Map<String, dynamic>.from(e)))
                .toList()
            : const [],
      );
}

class MasterJenisKerjaConfig {
  final String namaPekerjaan;
  final ModeSatuanBlok defaultModeSatuan;
  final String defaultSatuanRencana;
  final List<MasterMaterialDosis> defaultMaterials;

  const MasterJenisKerjaConfig({
    required this.namaPekerjaan,
    required this.defaultModeSatuan,
    required this.defaultSatuanRencana,
    required this.defaultMaterials,
  });

  MasterJenisKerjaConfig copyWith({
    String? namaPekerjaan,
    ModeSatuanBlok? defaultModeSatuan,
    String? defaultSatuanRencana,
    List<MasterMaterialDosis>? defaultMaterials,
  }) =>
      MasterJenisKerjaConfig(
        namaPekerjaan: namaPekerjaan ?? this.namaPekerjaan,
        defaultModeSatuan: defaultModeSatuan ?? this.defaultModeSatuan,
        defaultSatuanRencana: defaultSatuanRencana ?? this.defaultSatuanRencana,
        defaultMaterials: defaultMaterials ?? this.defaultMaterials,
      );

  Map<String, dynamic> toJson() => {
        'namaPekerjaan': namaPekerjaan,
        'defaultModeSatuan': defaultModeSatuan.name,
        'defaultSatuanRencana': defaultSatuanRencana,
        'defaultMaterials': defaultMaterials.map((e) => e.toJson()).toList(),
      };

  factory MasterJenisKerjaConfig.fromJson(Map<String, dynamic> j) =>
      MasterJenisKerjaConfig(
        namaPekerjaan: (j['namaPekerjaan'] ?? '').toString(),
        defaultModeSatuan:
            modeSatuanBlokFromStr(j['defaultModeSatuan']?.toString()),
        defaultSatuanRencana: (j['defaultSatuanRencana'] ?? 'Ha').toString(),
        defaultMaterials: (j['defaultMaterials'] is List)
            ? (j['defaultMaterials'] as List)
                .whereType<Map>()
                .map((e) => MasterMaterialDosis.fromJson(
                    Map<String, dynamic>.from(e)))
                .toList()
            : const [],
      );
}

class CloudSyncConfig {
  final String endpointUrl;
  final String workspaceId;
  final String hostName;
  final String hostPin;
  final bool lockedByHost;
  final String lastSyncedAt;

  const CloudSyncConfig({
    this.endpointUrl = '',
    this.workspaceId = 'KENCANA_OPS_MAIN',
    this.hostName = 'Host Asisten',
    this.hostPin = '1234',
    this.lockedByHost = false,
    this.lastSyncedAt = '',
  });

  CloudSyncConfig copyWith({
    String? endpointUrl,
    String? workspaceId,
    String? hostName,
    String? hostPin,
    bool? lockedByHost,
    String? lastSyncedAt,
  }) =>
      CloudSyncConfig(
        endpointUrl: endpointUrl ?? this.endpointUrl,
        workspaceId: workspaceId ?? this.workspaceId,
        hostName: hostName ?? this.hostName,
        hostPin: hostPin ?? this.hostPin,
        lockedByHost: lockedByHost ?? this.lockedByHost,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      );

  Map<String, dynamic> toJson() => {
        'endpointUrl': endpointUrl,
        'workspaceId': workspaceId,
        'hostName': hostName,
        'hostPin': hostPin,
        'lockedByHost': lockedByHost,
        'lastSyncedAt': lastSyncedAt,
      };

  factory CloudSyncConfig.fromJson(Map<String, dynamic> j) => CloudSyncConfig(
        endpointUrl: (j['endpointUrl'] ?? '').toString(),
        workspaceId: (j['workspaceId'] ?? 'KENCANA_OPS_MAIN').toString(),
        hostName: (j['hostName'] ?? 'Host Asisten').toString(),
        hostPin: (j['hostPin'] ?? '1234').toString(),
        lockedByHost: j['lockedByHost'] == true,
        lastSyncedAt: (j['lastSyncedAt'] ?? '').toString(),
      );
}

class MaterialBlokItem {
  final String id;
  final String tanggal;
  final String afdeling;
  final String kemandoran;
  final String pekerjaan;
  final String blok;
  final ModeSatuanBlok modeSatuan;
  final double luasHa;
  final int pokok;
  final double sph;
  final double planBlok;
  final String satuanPlan;
  final double realisasiHi;
  final double realisasiShi;
  final double realisasiHiKg;
  final double realisasiShiKg;
  final int realisasiPokokHi;
  final int realisasiPokokShi;
  final double realisasiHaPupukHi;
  final double realisasiHaPupukShi;
  final String namaMaterial;
  final String satuanMaterial;
  final double dosis;
  final double kebutuhanMaterial;
  final double pakaiMaterialHi;
  final double pakaiMaterialShi;
  final List<MaterialTambahanItem> materialTambahan;
  final Map<String, String> extraValues;

  const MaterialBlokItem({
    required this.id,
    this.tanggal = '',
    required this.afdeling,
    this.kemandoran = '',
    required this.pekerjaan,
    required this.blok,
    this.modeSatuan = ModeSatuanBlok.ha,
    required this.luasHa,
    this.pokok = 0,
    this.sph = 0,
    required this.planBlok,
    required this.satuanPlan,
    required this.realisasiHi,
    required this.realisasiShi,
    this.realisasiHiKg = 0,
    this.realisasiShiKg = 0,
    this.realisasiPokokHi = 0,
    this.realisasiPokokShi = 0,
    this.realisasiHaPupukHi = 0,
    this.realisasiHaPupukShi = 0,
    required this.namaMaterial,
    required this.satuanMaterial,
    required this.dosis,
    required this.kebutuhanMaterial,
    required this.pakaiMaterialHi,
    required this.pakaiMaterialShi,
    this.materialTambahan = const [],
    this.extraValues = const {},
  });

  bool get isPemupukan => pekerjaan.toLowerCase().contains('pupuk');

  double get luasRencana => luasHa > 0 ? luasHa : planBlok;

  double get luasEfektif {
    if (luasHa > 0) return luasHa;
    if (sph > 0 && pokok > 0) return pokok / sph;
    return planBlok;
  }

  double get batasMaksRencana => planBlok > 0 ? planBlok : luasEfektif;

  double get realisasiHiAman {
    final v = realisasiHi < 0 ? 0.0 : realisasiHi;
    return batasMaksRencana > 0 ? v.clamp(0.0, batasMaksRencana) : v;
  }

  double get realisasiShiAman {
    final v = realisasiShi < realisasiHiAman ? realisasiHiAman : realisasiShi;
    return batasMaksRencana > 0 ? v.clamp(0.0, batasMaksRencana) : v;
  }

  double get realisasiHaPupukHiAman {
    final acuanHa = luasEfektif > 0 ? luasEfektif : planBlok;
    final v = realisasiHaPupukHi < 0 ? 0.0 : realisasiHaPupukHi;
    return acuanHa > 0 ? v.clamp(0.0, acuanHa) : v;
  }

  double get realisasiHaPupukShiAman {
    final acuanHa = luasEfektif > 0 ? luasEfektif : planBlok;
    final v = realisasiHaPupukShi < realisasiHaPupukHiAman
        ? realisasiHaPupukHiAman
        : realisasiHaPupukShi;
    return acuanHa > 0 ? v.clamp(0.0, acuanHa) : v;
  }

  int get realisasiPokokHiAman {
    final v = realisasiPokokHi < 0 ? 0 : realisasiPokokHi;
    return pokok > 0 ? v.clamp(0, pokok) : v;
  }

  int get realisasiPokokShiAman {
    final v = realisasiPokokShi < realisasiPokokHiAman
        ? realisasiPokokHiAman
        : realisasiPokokShi;
    return pokok > 0 ? v.clamp(0, pokok) : v;
  }

  double get realisasiHiKgAman {
    final v = realisasiHiKg < 0 ? 0.0 : realisasiHiKg;
    return batasMaksRencana > 0 ? v.clamp(0.0, batasMaksRencana) : v;
  }

  double get realisasiShiKgAman {
    final v = realisasiShiKg < realisasiHiKgAman
        ? realisasiHiKgAman
        : realisasiShiKg;
    return batasMaksRencana > 0 ? v.clamp(0.0, batasMaksRencana) : v;
  }

  double get kebutuhanEfektif =>
      kebutuhanMaterial > 0 ? kebutuhanMaterial : (luasRencana * dosis);

  double get pakaiMaterialHiAman {
    final v = pakaiMaterialHi < 0 ? 0.0 : pakaiMaterialHi;
    return kebutuhanEfektif > 0 ? v.clamp(0.0, kebutuhanEfektif) : v;
  }

  double get pakaiMaterialShiAman {
    final v = pakaiMaterialShi < pakaiMaterialHiAman
        ? pakaiMaterialHiAman
        : pakaiMaterialShi;
    return kebutuhanEfektif > 0 ? v.clamp(0.0, kebutuhanEfektif) : v;
  }

  double get totalPakaiMaterial => pakaiMaterialShiAman;

  double get sisaMaterial => (kebutuhanEfektif - pakaiMaterialShiAman) < 0
      ? 0.0
      : (kebutuhanEfektif - pakaiMaterialShiAman);

  double get persenMaterial {
    if (kebutuhanEfektif <= 0) return 0.0;
    return ((pakaiMaterialShiAman / kebutuhanEfektif) * 100.0).clamp(0.0, 100.0);
  }

  double get sisaHa {
    if (isPemupukan) {
      final acuanHa = luasEfektif > 0 ? luasEfektif : planBlok;
      final diff = acuanHa - realisasiHaPupukShiAman;
      return diff < 0 ? 0.0 : diff;
    }
    final acuan = planBlok > 0 ? planBlok : luasEfektif;
    final diff = acuan - realisasiShiAman;
    return diff < 0 ? 0.0 : diff;
  }

  double get sisaPlan => sisaHa;

  double get persenLuasan {
    if (isPemupukan) {
      final acuanHa = luasEfektif > 0 ? luasEfektif : planBlok;
      if (acuanHa <= 0) return 0.0;
      return ((realisasiHaPupukShiAman / acuanHa) * 100.0).clamp(0.0, 100.0);
    }
    final acuan = luasRencana > 0 ? luasRencana : planBlok;
    if (acuan <= 0) return 0.0;
    return ((realisasiShiAman / acuan) * 100.0).clamp(0.0, 100.0);
  }

  double get persenVsPlan {
    final acuan = planBlok > 0 ? planBlok : luasEfektif;
    if (acuan <= 0) return 0.0;
    final capai = isPemupukan ? realisasiShiKgAman : realisasiShiAman;
    return ((capai / acuan) * 100.0).clamp(0.0, 100.0);
  }

  int get jumlahTk {
    final raw = (extraValues['tk'] ?? '').replaceAll(',', '.').trim();
    return int.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  }

  double get outputHaPerTk {
    if (jumlahTk <= 0) return 0.0;
    final outHa = isPemupukan ? realisasiHaPupukHiAman : realisasiHiAman;
    return outHa / jumlahTk;
  }

  double get outputKgPerTk {
    if (jumlahTk <= 0 || !isPemupukan) return 0.0;
    return realisasiHiKgAman / jumlahTk;
  }

  double get outputPerTk => outputHaPerTk;

  Map<String, dynamic> toJson() => {
        'id': id,
        'tanggal': tanggal,
        'afdeling': afdeling,
        'kemandoran': kemandoran,
        'pekerjaan': pekerjaan,
        'blok': blok,
        'modeSatuan': modeSatuan.name,
        'luasHa': luasHa,
        'pokok': pokok,
        'sph': sph,
        'planBlok': planBlok,
        'satuanPlan': satuanPlan,
        'realisasiHi': realisasiHiAman,
        'realisasiShi': realisasiShiAman,
        'realisasiHiKg': realisasiHiKgAman,
        'realisasiShiKg': realisasiShiKgAman,
        'realisasiPokokHi': realisasiPokokHiAman,
        'realisasiPokokShi': realisasiPokokShiAman,
        'realisasiHaPupukHi': realisasiHaPupukHiAman,
        'realisasiHaPupukShi': realisasiHaPupukShiAman,
        'namaMaterial': namaMaterial,
        'satuanMaterial': satuanMaterial,
        'dosis': dosis,
        'kebutuhanMaterial': kebutuhanMaterial,
        'pakaiMaterialHi': pakaiMaterialHiAman,
        'pakaiMaterialShi': pakaiMaterialShiAman,
        'materialTambahan': materialTambahan.map((e) => e.toJson()).toList(),
        'extraValues': extraValues,
      };

  factory MaterialBlokItem.fromJson(Map<String, dynamic> j) =>
      MaterialBlokItem(
        id: (j['id'] ?? '').toString(),
        tanggal: (j['tanggal'] ?? '').toString(),
        afdeling: (j['afdeling'] ?? 'Plasma BSP').toString(),
        kemandoran: (j['kemandoran'] ?? '').toString(),
        pekerjaan: (j['pekerjaan'] ?? 'Chemis Gawangan').toString(),
        blok: (j['blok'] ?? '').toString().toUpperCase(),
        modeSatuan: modeSatuanBlokFromStr(j['modeSatuan']?.toString()),
        luasHa: (j['luasHa'] as num?)?.toDouble() ?? 0,
        pokok: (j['pokok'] as num?)?.toInt() ?? 0,
        sph: (j['sph'] as num?)?.toDouble() ?? 0,
        planBlok: (j['planBlok'] as num?)?.toDouble() ?? 0,
        satuanPlan: (j['satuanPlan'] ?? 'Ha').toString(),
        realisasiHi: (j['realisasiHi'] as num?)?.toDouble() ?? 0,
        realisasiShi: (j['realisasiShi'] as num?)?.toDouble() ?? 0,
        realisasiHiKg: (j['realisasiHiKg'] as num?)?.toDouble() ?? 0,
        realisasiShiKg: (j['realisasiShiKg'] as num?)?.toDouble() ?? 0,
        realisasiPokokHi: (j['realisasiPokokHi'] as num?)?.toInt() ?? 0,
        realisasiPokokShi: (j['realisasiPokokShi'] as num?)?.toInt() ?? 0,
        realisasiHaPupukHi: (j['realisasiHaPupukHi'] as num?)?.toDouble() ?? 0,
        realisasiHaPupukShi: (j['realisasiHaPupukShi'] as num?)?.toDouble() ?? 0,
        namaMaterial: (j['namaMaterial'] ?? 'Herbisida').toString(),
        satuanMaterial: (j['satuanMaterial'] ?? 'L').toString(),
        dosis: (j['dosis'] as num?)?.toDouble() ?? 0,
        kebutuhanMaterial: (j['kebutuhanMaterial'] as num?)?.toDouble() ?? 0,
        pakaiMaterialHi: (j['pakaiMaterialHi'] as num?)?.toDouble() ?? 0,
        pakaiMaterialShi: (j['pakaiMaterialShi'] as num?)?.toDouble() ?? 0,
        materialTambahan: (j['materialTambahan'] is List)
            ? (j['materialTambahan'] as List)
                .whereType<Map>()
                .map((e) => MaterialTambahanItem.fromJson(
                    Map<String, dynamic>.from(e)))
                .toList()
            : const [],
        extraValues: (j['extraValues'] is Map)
            ? (j['extraValues'] as Map).map(
                (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
              )
            : const {},
      );
}

class MaterialWorkHomeScreen extends StatefulWidget {
  final String? initialUnit;

  const MaterialWorkHomeScreen({super.key, this.initialUnit});

  @override
  State<MaterialWorkHomeScreen> createState() => _MaterialWorkHomeScreenState();
}

class _MaterialWorkHomeScreenState extends State<MaterialWorkHomeScreen> {
  static const String _storageKey = 'kencana_ops_material_work_v15';
  static const String _supabaseAnonKey =
      'sb_publishable_JYCCxTQIYubHth9zKMKB3w_JpxIvwwD';

  DateTime _tanggal = DateTime.now();
  DateTime _jamNow = DateTime.now();
  Timer? _timer;
  Timer? _realtimePollTimer;
  bool _isRealtimePolling = false;
  String _lastRemoteFingerprint = '';

  final GlobalKey _posterKey = GlobalKey();
  PosterTemplateStyle _posterStyle = PosterTemplateStyle.executiveEmerald;
  String _posterJudulMode = 'auto';
  String _posterScope = 'rekap_semua'; // 'rekap_semua' | 'per_jenis'

  String _afdeling = 'Plasma BSP';
  String _kemandoran = 'Kemandoran 1';
  List<String> _afdelingList = [
    'Plasma BSP',
    'Plasma MSM',
    'KOP. BSP',
    'KOP. MSM',
    'PT. STN',
  ];

  List<String> _kemandoranList = [
    'Kemandoran 1',
    'Kemandoran 2',
    'Kemandoran 3',
  ];

  final List<String> _jenisPekerjaan = [
    'Chemis Gawangan',
    'Chemis CPT',
    'Oles Anak Kayu',
    'Pemupukan',
  ];

  static const Map<String, String> _defaultSatuanMaterial = {
    'Chemis Gawangan': 'L',
    'Chemis CPT': 'L',
    'Oles Anak Kayu': 'L',
    'Pemupukan': 'Kg',
  };

  String _activePekerjaan = 'Chemis Gawangan';
  bool _isLoading = true;
  bool _isExporting = false;
  bool _isSyncingCloud = false;
  bool _isGeneratingPoster = false;
  bool _isHostUnlocked = true;

  CloudSyncConfig _cloudConfig = const CloudSyncConfig();
  Map<String, dynamic> _allByUnitDate = {};
  Map<String, MasterJenisKerjaConfig> _masterJenisKerja = {};
  List<MasterBlokKerja> _masterBlokKerja = [];
  List<MaterialBlokItem> _items = [];

  List<MaterialKolomDef> _kolomTambahan = [
    const MaterialKolomDef(
        key: 'tk', label: 'TK (Orang)', isNumeric: true, enabled: true),
  ];

  Map<String, MasterJenisKerjaConfig> _defaultMasterJenisKerja() => {
        'Chemis Gawangan': const MasterJenisKerjaConfig(
          namaPekerjaan: 'Chemis Gawangan',
          defaultModeSatuan: ModeSatuanBlok.ha,
          defaultSatuanRencana: 'Ha',
          defaultMaterials: [
            MasterMaterialDosis(
                id: 'm1',
                nama: 'Paraquat',
                satuan: 'L',
                dosis: 1.5,
                basisDosis: 'Ha'),
            MasterMaterialDosis(
                id: 'm2',
                nama: 'Metil Metsulf.',
                satuan: 'Kg',
                dosis: 0.1,
                basisDosis: 'Ha'),
            MasterMaterialDosis(
                id: 'm3',
                nama: 'Starlon',
                satuan: 'L',
                dosis: 0.5,
                basisDosis: 'Ha'),
          ],
        ),
        'Chemis CPT': const MasterJenisKerjaConfig(
          namaPekerjaan: 'Chemis CPT',
          defaultModeSatuan: ModeSatuanBlok.ha,
          defaultSatuanRencana: 'Ha',
          defaultMaterials: [
            MasterMaterialDosis(
                id: 'cpt1',
                nama: 'Glifosat',
                satuan: 'L',
                dosis: 2.0,
                basisDosis: 'Ha'),
            MasterMaterialDosis(
                id: 'cpt2',
                nama: '2,4-D',
                satuan: 'L',
                dosis: 0.75,
                basisDosis: 'Ha'),
          ],
        ),
        'Oles Anak Kayu': const MasterJenisKerjaConfig(
          namaPekerjaan: 'Oles Anak Kayu',
          defaultModeSatuan: ModeSatuanBlok.haDanPokok,
          defaultSatuanRencana: 'Ha',
          defaultMaterials: [
            MasterMaterialDosis(
                id: 'oak1',
                nama: 'Triclopyr',
                satuan: 'L',
                dosis: 1.0,
                basisDosis: 'Ha'),
            MasterMaterialDosis(
                id: 'oak2',
                nama: 'Solar',
                satuan: 'L',
                dosis: 3.0,
                basisDosis: 'Ha'),
          ],
        ),
        'Pemupukan': const MasterJenisKerjaConfig(
          namaPekerjaan: 'Pemupukan',
          defaultModeSatuan: ModeSatuanBlok.pokok,
          defaultSatuanRencana: 'Kg',
          defaultMaterials: [
            MasterMaterialDosis(
                id: 'pup1',
                nama: 'MOP',
                satuan: 'Kg',
                dosis: 2.0,
                basisDosis: 'Pokok'),
            MasterMaterialDosis(
                id: 'pup2',
                nama: 'Dolomit',
                satuan: 'Kg',
                dosis: 1.5,
                basisDosis: 'Pokok'),
          ],
        ),
      };

  @override
  void initState() {
    super.initState();
    _masterJenisKerja = _defaultMasterJenisKerja();
    if ((widget.initialUnit ?? '').trim().isNotEmpty) {
      _afdeling = widget.initialUnit!.trim();
    }
    _loadData().then((_) {
      _mulaiRealtimeMonitor(silent: true);
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _jamNow = DateTime.now());
    });
    _realtimePollTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      _mulaiRealtimeMonitor(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _realtimePollTimer?.cancel();
    super.dispose();
  }

  String _tglKey([DateTime? d]) => DateFormat('yyyy-MM-dd').format(d ?? _tanggal);
  String _bulanKey([DateTime? d]) => DateFormat('yyyy-MM').format(d ?? _tanggal);

  String _formatTanggalAman(DateTime d, {String pattern = 'dd MMM yyyy'}) {
    try {
      return DateFormat(pattern, 'id_ID').format(d);
    } catch (_) {
      return DateFormat('dd-MM-yyyy').format(d);
    }
  }


  Map<String, double> _hitungPupukDariKg({
    required double realisasiKg,
    required double dosisKgPerPokok,
    required double sphBlok,
  }) {
    final safeKg = realisasiKg < 0 ? 0.0 : realisasiKg;
    final pokokExact =
        (dosisKgPerPokok > 0) ? (safeKg / dosisKgPerPokok) : 0.0;
    final pokokBulat = pokokExact.round();
    final haRealisasi =
        (sphBlok > 0) ? (pokokExact / sphBlok) : 0.0;
    return {
      'pokokExact': pokokExact,
      'pokokBulat': pokokBulat.toDouble(),
      'haRealisasi': haRealisasi,
    };
  }

  String _fmtNum(double v, {int dec = 2}) {
    if (dec == 0) return NumberFormat('#,##0', 'id_ID').format(v.round());
    return v.toStringAsFixed(dec);
  }

  String _fmtInt(int v) => NumberFormat('#,##0', 'id_ID').format(v);

  List<MaterialBlokItem> _listByPekerjaan(String pekerjaan) =>
      _items.where((e) => e.pekerjaan == pekerjaan).toList();

  bool get _canEditData => !_cloudConfig.lockedByHost || _isHostUnlocked;

  MasterBlokKerja? _cariMasterBlok(String pekerjaan, String blok) {
    final kb = blok.trim().toUpperCase();
    if (kb.isEmpty) return null;
    for (final mb in _masterBlokKerja) {
      if (mb.afdeling == _afdeling &&
          mb.pekerjaan == pekerjaan &&
          mb.kodeBlok.toUpperCase() == kb) {
        return mb;
      }
    }
    for (final mb in _masterBlokKerja) {
      if (mb.pekerjaan == pekerjaan && mb.kodeBlok.toUpperCase() == kb) {
        return mb;
      }
    }
    return null;
  }

  Future<bool> _pastikanBolehUbah({String aksi = 'mengubah data'}) async {
    if (_canEditData) return true;
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Terkunci oleh Host',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Data dikunci oleh ${_cloudConfig.hostName}. Masukkan PIN Host untuk $aksi:',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'PIN Host',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Buka Kunci')),
        ],
      ),
    );
    if (ok == true && pinCtrl.text.trim() == _cloudConfig.hostPin.trim()) {
      setState(() => _isHostUnlocked = true);
      return true;
    }
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('PIN Host salah.'),
        ),
      );
    }
    return false;
  }

  Map<String, double> _hitungKumulatifSebelumnya({
    required String pekerjaan,
    required String blok,
    required double batasRencana,
    required double batasLuasHa,
    required int batasPokok,
    String? namaMat,
    double batasKebutuhanMat = 0,
    String? excludeId,
  }) {
    final targetBulan = _bulanKey();
    final targetTgl = _tglKey();
    double prevShi = 0;
    double prevShiKg = 0;
    int prevPokokShi = 0;
    double prevHaPupukShi = 0;
    double prevPakaiMat = 0;

    _allByUnitDate.forEach((key, val) {
      final parts = key.toString().split('|');
      if (parts.length != 2) return;
      final kUnit = parts[0];
      final kTgl = parts[1];
      if (kUnit != _afdeling) return;
      if (!kTgl.startsWith(targetBulan)) return;
      if (kTgl.compareTo(targetTgl) >= 0) return;
      if (val is! List) return;

      for (final raw in val) {
        if (raw is! Map) continue;
        final it =
            MaterialBlokItem.fromJson(Map<String, dynamic>.from(raw));
        if (excludeId != null && it.id == excludeId) continue;
        if (it.pekerjaan != pekerjaan ||
            it.blok.toUpperCase() != blok.toUpperCase()) {
          continue;
        }

        final hiValid = batasRencana > 0
            ? it.realisasiHiAman.clamp(0.0, batasRencana)
            : (it.realisasiHiAman < 0 ? 0.0 : it.realisasiHiAman);
        prevShi += hiValid;

        final hiKgValid = batasRencana > 0
            ? it.realisasiHiKgAman.clamp(0.0, batasRencana)
            : (it.realisasiHiKgAman < 0 ? 0.0 : it.realisasiHiKgAman);
        prevShiKg += hiKgValid;

        final pkkValid = batasPokok > 0
            ? it.realisasiPokokHiAman.clamp(0, batasPokok)
            : (it.realisasiPokokHiAman < 0 ? 0 : it.realisasiPokokHiAman);
        prevPokokShi += pkkValid;

        final haPupValid = batasLuasHa > 0
            ? it.realisasiHaPupukHiAman.clamp(0.0, batasLuasHa)
            : (it.realisasiHaPupukHiAman < 0 ? 0.0 : it.realisasiHaPupukHiAman);
        prevHaPupukShi += haPupValid;

        if (namaMat != null && namaMat.isNotEmpty) {
          if (it.namaMaterial.toLowerCase() == namaMat.toLowerCase()) {
            final mHi = it.pakaiMaterialHiAman < 0 ? 0.0 : it.pakaiMaterialHiAman;
            prevPakaiMat += batasKebutuhanMat > 0
                ? mHi.clamp(0.0, batasKebutuhanMat)
                : mHi;
          }
          for (final m in it.materialTambahan) {
            if (m.nama.toLowerCase() == namaMat.toLowerCase()) {
              final mHi = m.pakaiHiAman < 0 ? 0.0 : m.pakaiHiAman;
              prevPakaiMat += batasKebutuhanMat > 0
                  ? mHi.clamp(0.0, batasKebutuhanMat)
                  : mHi;
            }
          }
        }
      }
    });

    final lockedShi = batasRencana > 0
        ? prevShi.clamp(0.0, batasRencana)
        : (prevShi < 0 ? 0.0 : prevShi);
    final lockedShiKg = batasRencana > 0
        ? prevShiKg.clamp(0.0, batasRencana)
        : (prevShiKg < 0 ? 0.0 : prevShiKg);
    final lockedPokokShi = batasPokok > 0
        ? prevPokokShi.clamp(0, batasPokok)
        : (prevPokokShi < 0 ? 0 : prevPokokShi);
    final lockedHaPupShi = batasLuasHa > 0
        ? prevHaPupukShi.clamp(0.0, batasLuasHa)
        : (prevHaPupukShi < 0 ? 0.0 : prevHaPupukShi);
    final lockedMat = batasKebutuhanMat > 0
        ? prevPakaiMat.clamp(0.0, batasKebutuhanMat)
        : (prevPakaiMat < 0 ? 0.0 : prevPakaiMat);

    return {
      'shi': lockedShi,
      'shiKg': lockedShiKg,
      'pokokShi': lockedPokokShi.toDouble(),
      'haPupukShi': lockedHaPupShi,
      'pakaiMat': lockedMat,
    };
  }

  void _hitungUlangShiBulanBerjalan({
    required String afdeling,
    required DateTime tanggalAcuan,
  }) {
    final bulanKey = DateFormat('yyyy-MM').format(tanggalAcuan);
    final tanggalKeys = <String>{};
    for (final k in _allByUnitDate.keys) {
      final parts = k.toString().split('|');
      if (parts.length == 2 &&
          parts[0] == afdeling &&
          parts[1].startsWith(bulanKey)) {
        tanggalKeys.add(parts[1]);
      }
    }
    final sortedTgl = tanggalKeys.toList()..sort();

    final Map<String, double> accShiUtama = {};
    final Map<String, double> accShiHaPup = {};
    final Map<String, int> accShiPkkPup = {};
    final Map<String, double> accPakaiMat = {};

    for (final tKey in sortedTgl) {
      final udKey = '$afdeling|$tKey';
      final rawList = _allByUnitDate[udKey];
      if (rawList is! List) continue;

      final updatedList = <Map<String, dynamic>>[];
      for (final raw in rawList) {
        if (raw is! Map) continue;
        final it = MaterialBlokItem.fromJson(Map<String, dynamic>.from(raw));
        final mb = _cariMasterBlok(it.pekerjaan, it.blok);

        final batasUtama = (mb != null && mb.rencanaEfektif > 0)
            ? mb.rencanaEfektif
            : (it.planBlok > 0 ? it.planBlok : it.luasEfektif);
        final batasHa = (mb != null && mb.luasHa > 0)
            ? mb.luasHa
            : (it.luasRencana > 0 ? it.luasRencana : it.planBlok);
        final batasPkk =
            (mb != null && mb.pokok > 0) ? mb.pokok : it.pokok;

        final kBlok = '${it.pekerjaan}|${it.blok.toUpperCase()}';
        final isPup = it.pekerjaan.toLowerCase().contains('pupuk');

        final hiVal = isPup && it.satuanPlan.toLowerCase() == 'kg'
            ? it.realisasiHiKgAman
            : it.realisasiHiAman;
        final hiAman = batasUtama > 0
            ? hiVal.clamp(0.0, batasUtama)
            : math.max(0.0, hiVal);

        final shiBaru = batasUtama > 0
            ? ((accShiUtama[kBlok] ?? 0.0) + hiAman).clamp(0.0, batasUtama)
            : ((accShiUtama[kBlok] ?? 0.0) + hiAman);
        accShiUtama[kBlok] = shiBaru;

        final haPupHiAman = batasHa > 0
            ? it.realisasiHaPupukHiAman.clamp(0.0, batasHa)
            : math.max(0.0, it.realisasiHaPupukHiAman);
        final haPupShiBaru = batasHa > 0
            ? ((accShiHaPup[kBlok] ?? 0.0) + haPupHiAman).clamp(0.0, batasHa)
            : ((accShiHaPup[kBlok] ?? 0.0) + haPupHiAman);
        accShiHaPup[kBlok] = haPupShiBaru;

        final pkkHiAman = batasPkk > 0
            ? it.realisasiPokokHiAman.clamp(0, batasPkk)
            : math.max(0, it.realisasiPokokHiAman);
        final pkkShiBaru = batasPkk > 0
            ? ((accShiPkkPup[kBlok] ?? 0) + pkkHiAman).clamp(0, batasPkk)
            : ((accShiPkkPup[kBlok] ?? 0) + pkkHiAman);
        accShiPkkPup[kBlok] = pkkShiBaru;

        final semuaMat = <MaterialTambahanItem>[
          MaterialTambahanItem(
            id: 'utama_${it.id}',
            nama: it.namaMaterial,
            satuan: it.satuanMaterial,
            dosis: it.dosis,
            kebutuhan: it.kebutuhanEfektif,
            pakaiHi: it.pakaiMaterialHiAman,
            pakaiShi: it.pakaiMaterialShiAman,
          ),
          ...it.materialTambahan,
        ];

        final recalcMat = <MaterialTambahanItem>[];
        for (final m in semuaMat) {
          final kMat = '$kBlok|${m.nama.toLowerCase()}';
          final keb = m.kebutuhanEfektif;
          final pHi = keb > 0
              ? m.pakaiHiAman.clamp(0.0, keb)
              : math.max(0.0, m.pakaiHiAman);
          final pShi = keb > 0
              ? ((accPakaiMat[kMat] ?? 0.0) + pHi).clamp(0.0, keb)
              : ((accPakaiMat[kMat] ?? 0.0) + pHi);
          accPakaiMat[kMat] = pShi;
          recalcMat.add(m.copyWith(
            kebutuhan: keb,
            pakaiHi: pHi,
            pakaiShi: pShi,
          ));
        }

        final utamaBaru = recalcMat.first;
        final tambBaru = recalcMat.length > 1
            ? recalcMat.sublist(1)
            : const <MaterialTambahanItem>[];

        final fixedItem = MaterialBlokItem(
          id: it.id,
          tanggal: it.tanggal,
          afdeling: it.afdeling,
          kemandoran: it.kemandoran,
          pekerjaan: it.pekerjaan,
          blok: it.blok,
          modeSatuan: it.modeSatuan,
          luasHa: it.luasHa,
          pokok: it.pokok,
          sph: it.sph,
          planBlok: batasUtama,
          satuanPlan: it.satuanPlan,
          realisasiHi: isPup && it.satuanPlan.toLowerCase() == 'kg'
              ? it.realisasiHiAman
              : hiAman,
          realisasiShi: isPup && it.satuanPlan.toLowerCase() == 'kg'
              ? it.realisasiShiAman
              : shiBaru,
          realisasiHiKg: it.realisasiHiKgAman,
          realisasiShiKg: isPup && it.satuanPlan.toLowerCase() == 'kg'
              ? shiBaru
              : it.realisasiShiKgAman,
          realisasiPokokHi: pkkHiAman,
          realisasiPokokShi: pkkShiBaru,
          realisasiHaPupukHi: haPupHiAman,
          realisasiHaPupukShi: haPupShiBaru,
          namaMaterial: utamaBaru.nama,
          satuanMaterial: utamaBaru.satuan,
          dosis: utamaBaru.dosis,
          kebutuhanMaterial: utamaBaru.kebutuhanEfektif,
          pakaiMaterialHi: utamaBaru.pakaiHiAman,
          pakaiMaterialShi: utamaBaru.pakaiShiAman,
          materialTambahan: tambBaru,
          extraValues: it.extraValues,
        );
        updatedList.add(fixedItem.toJson());
      }
      _allByUnitDate[udKey] = updatedList;
    }

    final currentListRaw = _allByUnitDate['$_afdeling|${_tglKey(_tanggal)}'];
    if (currentListRaw is List) {
      _items = currentListRaw
          .whereType<Map>()
          .map((e) => MaterialBlokItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
  }

  String _kunciUnikItem(MaterialBlokItem item) {
    final idClean = item.id.trim();
    if (idClean.isNotEmpty) return 'id:$idClean';
    final unitClean = item.afdeling.trim().isNotEmpty
        ? item.afdeling.trim().toUpperCase()
        : _afdeling.toUpperCase();
    final dt = _parseTanggalItem(item.tanggal) ?? _tanggal;
    final tglClean = _tglKey(dt);
    final pekClean = item.pekerjaan.trim().toUpperCase();
    final blokClean = item.blok.trim().toUpperCase();
    return 'k:$unitClean|$tglClean|$pekClean|$blokClean';
  }

  List<MaterialBlokItem> _dedupItems(Iterable<MaterialBlokItem> rawItems) {
    final Map<String, MaterialBlokItem> mapUnik = {};
    for (final it in rawItems) {
      if (it.blok.trim().isEmpty) continue;
      final k = _kunciUnikItem(it);
      mapUnik[k] = it;
    }
    return mapUnik.values.toList();
  }

  Future<void> _hapusItemRealisasi(MaterialBlokItem item) async {
    if (!await _pastikanBolehUbah(aksi: 'menghapus data')) return;
    final targetKey = _kunciUnikItem(item);
    final tglItem = _parseTanggalItem(item.tanggal) ?? _tanggal;
    final unitItem = item.afdeling.trim().isNotEmpty
        ? item.afdeling.trim()
        : _afdeling;
    final udKey = '$unitItem|${_tglKey(tglItem)}';

    setState(() {
      final existingRaw = _allByUnitDate[udKey];
      final List<MaterialBlokItem> existingList = existingRaw is List
          ? existingRaw
              .whereType<Map>()
              .map((e) => MaterialBlokItem.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : List<MaterialBlokItem>.from(_items);

      final filtered = existingList
          .where((x) =>
              _kunciUnikItem(x) != targetKey &&
              !(x.blok.trim().toUpperCase() == item.blok.trim().toUpperCase() &&
                  x.pekerjaan.trim() == item.pekerjaan.trim() &&
                  x.id == item.id))
          .toList();
      final dedupFiltered = _dedupItems(filtered);
      _allByUnitDate[udKey] = dedupFiltered.map((e) => e.toJson()).toList();

      if (udKey == '$_afdeling|${_tglKey(_tanggal)}') {
        _items = dedupFiltered;
      } else {
        _items = _dedupItems(
          _items.where((x) =>
              _kunciUnikItem(x) != targetKey &&
              !(x.blok.trim().toUpperCase() == item.blok.trim().toUpperCase() &&
                  x.pekerjaan.trim() == item.pekerjaan.trim() &&
                  x.id == item.id)),
        );
      }

      _hitungUlangShiBulanBerjalan(
        afdeling: unitItem,
        tanggalAcuan: tglItem,
      );
    });
    await _saveData(showSnack: true);
  }

  void _sinkronkanDariRealisasiHi({
    required String pekerjaan,
    required String blok,
    required ModeSatuanBlok modeSatuan,
    required double luasHa,
    required int pokok,
    required double sph,
    required double rencana,
    required TextEditingController hiCtrl,
    required TextEditingController shiCtrl,
    required TextEditingController hiKgCtrl,
    required TextEditingController shiKgCtrl,
    required TextEditingController hiPkkCtrl,
    required TextEditingController shiPkkCtrl,
    required TextEditingController hiHaPupukCtrl,
    required TextEditingController shiHaPupukCtrl,
    required List<MaterialTambahanItem> materials,
    String? excludeId,
  }) {
    final mb = _cariMasterBlok(pekerjaan, blok);
    final batasLuasHa = (mb != null && mb.luasHa > 0)
        ? mb.luasHa
        : (luasHa > 0 ? luasHa : 0.0);
    final batasPokok = (mb != null && mb.pokok > 0)
        ? mb.pokok
        : (pokok > 0 ? pokok : 0);
    final batasRencana = (mb != null && mb.rencanaEfektif > 0)
        ? mb.rencanaEfektif
        : (rencana > 0
            ? rencana
            : (modeSatuan == ModeSatuanBlok.pokok
                ? batasPokok.toDouble()
                : batasLuasHa));

    final prev = _hitungKumulatifSebelumnya(
      pekerjaan: pekerjaan,
      blok: blok,
      batasRencana: batasRencana,
      batasLuasHa: batasLuasHa,
      batasPokok: batasPokok,
      excludeId: excludeId,
    );

    double pD(String s) => double.tryParse(s.replaceAll(',', '.').trim()) ?? 0.0;
    int pI(String s) =>
        int.tryParse(s.replaceAll(RegExp(r'[^0-9-]'), '')) ?? 0;

    final prevShi = prev['shi'] ?? 0.0;
    final sisaKuotaRencana = batasRencana > 0
        ? math.max(0.0, batasRencana - prevShi)
        : double.infinity;

    double hiInput = math.max(0.0, pD(hiCtrl.text));
    if (sisaKuotaRencana.isFinite && hiInput > sisaKuotaRencana) {
      hiInput = sisaKuotaRencana;
      hiCtrl.text = hiInput.toStringAsFixed(2);
    }

    final shiBaru = batasRencana > 0
        ? (prevShi + hiInput).clamp(0.0, batasRencana)
        : (prevShi + hiInput);
    shiCtrl.text = shiBaru.toStringAsFixed(2);

    final isPup = pekerjaan.toLowerCase().contains('pupuk');
    double efektHaHi = hiInput;
    double rasioCapaianBlok = batasRencana > 0
        ? (shiBaru / batasRencana).clamp(0.0, 1.0)
        : 0.0;

    if (isPup) {
      final prevShiKg = prev['shiKg'] ?? 0.0;
      final sisaKg = batasRencana > 0
          ? math.max(0.0, batasRencana - prevShiKg)
          : double.infinity;
      double hiKgInput = math.max(0.0, pD(hiKgCtrl.text));
      if (sisaKg.isFinite && hiKgInput > sisaKg) {
        hiKgInput = sisaKg;
        hiKgCtrl.text = hiKgInput.toStringAsFixed(2);
      }
      final shiKgBaru = batasRencana > 0
          ? (prevShiKg + hiKgInput).clamp(0.0, batasRencana)
          : (prevShiKg + hiKgInput);
      shiKgCtrl.text = shiKgBaru.toStringAsFixed(2);

      final prevPkkShi = (prev['pokokShi'] ?? 0.0).round();
      final sisaPkk =
          batasPokok > 0 ? math.max(0, batasPokok - prevPkkShi) : 999999999;
      int hiPkkInput = math.max(0, pI(hiPkkCtrl.text));
      if (hiPkkInput > sisaPkk) {
        hiPkkInput = sisaPkk;
        hiPkkCtrl.text = hiPkkInput.toString();
      }
      final shiPkkBaru = batasPokok > 0
          ? (prevPkkShi + hiPkkInput).clamp(0, batasPokok)
          : (prevPkkShi + hiPkkInput);
      shiPkkCtrl.text = shiPkkBaru.toString();

      double dosisAcuanPupuk = 0.0;
      if (mb != null && mb.materialList.isNotEmpty) {
        dosisAcuanPupuk = mb.materialList.first.dosis;
      } else if (materials.isNotEmpty) {
        dosisAcuanPupuk = materials.first.dosis;
      }

      if (dosisAcuanPupuk > 0 && hiKgInput > 0) {
        final calcPup = _hitungPupukDariKg(
          realisasiKg: hiKgInput,
          dosisKgPerPokok: dosisAcuanPupuk,
          sphBlok: sph,
        );
        hiPkkInput = (calcPup['pokokBulat'] ?? 0.0).round();
        hiPkkCtrl.text = hiPkkInput.toString();

        final shiPkkCalc = batasPokok > 0
            ? (prevPkkShi + hiPkkInput).clamp(0, batasPokok)
            : (prevPkkShi + hiPkkInput);
        shiPkkCtrl.text = shiPkkCalc.toString();

        final prevHaPupShi = prev['haPupukShi'] ?? 0.0;
        final sisaHaPup = batasLuasHa > 0
            ? math.max(0.0, batasLuasHa - prevHaPupShi)
            : double.infinity;
        double haFromPokok = calcPup['haRealisasi'] ?? 0.0;
        if (sisaHaPup.isFinite && haFromPokok > sisaHaPup) {
          haFromPokok = sisaHaPup;
        }
        hiHaPupukCtrl.text = haFromPokok.toStringAsFixed(2);
        efektHaHi = haFromPokok;

        final shiHaPupukBaru = batasLuasHa > 0
            ? (prevHaPupShi + haFromPokok).clamp(0.0, batasLuasHa)
            : (prevHaPupShi + haFromPokok);
        shiHaPupukCtrl.text = shiHaPupukBaru.toStringAsFixed(2);
      } else {
        final prevHaPupShi = prev['haPupukShi'] ?? 0.0;
        final sisaHaPup = batasLuasHa > 0
            ? math.max(0.0, batasLuasHa - prevHaPupShi)
            : double.infinity;

        double haHiAuto = math.max(0.0, pD(hiHaPupukCtrl.text));
        if (haHiAuto <= 0) {
          if (hiPkkInput > 0 && sph > 0) {
            haHiAuto = hiPkkInput / sph;
          } else if (hiKgInput > 0 && batasRencana > 0 && batasLuasHa > 0) {
            haHiAuto = (hiKgInput / batasRencana) * batasLuasHa;
          } else if (hiInput > 0 && modeSatuan != ModeSatuanBlok.pokok) {
            haHiAuto = hiInput;
          }
        }
        if (sisaHaPup.isFinite && haHiAuto > sisaHaPup) {
          haHiAuto = sisaHaPup;
        }
        hiHaPupukCtrl.text = haHiAuto.toStringAsFixed(2);
        efektHaHi = haHiAuto;

        final shiHaPupukBaru = batasLuasHa > 0
            ? (prevHaPupShi + haHiAuto).clamp(0.0, batasLuasHa)
            : (prevHaPupShi + haHiAuto);
        shiHaPupukCtrl.text = shiHaPupukBaru.toStringAsFixed(2);
      }

      final shiHaPupukEfektif = double.tryParse(
              shiHaPupukCtrl.text.replaceAll(',', '.').trim()) ??
          0.0;

      if (batasRencana > 0 && shiKgBaru > 0) {
        rasioCapaianBlok = (shiKgBaru / batasRencana).clamp(0.0, 1.0);
      } else if (batasLuasHa > 0 && shiHaPupukEfektif > 0) {
        rasioCapaianBlok = (shiHaPupukEfektif / batasLuasHa).clamp(0.0, 1.0);
      } else if (batasPokok > 0 && shiPkkBaru > 0) {
        rasioCapaianBlok = (shiPkkBaru / batasPokok).clamp(0.0, 1.0);
      }
    }

    for (var i = 0; i < materials.length; i++) {
      final m = materials[i];
      MasterMaterialDosis? matchedMbMat;
      if (mb != null) {
        for (final x in mb.materialList) {
          if (x.nama.toLowerCase() == m.nama.toLowerCase()) {
            matchedMbMat = x;
            break;
          }
        }
      }
      final dosisAktif = (matchedMbMat != null && matchedMbMat.dosis > 0)
          ? matchedMbMat.dosis
          : m.dosis;
      final basisAktif = matchedMbMat?.basisDosis ??
          (m.satuan.toLowerCase() == 'kg' && isPup ? 'Pokok' : 'Ha');

      final kebBaru = basisAktif.toLowerCase() == 'pokok'
          ? ((batasPokok > 0 ? batasPokok.toDouble() : batasRencana) * dosisAktif)
          : ((batasLuasHa > 0 ? batasLuasHa : batasRencana) * dosisAktif);

      final acuanHi = basisAktif.toLowerCase() == 'pokok'
          ? (isPup
              ? (math.max(0, pI(hiPkkCtrl.text))).toDouble()
              : (hiInput > 0 ? hiInput : efektHaHi))
          : (isPup ? efektHaHi : hiInput);

      final pakaiHiMentah = math.max(0.0, acuanHi * dosisAktif);

      final prevMat = _hitungKumulatifSebelumnya(
        pekerjaan: pekerjaan,
        blok: blok,
        batasRencana: batasRencana,
        batasLuasHa: batasLuasHa,
        batasPokok: batasPokok,
        namaMat: m.nama,
        batasKebutuhanMat: kebBaru,
        excludeId: excludeId,
      );
      final prevPakaiMat = prevMat['pakaiMat'] ?? 0.0;
      final sisaMatKuota =
          kebBaru > 0 ? math.max(0.0, kebBaru - prevPakaiMat) : double.infinity;

      final pakaiHiBaru = sisaMatKuota.isFinite
          ? pakaiHiMentah.clamp(0.0, sisaMatKuota)
          : pakaiHiMentah;

      final shiProporsional = kebBaru > 0
          ? (kebBaru * rasioCapaianBlok)
          : (prevPakaiMat + pakaiHiBaru);
      final pakaiShiBaru = kebBaru > 0
          ? math.max(prevPakaiMat + pakaiHiBaru, shiProporsional)
              .clamp(0.0, kebBaru)
          : (prevPakaiMat + pakaiHiBaru);

      materials[i] = m.copyWith(
        dosis: dosisAktif,
        kebutuhan: kebBaru,
        pakaiHi: pakaiHiBaru,
        pakaiShi: pakaiShiBaru,
      );
    }
  }

  Future<void> _lanjutkanLaporanKeTanggalBerikutnya() async {
    if (!await _pastikanBolehUbah(aksi: 'melanjutkan ke tanggal berikutnya')) {
      return;
    }
    await _saveData(showSnack: false);
    final nextDate = _tanggal.add(const Duration(days: 1));
    final nextKey = '$_afdeling|${_tglKey(nextDate)}';
    final nextTglStr = DateFormat('dd-MM-yyyy').format(nextDate);

    final existingNextRaw = _allByUnitDate[nextKey];
    final existingNext = (existingNextRaw is List)
        ? existingNextRaw
            .whereType<Map>()
            .map((e) =>
                MaterialBlokItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <MaterialBlokItem>[];

    final mapNextByKey = <String, MaterialBlokItem>{
      for (final x in existingNext) '${x.pekerjaan}|${x.blok.toUpperCase()}': x,
    };

    for (final src in _items) {
      final k = '${src.pekerjaan}|${src.blok.toUpperCase()}';
      final nextMatTamb = src.materialTambahan
          .map((m) => m.copyWith(
                pakaiHi: 0,
                pakaiShi: m.pakaiShiAman,
              ))
          .toList();

      final carried = MaterialBlokItem(
        id: '${src.pekerjaan}_${src.blok}_${nextDate.millisecondsSinceEpoch}',
        tanggal: nextTglStr,
        afdeling: src.afdeling,
        kemandoran: src.kemandoran,
        pekerjaan: src.pekerjaan,
        blok: src.blok,
        modeSatuan: src.modeSatuan,
        luasHa: src.luasHa,
        pokok: src.pokok,
        sph: src.sph,
        planBlok: src.planBlok,
        satuanPlan: src.satuanPlan,
        realisasiHi: 0,
        realisasiShi: src.realisasiShiAman,
        realisasiHiKg: 0,
        realisasiShiKg: src.realisasiShiKgAman,
        realisasiPokokHi: 0,
        realisasiPokokShi: src.realisasiPokokShiAman,
        realisasiHaPupukHi: 0,
        realisasiHaPupukShi: src.realisasiHaPupukShiAman,
        namaMaterial: src.namaMaterial,
        satuanMaterial: src.satuanMaterial,
        dosis: src.dosis,
        kebutuhanMaterial: src.kebutuhanEfektif,
        pakaiMaterialHi: 0,
        pakaiMaterialShi: src.pakaiMaterialShiAman,
        materialTambahan: nextMatTamb,
        extraValues: src.extraValues,
      );

      if (!mapNextByKey.containsKey(k)) {
        mapNextByKey[k] = carried;
      }
    }

    _allByUnitDate[nextKey] =
        mapNextByKey.values.map((e) => e.toJson()).toList();
    setState(() {
      _tanggal = nextDate;
      _items = mapNextByKey.values.toList();
      _hitungUlangShiBulanBerjalan(
        afdeling: _afdeling,
        tanggalAcuan: _tanggal,
      );
    });
    await _saveData(showSnack: false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF065F46),
          content: Text(
              'Laporan tersinkronisasi ke $nextTglStr (${_items.length} blok).'),
        ),
      );
    }
  }

  String _hitungSidikJariRemote(List<Map<String, dynamic>> payloads) {
    final normalized = payloads.map((raw) {
      final it = MaterialBlokItem.fromJson(raw);
      return '${it.id}|${it.afdeling}|${it.tanggal}|${it.pekerjaan}|${it.blok}|'
          '${it.realisasiHiAman.toStringAsFixed(2)}|${it.realisasiShiAman.toStringAsFixed(2)}|'
          '${it.realisasiHiKgAman.toStringAsFixed(2)}|${it.realisasiShiKgAman.toStringAsFixed(2)}|'
          '${it.pakaiMaterialHiAman.toStringAsFixed(2)}|${it.pakaiMaterialShiAman.toStringAsFixed(2)}|'
          '${it.materialTambahan.length}';
    }).toList()
      ..sort();
    return normalized.join(';;');
  }

  void _terapkanDataRemoteKeAplikasi(List<Map<String, dynamic>> remotePayloads) {
    if (remotePayloads.isEmpty) return;

    final Map<String, Map<String, MaterialBlokItem>> groupedByUd = {};
    for (final raw in remotePayloads) {
      try {
        final parsed = MaterialBlokItem.fromJson(raw);
        if (parsed.blok.trim().isEmpty) continue;
        final unit = parsed.afdeling.trim().isNotEmpty
            ? parsed.afdeling.trim()
            : _afdeling;
        final dt = _parseTanggalItem(parsed.tanggal) ?? _tanggal;
        final tKey = _tglKey(dt);
        final udKey = '$unit|$tKey';

        groupedByUd.putIfAbsent(udKey, () {
          final existingList = _allByUnitDate[udKey];
          final mapInit = <String, MaterialBlokItem>{};
          if (existingList is List) {
            for (final ex in existingList) {
              if (ex is Map) {
                final exItem =
                    MaterialBlokItem.fromJson(Map<String, dynamic>.from(ex));
                final exKey = exItem.id.isNotEmpty
                    ? exItem.id
                    : '${exItem.pekerjaan}_${exItem.blok.toUpperCase()}';
                mapInit[exKey] = exItem;
              }
            }
          }
          return mapInit;
        });

        final itemKey = parsed.id.isNotEmpty
            ? parsed.id
            : '${parsed.pekerjaan}_${parsed.blok.toUpperCase()}';
        groupedByUd[udKey]![itemKey] = parsed;
      } catch (_) {}
    }

    groupedByUd.forEach((udKey, itemMap) {
      _allByUnitDate[udKey] =
          itemMap.values.map((e) => e.toJson()).toList();
    });

    final aktifKey = '$_afdeling|${_tglKey(_tanggal)}';
    final aktifRaw = _allByUnitDate[aktifKey];
    if (aktifRaw is List) {
      _items = aktifRaw
          .whereType<Map>()
          .map((e) => MaterialBlokItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    _hitungUlangShiBulanBerjalan(
      afdeling: _afdeling,
      tanggalAcuan: _tanggal,
    );
  }

  Future<void> _mulaiRealtimeMonitor({bool silent = true}) async {
    if (_isRealtimePolling || _isSyncingCloud) return;
    final endpoint = _cloudConfig.endpointUrl.trim().isNotEmpty
        ? _cloudConfig.endpointUrl.trim()
        : CloudMaterialSync.endpointUrl;
    if (endpoint.isEmpty) return;

    _isRealtimePolling = true;
    try {
      final remotePayloads = await CloudMaterialSync.syncBidirectional(
        localRecords: _items,
        apiKey: _supabaseAnonKey,
        url: endpoint,
      );
      if (remotePayloads.isEmpty) return;

      final fp = _hitungSidikJariRemote(remotePayloads);
      if (fp == _lastRemoteFingerprint) return;

      _lastRemoteFingerprint = fp;
      setState(() {
        _terapkanDataRemoteKeAplikasi(remotePayloads);
        _cloudConfig = _cloudConfig.copyWith(
          endpointUrl: endpoint,
          lastSyncedAt: DateFormat('dd-MM-yyyy HH:mm:ss').format(DateTime.now()),
        );
      });
      await _saveData(showSnack: false);

      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFF065F46),
            content: Text('Pembaruan data real-time diterima dari tim.'),
          ),
        );
      }
    } catch (_) {
      // Abaikan error jaringan latar belakang agar tetap offline-first
    } finally {
      _isRealtimePolling = false;
    }
  }

  Future<void> _sinkronkanKeCloud({bool pullFirst = false}) async {
    if (_isSyncingCloud) return;
    final endpoint = _cloudConfig.endpointUrl.trim().isNotEmpty
        ? _cloudConfig.endpointUrl.trim()
        : CloudMaterialSync.endpointUrl;
    setState(() => _isSyncingCloud = true);

    try {
      await _saveData(showSnack: false);
      final remotePayloads = await CloudMaterialSync.syncBidirectional(
        localRecords: _items,
        apiKey: _supabaseAnonKey,
        url: endpoint,
      );

      if (pullFirst && remotePayloads.isNotEmpty) {
        _terapkanDataRemoteKeAplikasi(remotePayloads);
        _lastRemoteFingerprint = _hitungSidikJariRemote(remotePayloads);
      }

      _cloudConfig = _cloudConfig.copyWith(
        endpointUrl: endpoint,
        lastSyncedAt: DateFormat('dd-MM-yyyy HH:mm').format(DateTime.now()),
      );
      await _saveData(showSnack: false);
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF065F46),
            content: Text('Sync Cloud berhasil (${_items.length} blok).'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red,
            content: Text('Gagal sinkron Cloud: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncingCloud = false);
    }
  }

  Map<String, double> _ringkasanPekerjaan(String pekerjaan) {
    final rows = _listByPekerjaan(pekerjaan);
    double luas = 0,
        pokok = 0,
        plan = 0,
        hi = 0,
        shi = 0,
        sisaHa = 0,
        hiKg = 0,
        shiKg = 0,
        pokokHi = 0,
        pokokShi = 0,
        haPupukHi = 0,
        haPupukShi = 0,
        keb = 0,
        pakaiHi = 0,
        pakaiShi = 0,
        sisaMat = 0;
    int totalTk = 0;

    for (final r in rows) {
      luas += r.luasEfektif;
      pokok += r.pokok.toDouble();
      plan += r.planBlok > 0 ? r.planBlok : r.luasEfektif;
      hi += r.realisasiHiAman;
      shi += r.realisasiShiAman;
      sisaHa += r.sisaHa;
      hiKg += r.realisasiHiKgAman;
      shiKg += r.realisasiShiKgAman;
      pokokHi += r.realisasiPokokHiAman.toDouble();
      pokokShi += r.realisasiPokokShiAman.toDouble();
      haPupukHi += r.realisasiHaPupukHiAman;
      haPupukShi += r.realisasiHaPupukShiAman;
      totalTk += r.jumlahTk;

      keb += r.kebutuhanEfektif;
      pakaiHi += r.pakaiMaterialHiAman;
      pakaiShi += r.pakaiMaterialShiAman;
      sisaMat += r.sisaMaterial;

      for (final m in r.materialTambahan) {
        keb += m.kebutuhanEfektif;
        pakaiHi += m.pakaiHiAman;
        pakaiShi += m.pakaiShiAman;
        sisaMat += m.sisaMaterial;
      }
    }

    final isPupuk = pekerjaan.toLowerCase().contains('pupuk');
    final acuanLuas = luas > 0 ? luas : plan;
    final capaiLuas = isPupuk ? haPupukShi : shi;
    final pctLuas = acuanLuas > 0
        ? ((capaiLuas / acuanLuas) * 100.0).clamp(0.0, 100.0)
        : 0.0;

    final pctMat =
        keb > 0 ? ((pakaiShi / keb) * 100.0).clamp(0.0, 100.0) : 0.0;

    final hiHaEfektif = isPupuk ? haPupukHi : hi;
    final outHaPerTk = totalTk > 0 ? (hiHaEfektif / totalTk) : 0.0;
    final outKgPerTk = (totalTk > 0 && isPupuk) ? (hiKg / totalTk) : 0.0;

    return {
      'luas': luas,
      'pokok': pokok,
      'plan': plan,
      'hi': hi,
      'shi': shi,
      'sisaHa': sisaHa,
      'hiKg': hiKg,
      'shiKg': shiKg,
      'pokokHi': pokokHi,
      'pokokShi': pokokShi,
      'haPupukHi': haPupukHi,
      'haPupukShi': haPupukShi,
      'totalTk': totalTk.toDouble(),
      'outputHaPerTk': outHaPerTk,
      'outputKgPerTk': outKgPerTk,
      'kebutuhan': keb,
      'pakaiHi': pakaiHi,
      'pakaiShi': pakaiShi,
      'totalPakai': pakaiShi,
      'sisaMaterial': sisaMat,
      'persenLuas': pctLuas,
      'persenMaterial': pctMat,
      'persen': pctLuas,
    };
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      _allByUnitDate = {};
      _items = [];

      if (raw != null && raw.isNotEmpty) {
        final root = jsonDecode(raw) as Map<String, dynamic>;
        if (root['cloudConfig'] is Map) {
          _cloudConfig = CloudSyncConfig.fromJson(
              Map<String, dynamic>.from(root['cloudConfig'] as Map));
          _isHostUnlocked = !_cloudConfig.lockedByHost;
        }
        if (root['afdelingList'] is List) {
          final aList = (root['afdelingList'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toSet()
              .toList();
          if (aList.isNotEmpty) _afdelingList = aList;
        }
        if (root['kemandoranList'] is List) {
          final kList = (root['kemandoranList'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toSet()
              .toList();
          if (kList.isNotEmpty) _kemandoranList = kList;
        }
        if (root['afdeling'] is String &&
            (root['afdeling'] as String).trim().isNotEmpty &&
            widget.initialUnit == null) {
          _afdeling = (root['afdeling'] as String).trim();
        }
        if (root['kemandoran'] is String &&
            (root['kemandoran'] as String).trim().isNotEmpty) {
          _kemandoran = (root['kemandoran'] as String).trim();
        }
        if (!_afdelingList.contains(_afdeling)) _afdelingList.add(_afdeling);
        if (!_kemandoranList.contains(_kemandoran)) {
          _kemandoranList.add(_kemandoran);
        }

        if (root['kolomTambahan'] is List) {
          _kolomTambahan = (root['kolomTambahan'] as List)
              .whereType<Map>()
              .map((e) =>
                  MaterialKolomDef.fromJson(Map<String, dynamic>.from(e)))
              .where((e) => e.key.isNotEmpty && e.label.isNotEmpty)
              .toList();
        }
        if (root['masterJenisKerja'] is Map) {
          (root['masterJenisKerja'] as Map).forEach((k, v) {
            if (v is Map) {
              _masterJenisKerja[k.toString()] =
                  MasterJenisKerjaConfig.fromJson(
                      Map<String, dynamic>.from(v));
            }
          });
        }
        if (root['masterBlokKerja'] is List) {
          _masterBlokKerja = (root['masterBlokKerja'] as List)
              .whereType<Map>()
              .map((e) =>
                  MasterBlokKerja.fromJson(Map<String, dynamic>.from(e)))
              .where((e) => e.kodeBlok.isNotEmpty)
              .toList();
        }
        if (root['byUnitDate'] is Map) {
          _allByUnitDate =
              Map<String, dynamic>.from(root['byUnitDate'] as Map);
          _hitungUlangShiBulanBerjalan(
            afdeling: _afdeling,
            tanggalAcuan: _tanggal,
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveData({bool showSnack = false}) async {
    final prefs = await SharedPreferences.getInstance();
    _allByUnitDate['$_afdeling|${_tglKey()}'] =
        _items.map((e) => e.toJson()).toList();
    _hitungUlangShiBulanBerjalan(
      afdeling: _afdeling,
      tanggalAcuan: _tanggal,
    );

    final root = <String, dynamic>{
      'cloudConfig': _cloudConfig.toJson(),
      'afdeling': _afdeling,
      'kemandoran': _kemandoran,
      'afdelingList': _afdelingList,
      'kemandoranList': _kemandoranList,
      'kolomTambahan': _kolomTambahan.map((e) => e.toJson()).toList(),
      'masterJenisKerja':
          _masterJenisKerja.map((k, v) => MapEntry(k, v.toJson())),
      'masterBlokKerja': _masterBlokKerja.map((e) => e.toJson()).toList(),
      'byUnitDate': _allByUnitDate,
    };

    await prefs.setString(_storageKey, jsonEncode(root));
    final ep = _cloudConfig.endpointUrl.trim().isNotEmpty
        ? _cloudConfig.endpointUrl.trim()
        : CloudMaterialSync.endpointUrl;
    if (ep.isNotEmpty && !_isSyncingCloud && !_isRealtimePolling) {
      unawaited(
        CloudMaterialSync.syncBidirectional(
          localRecords: _items,
          apiKey: _supabaseAnonKey,
          url: ep,
        ).then((_) {
          _lastRemoteFingerprint = _hitungSidikJariRemote(
              _items.map((e) => e.toJson()).toList());
        }).catchError((_) {}),
      );
    }
    if (showSnack && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFF065F46),
          content: Text('Data master & realisasi tersimpan.'),
        ),
      );
    }
  }

  Future<void> _dialogCloudDanKunciHost() async {
    final urlCtrl = TextEditingController(text: _cloudConfig.endpointUrl);
    final wsCtrl = TextEditingController(text: _cloudConfig.workspaceId);
    final hostNameCtrl = TextEditingController(text: _cloudConfig.hostName);
    final pinCtrl = TextEditingController(text: _cloudConfig.hostPin);
    bool lockAktif = _cloudConfig.lockedByHost;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setModal) => AlertDialog(
          title: const Text('Sinkronisasi Cloud & Kunci Host',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Endpoint URL Cloud (HTTPS)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: wsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'ID Workspace / Kebun',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: hostNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Host',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'PIN Host (Kunci Edit)',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Kunci Data oleh Host',
                      style:
                          TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    lockAktif
                        ? 'Perubahan data/master memerlukan PIN Host'
                        : 'Mode terbuka untuk tim lapangan',
                    style: const TextStyle(fontSize: 11),
                  ),
                  value: lockAktif,
                  onChanged: (v) => setModal(() => lockAktif = v),
                ),
                if (_cloudConfig.lastSyncedAt.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Terakhir sinkron: ${_cloudConfig.lastSyncedAt}',
                      style:
                          const TextStyle(fontSize: 11, color: Colors.black54),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal')),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Simpan')),
          ],
        ),
      ),
    );

    if (ok != true) return;
    setState(() {
      _cloudConfig = _cloudConfig.copyWith(
        endpointUrl: urlCtrl.text.trim(),
        workspaceId:
            wsCtrl.text.trim().isEmpty ? 'KENCANA_OPS_MAIN' : wsCtrl.text.trim(),
        hostName: hostNameCtrl.text.trim().isEmpty
            ? 'Host Asisten'
            : hostNameCtrl.text.trim(),
        hostPin: pinCtrl.text.trim().isEmpty ? '1234' : pinCtrl.text.trim(),
        lockedByHost: lockAktif,
      );
      _isHostUnlocked = !lockAktif;
    });
    await _saveData(showSnack: true);
  }

  Future<void> _dialogMasterPerJenisKerja() async {
    if (!await _pastikanBolehUbah(aksi: 'mengubah master jenis kerja')) {
      return;
    }
    String pekDipilih = _activePekerjaan;
    String kemDipilih = _kemandoranList.contains(_kemandoran)
        ? _kemandoran
        : (_kemandoranList.isNotEmpty ? _kemandoranList.first : 'Kemandoran 1');

    final kemBaruCtrl = TextEditingController();
    final blokKodeCtrl = TextEditingController();
    final luasHaCtrl = TextEditingController();
    final pokokCtrl = TextEditingController(text: '0');
    final rencanaCtrl = TextEditingController();
    final satuanRenCtrl = TextEditingController();

    final matNamaCtrl = TextEditingController();
    final matSatCtrl = TextEditingController(text: 'L');
    final matDosisCtrl = TextEditingController(text: '0');
    String matBasis = 'Ha';

    double pD(String s) => double.tryParse(s.replaceAll(',', '.').trim()) ?? 0;
    int pI(String s) =>
        int.tryParse(s.replaceAll(RegExp(r'[^0-9-]'), '')) ?? 0;

    MasterJenisKerjaConfig cfgAktif() => _masterJenisKerja[pekDipilih] ??
        MasterJenisKerjaConfig(
          namaPekerjaan: pekDipilih,
          defaultModeSatuan: ModeSatuanBlok.ha,
          defaultSatuanRencana: 'Ha',
          defaultMaterials: const [],
        );

    ModeSatuanBlok modeAktif = cfgAktif().defaultModeSatuan;
    satuanRenCtrl.text = cfgAktif().defaultSatuanRencana;

    List<MasterMaterialDosis> draftMaterials = cfgAktif()
        .defaultMaterials
        .map((m) => m.copyWith())
        .toList();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setModal) {
          final cfg = cfgAktif();
          final blokDiJenisIni = _masterBlokKerja
              .where((b) => b.afdeling == _afdeling && b.pekerjaan == pekDipilih)
              .toList();

          return AlertDialog(
            title: const Text(
              'Master Jenis Kerja, Kemandoran, Blok & Material',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<String>(
                      value: pekDipilih,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Jenis Kerja',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _jenisPekerjaan
                          .map((jp) => DropdownMenuItem(
                              value: jp,
                              child: Text(jp,
                                  style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold))))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setModal(() {
                          pekDipilih = v;
                          final c = cfgAktif();
                          final isPupSel = v.toLowerCase().contains('pupuk');
                          modeAktif = isPupSel ? ModeSatuanBlok.pokok : c.defaultModeSatuan;
                          satuanRenCtrl.text = isPupSel ? 'Kg' : c.defaultSatuanRencana;
                          draftMaterials = c.defaultMaterials
                              .map((m) => m.copyWith())
                              .toList();
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    const Text('Data Kemandoran',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF064E3B))),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: kemDipilih,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Pilih Kemandoran',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            items: _kemandoranList
                                .map((k) => DropdownMenuItem(
                                    value: k,
                                    child: Text(k,
                                        style: const TextStyle(fontSize: 12))))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setModal(() => kemDipilih = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: kemBaruCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Tambah Kemandoran',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Simpan Kemandoran Baru',
                          onPressed: () async {
                            final nm = kemBaruCtrl.text.trim();
                            if (nm.isEmpty) return;
                            setModal(() {
                              if (!_kemandoranList.contains(nm)) {
                                _kemandoranList.add(nm);
                              }
                              kemDipilih = nm;
                              _kemandoran = nm;
                            });
                            if (mounted) setState(() {});
                            kemBaruCtrl.clear();
                            await _saveData(showSnack: true);
                          },
                          icon: const Icon(Icons.add_circle,
                              color: Color(0xFF065F46)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text('Opsi Blok (Ha / Pokok / Keduanya) & Rencana',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF064E3B))),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<ModeSatuanBlok>(
                      value: modeAktif,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Satuan Blok',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: ModeSatuanBlok.values
                          .map((m) => DropdownMenuItem(
                                value: m,
                                child: Text(modeSatuanBlokLabel(m),
                                    style: const TextStyle(fontSize: 12)),
                              ))
                          .toList(),
                      onChanged: (m) {
                        if (m == null) return;
                        setModal(() {
                          modeAktif = m;
                          satuanRenCtrl.text =
                              m == ModeSatuanBlok.pokok ? 'Pokok' : 'Ha';
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: blokKodeCtrl,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: 'Kode Blok',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (modeAktif == ModeSatuanBlok.ha ||
                            modeAktif == ModeSatuanBlok.haDanPokok)
                          Expanded(
                            child: TextField(
                              controller: luasHaCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Luas (Ha)',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (modeAktif == ModeSatuanBlok.pokok ||
                        modeAktif == ModeSatuanBlok.haDanPokok) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: pokokCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Jumlah Pokok',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: rencanaCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Rencana Pekerjaan',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 92,
                          child: TextField(
                            controller: satuanRenCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Satuan',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                        'Data Material 1, 2, 3 + Tambah Material & Dosis',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF064E3B))),
                    const SizedBox(height: 6),
                    ...draftMaterials.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final mat = entry.value;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        color: const Color(0xFFF8FAFC),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Material ${idx + 1}: ${mat.nama}',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      'Dosis: ${_fmtNum(mat.dosis)} ${mat.satuan} / ${mat.basisDosis}',
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFFB45309)),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.delete_outline,
                                    color: Colors.red, size: 18),
                                onPressed: () => setModal(
                                    () => draftMaterials.removeAt(idx)),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    TextField(
                      controller: matNamaCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama Material',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: matDosisCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Dosis',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 72,
                          child: TextField(
                            controller: matSatCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Satuan',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 86,
                          child: DropdownButtonFormField<String>(
                            value: matBasis,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Basis',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'Ha', child: Text('Ha')),
                              DropdownMenuItem(
                                  value: 'Pokok', child: Text('Pokok')),
                            ],
                            onChanged: (v) {
                              if (v != null) setModal(() => matBasis = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: () {
                        final nm = matNamaCtrl.text.trim();
                        if (nm.isEmpty) return;
                        setModal(() {
                          draftMaterials.add(
                            MasterMaterialDosis(
                              id: 'md_${DateTime.now().millisecondsSinceEpoch}_${draftMaterials.length}',
                              nama: nm,
                              satuan: matSatCtrl.text.trim().isEmpty
                                  ? 'L'
                                  : matSatCtrl.text.trim(),
                              dosis: pD(matDosisCtrl.text),
                              basisDosis: matBasis,
                            ),
                          );
                        });
                        matNamaCtrl.clear();
                        matDosisCtrl.text = '0';
                      },
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Tambah Material + Dosis'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final satRen = satuanRenCtrl.text.trim().isEmpty
                                  ? (modeAktif == ModeSatuanBlok.pokok
                                      ? 'Pokok'
                                      : 'Ha')
                                  : satuanRenCtrl.text.trim();
                              setModal(() {
                                _masterJenisKerja[pekDipilih] = cfg.copyWith(
                                  defaultModeSatuan: modeAktif,
                                  defaultSatuanRencana: satRen,
                                  defaultMaterials: draftMaterials
                                      .map((m) => m.copyWith())
                                      .toList(),
                                );
                                _kemandoran = kemDipilih;
                              });
                              if (mounted) setState(() {});
                              await _saveData(showSnack: true);
                            },
                            icon: const Icon(Icons.settings_suggest, size: 16),
                            label: const Text('Simpan Default',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final kd = blokKodeCtrl.text.trim().toUpperCase();
                              if (kd.isEmpty) return;
                              final haVal = pD(luasHaCtrl.text);
                              final pkkVal = pI(pokokCtrl.text);
                              final satRen = satuanRenCtrl.text.trim().isEmpty
                                  ? (modeAktif == ModeSatuanBlok.pokok
                                      ? 'Pokok'
                                      : 'Ha')
                                  : satuanRenCtrl.text.trim();
                              final renVal = rencanaCtrl.text.trim().isEmpty
                                  ? (modeAktif == ModeSatuanBlok.pokok
                                      ? pkkVal.toDouble()
                                      : haVal)
                                  : pD(rencanaCtrl.text);

                              final baruBlok = MasterBlokKerja(
                                id: 'mbk_${_afdeling}_${pekDipilih}_$kd',
                                afdeling: _afdeling,
                                kemandoran: kemDipilih,
                                pekerjaan: pekDipilih,
                                kodeBlok: kd,
                                modeSatuan: modeAktif,
                                luasHa: haVal,
                                pokok: pkkVal,
                                rencanaPekerjaan: renVal,
                                satuanRencana: satRen,
                                materialList: draftMaterials
                                    .map((m) => m.copyWith())
                                    .toList(),
                              );

                              setModal(() {
                                _masterJenisKerja[pekDipilih] = cfg.copyWith(
                                  defaultModeSatuan: modeAktif,
                                  defaultSatuanRencana: satRen,
                                  defaultMaterials: draftMaterials
                                      .map((m) => m.copyWith())
                                      .toList(),
                                );
                                _kemandoran = kemDipilih;
                                final idx = _masterBlokKerja.indexWhere((x) =>
                                    x.afdeling == baruBlok.afdeling &&
                                    x.pekerjaan == baruBlok.pekerjaan &&
                                    x.kodeBlok == baruBlok.kodeBlok);
                                if (idx >= 0) {
                                  _masterBlokKerja[idx] = baruBlok;
                                } else {
                                  _masterBlokKerja.add(baruBlok);
                                }
                              });
                              if (mounted) setState(() {});
                              blokKodeCtrl.clear();
                              luasHaCtrl.clear();
                              pokokCtrl.clear();
                              rencanaCtrl.clear();
                              await _saveData(showSnack: true);
                            },
                            icon: const Icon(Icons.save, size: 16),
                            label: const Text('Simpan Blok',
                                style: TextStyle(fontSize: 11.5)),
                          ),
                        ),
                      ],
                    ),
                    const Divider(),
                    ...blokDiJenisIni.map((b) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Blok ${b.kodeBlok} • ${b.kemandoran} (${modeSatuanBlokLabel(b.modeSatuan)})',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'Ha: ${_fmtNum(b.luasHa)} | Pokok: ${_fmtInt(b.pokok)} | Rencana: ${_fmtNum(b.rencanaEfektif)} ${b.satuanRencana} | Mat: ${b.materialList.length}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.red, size: 18),
                            onPressed: () async {
                              setModal(() => _masterBlokKerja.remove(b));
                              if (mounted) setState(() {});
                              await _saveData();
                            },
                          ),
                        )),
                  ],
                ),
              ),
            ),
            actions: [
              ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Tutup')),
            ],
          );
        },
      ),
    );
  }

  Future<void> _dialogFormBlokMenyesuaikanMaster({
    MaterialBlokItem? existing,
  }) async {
    if (!await _pastikanBolehUbah(
        aksi: existing == null ? 'menambah realisasi' : 'mengedit realisasi')) {
      return;
    }

    String pek = existing?.pekerjaan ?? _activePekerjaan;
    bool isPupuk = pek.toLowerCase().contains('pupuk');

    MasterJenisKerjaConfig cfg = _masterJenisKerja[pek] ??
        MasterJenisKerjaConfig(
          namaPekerjaan: pek,
          defaultModeSatuan: ModeSatuanBlok.ha,
          defaultSatuanRencana: 'Ha',
          defaultMaterials: const [],
        );

    ModeSatuanBlok modeSatuan = existing?.modeSatuan ?? cfg.defaultModeSatuan;
    String kem = (existing?.kemandoran ?? '').isNotEmpty
        ? existing!.kemandoran
        : _kemandoran;

    final blokCtrl = TextEditingController(text: existing?.blok ?? '');
    final luasHaCtrl = TextEditingController(
        text: existing != null ? existing.luasHa.toString() : '');
    final pokokCtrl = TextEditingController(
        text: existing != null ? existing.pokok.toString() : '0');
    final sphCtrl = TextEditingController(
        text: existing != null && existing.sph > 0
            ? existing.sph.toString()
            : '136');
    final rencanaCtrl = TextEditingController(
        text: existing != null ? existing.planBlok.toString() : '');
    final satuanRenCtrl = TextEditingController(
        text: existing?.satuanPlan ?? cfg.defaultSatuanRencana);

    final hiCtrl = TextEditingController(
        text: existing != null
            ? existing.realisasiHiAman.toStringAsFixed(2)
            : '0.00');
    final shiCtrl = TextEditingController(
        text: existing != null
            ? existing.realisasiShiAman.toStringAsFixed(2)
            : '0.00');
    final hiKgCtrl = TextEditingController(
        text: existing != null
            ? existing.realisasiHiKgAman.toStringAsFixed(2)
            : '0.00');
    final shiKgCtrl = TextEditingController(
        text: existing != null
            ? existing.realisasiShiKgAman.toStringAsFixed(2)
            : '0.00');
    final hiPkkCtrl = TextEditingController(
        text: existing != null ? existing.realisasiPokokHiAman.toString() : '0');
    final shiPkkCtrl = TextEditingController(
        text:
            existing != null ? existing.realisasiPokokShiAman.toString() : '0');
    final hiHaPupukCtrl = TextEditingController(
        text: existing != null
            ? existing.realisasiHaPupukHiAman.toStringAsFixed(2)
            : '0.00');
    final shiHaPupukCtrl = TextEditingController(
        text: existing != null
            ? existing.realisasiHaPupukShiAman.toStringAsFixed(2)
            : '0.00');
    final tkCtrl = TextEditingController(
        text: existing != null && existing.jumlahTk > 0
            ? existing.jumlahTk.toString()
            : '');

    List<MaterialTambahanItem> inputMaterials = existing != null
        ? [
            MaterialTambahanItem(
              id: 'mat_utama_${existing.id}',
              nama: existing.namaMaterial,
              satuan: existing.satuanMaterial,
              dosis: existing.dosis,
              kebutuhan: existing.kebutuhanEfektif,
              pakaiHi: existing.pakaiMaterialHiAman,
              pakaiShi: existing.pakaiMaterialShiAman,
            ),
            ...existing.materialTambahan.map((m) => m.copyWith()),
          ]
        : cfg.defaultMaterials
            .map((m) => MaterialTambahanItem(
                  id: 'mat_${m.id}',
                  nama: m.nama,
                  satuan: m.satuan,
                  dosis: m.dosis,
                  kebutuhan: 0,
                  pakaiHi: 0,
                  pakaiShi: 0,
                ))
            .toList();

    double pD(String s) => double.tryParse(s.replaceAll(',', '.').trim()) ?? 0;
    int pI(String s) =>
        int.tryParse(s.replaceAll(RegExp(r'[^0-9-]'), '')) ?? 0;

    void sinkronOtomatis() {
      isPupuk = pek.toLowerCase().contains('pupuk');
      _sinkronkanDariRealisasiHi(
        pekerjaan: pek,
        blok: blokCtrl.text.trim(),
        modeSatuan: modeSatuan,
        luasHa: pD(luasHaCtrl.text),
        pokok: pI(pokokCtrl.text),
        sph: pD(sphCtrl.text),
        rencana: pD(rencanaCtrl.text),
        hiCtrl: hiCtrl,
        shiCtrl: shiCtrl,
        hiKgCtrl: hiKgCtrl,
        shiKgCtrl: shiKgCtrl,
        hiPkkCtrl: hiPkkCtrl,
        shiPkkCtrl: shiPkkCtrl,
        hiHaPupukCtrl: hiHaPupukCtrl,
        shiHaPupukCtrl: shiHaPupukCtrl,
        materials: inputMaterials,
        excludeId: existing?.id,
      );
    }

    void terapkanMasterBlok(MasterBlokKerja mb, StateSetter setModal) {
      setModal(() {
        kem = mb.kemandoran.isNotEmpty ? mb.kemandoran : kem;
        blokCtrl.text = mb.kodeBlok;
        final isPupMb = pek.toLowerCase().contains('pupuk');
        modeSatuan = isPupMb ? ModeSatuanBlok.pokok : mb.modeSatuan;
        luasHaCtrl.text = mb.luasHa.toString();
        pokokCtrl.text = mb.pokok.toString();
        final renMb = isPupMb
            ? (mb.rencanaEfektif > 0
                ? mb.rencanaEfektif
                : (mb.pokok > 0 && mb.materialList.isNotEmpty
                    ? mb.pokok * mb.materialList.first.dosis
                    : mb.rencanaEfektif))
            : mb.rencanaEfektif;
        rencanaCtrl.text = renMb.toString();
        satuanRenCtrl.text = isPupMb ? 'Kg' : mb.satuanRencana;
        inputMaterials = mb.materialList
            .map((m) => MaterialTambahanItem(
                  id: 'mat_${mb.kodeBlok}_${m.id}',
                  nama: m.nama,
                  satuan: m.satuan,
                  dosis: m.dosis,
                  kebutuhan: 0,
                  pakaiHi: 0,
                  pakaiShi: 0,
                ))
            .toList();
        sinkronOtomatis();
      });
    }

    Future<void> tambahMaterialManual(
        StateSetter setModal, BuildContext innerCtx) async {
      final nCtrl = TextEditingController();
      final sCtrl = TextEditingController(
          text: modeSatuan == ModeSatuanBlok.pokok ? 'Kg' : 'L');
      final dCtrl = TextEditingController(text: '0');

      final ok = await showDialog<bool>(
        context: innerCtx,
        builder: (dCtx) => AlertDialog(
          title: const Text('Tambah Material + Dosis',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Material',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: dCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Dosis',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 82,
                    child: TextField(
                      controller: sCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Satuan',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dCtx, false),
                child: const Text('Batal')),
            ElevatedButton(
                onPressed: () => Navigator.pop(dCtx, true),
                child: const Text('Tambah')),
          ],
        ),
      );

      if (ok != true || nCtrl.text.trim().isEmpty) return;
      setModal(() {
        inputMaterials.add(
          MaterialTambahanItem(
            id: 'mat_man_${DateTime.now().millisecondsSinceEpoch}',
            nama: nCtrl.text.trim(),
            satuan: sCtrl.text.trim().isEmpty ? 'L' : sCtrl.text.trim(),
            dosis: pD(dCtrl.text),
            kebutuhan: 0,
            pakaiHi: 0,
            pakaiShi: 0,
          ),
        );
        sinkronOtomatis();
      });
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setModal) {
          final blokMasterTersedia = _masterBlokKerja
              .where((b) => b.afdeling == _afdeling && b.pekerjaan == pek)
              .toList();

          return AlertDialog(
            title: Text(
              existing == null
                  ? 'Input Realisasi (Auto dari HI) — $pek'
                  : 'Edit — ${existing.blok}',
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    value: pek,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Jenis Kerja',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: _jenisPekerjaan
                        .map((jp) => DropdownMenuItem(
                            value: jp,
                            child: Text(jp,
                                style: const TextStyle(fontSize: 12))))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setModal(() {
                        pek = v;
                        isPupuk = v.toLowerCase().contains('pupuk');
                        cfg = _masterJenisKerja[pek] ?? cfg;
                        modeSatuan = isPupuk ? ModeSatuanBlok.pokok : cfg.defaultModeSatuan;
                        satuanRenCtrl.text = isPupuk ? 'Kg' : cfg.defaultSatuanRencana;
                        inputMaterials = cfg.defaultMaterials
                            .map((m) => MaterialTambahanItem(
                                  id: 'mat_${m.id}',
                                  nama: m.nama,
                                  satuan: m.satuan,
                                  dosis: m.dosis,
                                  kebutuhan: 0,
                                  pakaiHi: 0,
                                  pakaiShi: 0,
                                ))
                            .toList();
                        sinkronOtomatis();
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _kemandoranList.contains(kem)
                        ? kem
                        : (_kemandoranList.isNotEmpty
                            ? _kemandoranList.first
                            : 'Kemandoran 1'),
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Kemandoran',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: _kemandoranList
                        .map((k) => DropdownMenuItem(
                            value: k,
                            child: Text(k,
                                style: const TextStyle(fontSize: 12))))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModal(() => kem = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  if (blokMasterTersedia.isNotEmpty) ...[
                    DropdownButtonFormField<MasterBlokKerja>(
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pilih Blok dari Master Kerja',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: blokMasterTersedia
                          .map((mb) => DropdownMenuItem(
                                value: mb,
                                child: Text(
                                  '${mb.kodeBlok} • Rencana ${_fmtNum(mb.rencanaEfektif)} ${mb.satuanRencana}',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ))
                          .toList(),
                      onChanged: (mb) {
                        if (mb != null) terapkanMasterBlok(mb, setModal);
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextField(
                    controller: blokCtrl,
                    textCapitalization: TextCapitalization.characters,
                    onChanged: (_) => setModal(sinkronOtomatis),
                    decoration: const InputDecoration(
                      labelText: 'Kode Blok',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (modeSatuan == ModeSatuanBlok.ha ||
                      modeSatuan == ModeSatuanBlok.haDanPokok) ...[
                    TextField(
                      controller: luasHaCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setModal(sinkronOtomatis),
                      decoration: const InputDecoration(
                        labelText: 'Luas Blok (Ha)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (modeSatuan == ModeSatuanBlok.pokok ||
                      modeSatuan == ModeSatuanBlok.haDanPokok) ...[
                    TextField(
                      controller: pokokCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setModal(sinkronOtomatis),
                      decoration: const InputDecoration(
                        labelText: 'Jumlah Pokok',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: rencanaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (_) => setModal(sinkronOtomatis),
                          decoration: const InputDecoration(
                            labelText: 'Rencana Pekerjaan',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: satuanRenCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Satuan',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (!isPupuk) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: hiCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            onChanged: (_) => setModal(sinkronOtomatis),
                            decoration: InputDecoration(
                              labelText:
                                  'Isi Realisasi HI (${satuanRenCtrl.text})',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: shiCtrl,
                            readOnly: true,
                            decoration: InputDecoration(
                              labelText:
                                  'SHI Otomatis (${satuanRenCtrl.text})',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: hiKgCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            onChanged: (_) => setModal(sinkronOtomatis),
                            decoration: InputDecoration(
                              labelText: 'Isi Kg HI',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: shiKgCtrl,
                            readOnly: true,
                            decoration: InputDecoration(
                              labelText: 'SHI Kg (Auto)',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: hiPkkCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setModal(sinkronOtomatis),
                            decoration: InputDecoration(
                              labelText: 'Isi Pokok HI',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: shiPkkCtrl,
                            readOnly: true,
                            decoration: InputDecoration(
                              labelText: 'SHI Pokok (Auto)',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: hiHaPupukCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            onChanged: (_) => setModal(sinkronOtomatis),
                            decoration: InputDecoration(
                              labelText: 'Ha HI (Auto/Isi)',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: shiHaPupukCtrl,
                            readOnly: true,
                            decoration: InputDecoration(
                              labelText: 'SHI Ha (Auto)',
                              isDense: true,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox(
                        width: 115,
                        child: TextField(
                          controller: tkCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setModal(() {}),
                          decoration: const InputDecoration(
                            labelText: 'TK (Orang)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Builder(
                          builder: (_) {
                            final jmlTk = pI(tkCtrl.text);
                            final haHiVal = isPupuk
                                ? pD(hiHaPupukCtrl.text)
                                : pD(hiCtrl.text);
                            final kgHiVal = pD(hiKgCtrl.text);
                            final outHa =
                                jmlTk > 0 ? (haHiVal / jmlTk) : 0.0;
                            final outKg =
                                (jmlTk > 0 && isPupuk) ? (kgHiVal / jmlTk) : 0.0;

                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: const Color(0xFF6EE7B7)),
                              ),
                              child: Text(
                                isPupuk
                                    ? 'Output/TK: ${_fmtNum(outHa)} Ha/TK • ${_fmtNum(outKg, dec: 0)} Kg/TK'
                                    : 'Output/TK: ${_fmtNum(outHa)} Ha/TK',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF065F46),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Material & Dosis (Auto dari HI)',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF064E3B))),
                      TextButton.icon(
                        onPressed: () =>
                            tambahMaterialManual(setModal, innerCtx),
                        icon: const Icon(Icons.add_circle_outline, size: 16),
                        label: const Text('+ Material',
                            style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                  ),
                  ...inputMaterials.asMap().entries.map((entry) {
                    final i = entry.key;
                    final m = entry.value;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      color: const Color(0xFFF8FAFC),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${i + 1}. ${m.nama} (Dosis ${_fmtNum(m.dosis)} ${m.satuan})',
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.red, size: 16),
                                  onPressed: () => setModal(
                                      () => inputMaterials.removeAt(i)),
                                ),
                              ],
                            ),
                            Text(
                              'Keb: ${_fmtNum(m.kebutuhanEfektif)} ${m.satuan} | HI/SHI: ${_fmtNum(m.pakaiHiAman)} / ${_fmtNum(m.pakaiShiAman)} ${m.satuan} | Sisa: ${_fmtNum(m.sisaMaterial)} ${m.satuan}',
                              style: const TextStyle(
                                  fontSize: 11, color: Color(0xFFB45309)),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Batal')),
              ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Simpan')),
            ],
          );
        },
      ),
    );

    if (saved != true) return;
    final kode = blokCtrl.text.trim().toUpperCase();
    if (kode.isEmpty) return;

    sinkronOtomatis();

    final utama = inputMaterials.isNotEmpty
        ? inputMaterials.first
        : const MaterialTambahanItem(
            id: 'mat_default',
            nama: 'Material',
            satuan: 'L',
            dosis: 0,
            kebutuhan: 0,
            pakaiHi: 0,
            pakaiShi: 0,
          );
    final tambahan = inputMaterials.length > 1
        ? inputMaterials.sublist(1)
        : const <MaterialTambahanItem>[];

    final mb = _cariMasterBlok(pek, kode);
    final luasFinal =
        (mb != null && mb.luasHa > 0) ? mb.luasHa : pD(luasHaCtrl.text);
    final pokokFinal =
        (mb != null && mb.pokok > 0) ? mb.pokok : pI(pokokCtrl.text);
    final planFinal = (mb != null && mb.rencanaEfektif > 0)
        ? mb.rencanaEfektif
        : pD(rencanaCtrl.text);

    final rawItem = MaterialBlokItem(
      id: existing?.id ??
          '${pek}_${kode}_${DateTime.now().millisecondsSinceEpoch}',
      tanggal: DateFormat('dd-MM-yyyy').format(_tanggal),
      afdeling: _afdeling,
      kemandoran: kem,
      pekerjaan: pek,
      blok: kode,
      modeSatuan: modeSatuan,
      luasHa: luasFinal,
      pokok: pokokFinal,
      sph: pD(sphCtrl.text),
      planBlok: planFinal,
      satuanPlan: satuanRenCtrl.text.trim().isEmpty
          ? (modeSatuan == ModeSatuanBlok.pokok ? 'Pokok' : 'Ha')
          : satuanRenCtrl.text.trim(),
      realisasiHi: pD(hiCtrl.text),
      realisasiShi: pD(shiCtrl.text),
      realisasiHiKg: pD(hiKgCtrl.text),
      realisasiShiKg: pD(shiKgCtrl.text),
      realisasiPokokHi: pI(hiPkkCtrl.text),
      realisasiPokokShi: pI(shiPkkCtrl.text),
      realisasiHaPupukHi: pD(hiHaPupukCtrl.text),
      realisasiHaPupukShi: pD(shiHaPupukCtrl.text),
      namaMaterial: utama.nama,
      satuanMaterial: utama.satuan,
      dosis: utama.dosis,
      kebutuhanMaterial: utama.kebutuhanEfektif,
      pakaiMaterialHi: utama.pakaiHiAman,
      pakaiMaterialShi: utama.pakaiShiAman,
      materialTambahan: tambahan,
      extraValues: {
        ...?existing?.extraValues,
        'tk': pI(tkCtrl.text) > 0 ? pI(tkCtrl.text).toString() : '',
      },
    );

    final itemBaru = MaterialBlokItem.fromJson(rawItem.toJson());

    setState(() {
      _kemandoran = kem;
      if (existing != null) {
        final idx = _items.indexWhere((x) => x.id == existing.id);
        if (idx >= 0) {
          _items[idx] = itemBaru;
        } else {
          _items.add(itemBaru);
        }
      } else {
        _items.add(itemBaru);
      }
    });

    await _saveData(showSnack: true);
  }

  String _judulPosterOtomatis() {
    if (_posterJudulMode == 'chemis') return 'MONITORING PEKERJAAN CHEMIS';
    if (_posterJudulMode == 'pemupukan') return 'MONITORING PEMUPUKAN';
    return _activePekerjaan.toLowerCase().contains('pupuk')
        ? 'MONITORING PEMUPUKAN'
        : 'MONITORING PEKERJAAN CHEMIS';
  }

  DateTime? _parseTanggalItem(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    for (final fmt in ['dd-MM-yyyy', 'yyyy-MM-dd', 'dd/MM/yyyy']) {
      try {
        return DateFormat(fmt).parseStrict(s);
      } catch (_) {}
    }
    return null;
  }

  List<MaterialBlokItem> _semuaBlokRiwayatAfdeling({String? hanyaPekerjaan}) {
    final tglAktifKey = _tglKey(_tanggal);
    final Map<String, MaterialBlokItem> byId = {};

    _allByUnitDate.forEach((key, val) {
      final parts = key.toString().split('|');
      if (parts.length != 2) return;
      final kUnit = parts[0];
      final kTgl = parts[1];
      if (kUnit != _afdeling) return;
      if (kTgl.compareTo(tglAktifKey) > 0) return;
      if (val is! List) return;

      for (final raw in val) {
        if (raw is! Map) continue;
        try {
          final parsed =
              MaterialBlokItem.fromJson(Map<String, dynamic>.from(raw));
          if (hanyaPekerjaan != null && parsed.pekerjaan != hanyaPekerjaan) {
            continue;
          }
          final itemId = parsed.id.isNotEmpty
              ? parsed.id
              : '${kTgl}_${parsed.pekerjaan}_${parsed.blok}';
          byId[itemId] = parsed;
        } catch (_) {}
      }
    });

    for (final it in _items) {
      if (hanyaPekerjaan != null && it.pekerjaan != hanyaPekerjaan) continue;
      final itemId = it.id.isNotEmpty
          ? it.id
          : '${tglAktifKey}_${it.pekerjaan}_${it.blok}';
      byId[itemId] = it;
    }

    final list = byId.values.toList();
    list.sort((a, b) {
      final da = _parseTanggalItem(a.tanggal) ?? _tanggal;
      final db = _parseTanggalItem(b.tanggal) ?? _tanggal;
      final cmpTgl = db.compareTo(da);
      if (cmpTgl != 0) return cmpTgl;
      return a.blok.compareTo(b.blok);
    });
    return list;
  }

  List<MaterialTambahanItem> _materialBlokLengkap(MaterialBlokItem item) {
    return <MaterialTambahanItem>[
      MaterialTambahanItem(
        id: 'utama_${item.id}',
        nama: item.namaMaterial.trim().isEmpty
            ? 'Material 1'
            : item.namaMaterial.trim(),
        satuan: item.satuanMaterial.trim().isEmpty
            ? (item.isPemupukan ? 'Kg' : 'L')
            : item.satuanMaterial.trim(),
        dosis: item.dosis,
        kebutuhan: item.kebutuhanEfektif,
        pakaiHi: item.pakaiMaterialHiAman,
        pakaiShi: item.pakaiMaterialShiAman,
      ),
      ...item.materialTambahan,
    ];
  }

  double _sisaMaterialBlok(MaterialBlokItem item, MaterialTambahanItem mat) {
    final sisa = mat.kebutuhanEfektif - mat.pakaiShiAman;
    return sisa < 0 ? 0.0 : sisa;
  }

  bool _isBlokSelesai100(MaterialBlokItem item) {
    final isPup = item.isPemupukan;
    final acuan = isPup
        ? (item.luasEfektif > 0 ? item.luasEfektif : item.planBlok)
        : (item.luasRencana > 0 ? item.luasRencana : item.planBlok);
    final capai = isPup ? item.realisasiHaPupukShiAman : item.realisasiShiAman;
    if (acuan <= 0) return capai > 0;
    return ((capai / acuan) * 100.0) >= 99.99;
  }

  double _persenBlokDikerjakan(MaterialBlokItem item) {
    final isPup = item.isPemupukan;
    final acuan = isPup
        ? (item.luasEfektif > 0 ? item.luasEfektif : item.planBlok)
        : (item.luasRencana > 0 ? item.luasRencana : item.planBlok);
    final capai = isPup ? item.realisasiHaPupukShiAman : item.realisasiShiAman;
    if (acuan <= 0) return capai > 0 ? 100.0 : 0.0;
    return ((capai / acuan) * 100.0).clamp(0.0, 100.0);
  }

  String _namaBulanIndo(DateTime d) {
    const bulan = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return bulan[d.month - 1];
  }

  Map<String, dynamic> _hitungDataSistematisBulanIni(String pekerjaan) {
    final isPup = pekerjaan.toLowerCase().contains('pupuk');
    final bulanKey = _bulanKey(_tanggal);
    final tglAktifKey = _tglKey(_tanggal);

    final masterBlokList = _masterBlokKerja
        .where((m) => m.afdeling == _afdeling && m.pekerjaan == pekerjaan)
        .toList();

    final Map<String, MaterialBlokItem> itemTanggalAktifByBlok = {};
    for (final it in _items) {
      if (it.pekerjaan == pekerjaan) {
        itemTanggalAktifByBlok[it.blok.toUpperCase()] = it;
      }
    }

    final Map<String, MaterialBlokItem> transaksiUnikMap = {};
    final sortedKeys = _allByUnitDate.keys.toList()..sort();
    for (final k in sortedKeys) {
      final parts = k.toString().split('|');
      if (parts.length != 2) continue;
      final kUnit = parts[0];
      final kTgl = parts[1];
      if (kUnit != _afdeling) continue;
      if (!kTgl.startsWith(bulanKey)) continue;
      if (kTgl.compareTo(tglAktifKey) > 0) continue;
      final rawList = _allByUnitDate[k];
      if (rawList is! List) continue;
      for (final raw in rawList) {
        if (raw is! Map) continue;
        final parsed =
            MaterialBlokItem.fromJson(Map<String, dynamic>.from(raw));
        if (parsed.pekerjaan == pekerjaan && parsed.blok.trim().isNotEmpty) {
          transaksiUnikMap[_kunciUnikItem(parsed)] = parsed;
        }
      }
    }
    for (final it in _items) {
      if (it.pekerjaan == pekerjaan && it.blok.trim().isNotEmpty) {
        final dt = _parseTanggalItem(it.tanggal) ?? _tanggal;
        final tKey = _tglKey(dt);
        if (tKey.startsWith(bulanKey) && tKey.compareTo(tglAktifKey) <= 0) {
          transaksiUnikMap[_kunciUnikItem(it)] = it;
        }
      }
    }
    final List<MaterialBlokItem> transaksiBulanIni =
        transaksiUnikMap.values.toList();

    final Set<String> semuaKodeBlok = {
      for (final mb in masterBlokList) mb.kodeBlok.toUpperCase(),
      for (final tr in transaksiBulanIni) tr.blok.toUpperCase(),
    };
    final sortedKodeBlok = semuaKodeBlok.toList()..sort();

    double planBulanHa = 0.0;
    double planBulanKg = 0.0;
    int planBulanPokok = 0;
    double hiBulanHa = 0.0;
    double shiBulanHa = 0.0;
    int shiBulanPokok = 0;
    double hiBulanKg = 0.0;
    double shiBulanKg = 0.0;
    int totalTkHiBulan = 0;
    int totalTkShiBulan = 0;

    final rincianBlok = <Map<String, dynamic>>[];
    final blokRencanaList = <Map<String, dynamic>>[];
    final blokTerealisasiList = <Map<String, dynamic>>[];

    final Map<String, Map<String, dynamic>> rekapMaterialMap = {};

    for (final kode in sortedKodeBlok) {
      final mb = _cariMasterBlok(pekerjaan, kode);
      final trBlok = transaksiBulanIni
          .where((t) => t.blok.toUpperCase() == kode)
          .toList();
      final itemHariIni = itemTanggalAktifByBlok[kode];

      double luasPlan = 0.0;
      int pokokPlan = 0;
      double planUtama = 0.0;
      double planKgBlok = 0.0;
      String rekomendasiPupuk = '-';
      double dosisPupuk = 0.0;

      if (mb != null) {
        luasPlan = mb.luasHa;
        pokokPlan = mb.pokok;
        if (mb.materialList.isNotEmpty) {
          rekomendasiPupuk = mb.materialList.first.nama;
          dosisPupuk = mb.materialList.first.dosis;
        }
        if (isPup) {
          if (mb.satuanRencana.toLowerCase() == 'kg' && mb.rencanaEfektif > 0) {
            planKgBlok = mb.rencanaEfektif;
          } else if (pokokPlan > 0 && dosisPupuk > 0) {
            planKgBlok = pokokPlan * dosisPupuk;
          } else if (mb.rencanaEfektif > 0) {
            planKgBlok = mb.rencanaEfektif;
          }
          planUtama = planKgBlok;
        } else {
          planUtama = mb.rencanaEfektif > 0 ? mb.rencanaEfektif : luasPlan;
          if (luasPlan <= 0 && planUtama > 0) luasPlan = planUtama;
        }
      } else if (trBlok.isNotEmpty) {
        final ref = itemHariIni ?? trBlok.last;
        luasPlan = ref.luasRencana;
        pokokPlan = ref.pokok;
        rekomendasiPupuk = ref.namaMaterial;
        dosisPupuk = ref.dosis;
        if (isPup) {
          if (ref.satuanPlan.toLowerCase() == 'kg' && ref.planBlok > 0) {
            planKgBlok = ref.planBlok;
          } else if (pokokPlan > 0 && dosisPupuk > 0) {
            planKgBlok = pokokPlan * dosisPupuk;
          } else if (ref.planBlok > 0) {
            planKgBlok = ref.planBlok;
          }
          planUtama = planKgBlok;
        } else {
          planUtama = ref.planBlok > 0 ? ref.planBlok : luasPlan;
          if (luasPlan <= 0 && planUtama > 0) luasPlan = planUtama;
        }
      }

      if (isPup && rekomendasiPupuk == '-' && trBlok.isNotEmpty) {
        final ref = itemHariIni ?? trBlok.last;
        rekomendasiPupuk = ref.namaMaterial;
        if (dosisPupuk <= 0) dosisPupuk = ref.dosis;
      }

      double rawHaSebelumHi = 0.0;
      double rawHaHi = 0.0;
      int rawPokokSebelumHi = 0;
      int rawPokokHi = 0;
      double rawKgSebelumHi = 0.0;
      double rawKgHi = 0.0;
      int rawTkHi = 0;
      int rawTkShi = 0;

      for (final t in trBlok) {
        final dt = _parseTanggalItem(t.tanggal);
        final tIso = dt != null ? _tglKey(dt) : tglAktifKey;
        final isHariIni = tIso == tglAktifKey;

        final haVal = isPup ? t.realisasiHaPupukHiAman : t.realisasiHiAman;
        final pkkVal = t.realisasiPokokHiAman;
        final kgVal = t.realisasiHiKgAman;
        final tkVal = t.jumlahTk;

        rawTkShi += tkVal;
        if (isHariIni) {
          rawHaHi += haVal;
          rawPokokHi += pkkVal;
          rawKgHi += kgVal;
          rawTkHi += tkVal;
        } else {
          rawHaSebelumHi += haVal;
          rawPokokSebelumHi += pkkVal;
          rawKgSebelumHi += kgVal;
        }
      }

      final capHaSebelum =
          luasPlan > 0 ? rawHaSebelumHi.clamp(0.0, luasPlan) : rawHaSebelumHi;
      final sisaCapHa = luasPlan > 0
          ? math.max(0.0, luasPlan - capHaSebelum)
          : double.infinity;
      final realHaHi =
          sisaCapHa.isFinite ? rawHaHi.clamp(0.0, sisaCapHa) : rawHaHi;
      final realHaShi = luasPlan > 0
          ? (capHaSebelum + realHaHi).clamp(0.0, luasPlan)
          : (capHaSebelum + realHaHi);
      final sisaHa =
          luasPlan > 0 ? math.max(0.0, luasPlan - realHaShi) : 0.0;
      final persenBlok = luasPlan > 0
          ? ((realHaShi / luasPlan) * 100.0).clamp(0.0, 100.0)
          : 0.0;

      final capPkkSebelum =
          pokokPlan > 0 ? rawPokokSebelumHi.clamp(0, pokokPlan) : rawPokokSebelumHi;
      final sisaCapPkk =
          pokokPlan > 0 ? math.max(0, pokokPlan - capPkkSebelum) : 999999999;
      final realPokokHi = rawPokokHi.clamp(0, sisaCapPkk);
      final realPokokShi = pokokPlan > 0
          ? (capPkkSebelum + realPokokHi).clamp(0, pokokPlan)
          : (capPkkSebelum + realPokokHi);
      final sisaPokok =
          pokokPlan > 0 ? math.max(0, pokokPlan - realPokokShi) : 0;

      final batasKg = (pokokPlan > 0 && dosisPupuk > 0)
          ? (pokokPlan * dosisPupuk)
          : (planUtama > 0 ? planUtama : double.infinity);

      double kgHi = dosisPupuk > 0 && realPokokHi > 0
          ? (realPokokHi * dosisPupuk)
          : rawKgHi;
      double kgShi = dosisPupuk > 0 && realPokokShi > 0
          ? (realPokokShi * dosisPupuk)
          : (rawKgSebelumHi + kgHi);

      if (batasKg.isFinite) {
        kgHi = kgHi.clamp(0.0, batasKg);
        kgShi = kgShi.clamp(kgHi, batasKg);
      }

      final outHaPerTkBlok = rawTkHi > 0 ? (realHaHi / rawTkHi) : 0.0;
      final outKgPerTkBlok = (rawTkHi > 0 && isPup) ? (kgHi / rawTkHi) : 0.0;

      if (!isPup) {
        planBulanHa += luasPlan;
      }
      planBulanPokok += pokokPlan;
      if (isPup) {
        planKgBlok = planKgBlok > 0
            ? planKgBlok
            : (pokokPlan > 0 && dosisPupuk > 0 ? pokokPlan * dosisPupuk : 0.0);
        planUtama = planKgBlok;
        planBulanKg += planKgBlok;
      }
      hiBulanHa += realHaHi;
      shiBulanHa += realHaShi;
      shiBulanPokok += realPokokShi;
      hiBulanKg += kgHi;
      shiBulanKg += kgShi;
      totalTkHiBulan += rawTkHi;
      totalTkShiBulan += rawTkShi;

      final List<MasterMaterialDosis> daftarMatMaster = (mb != null &&
              mb.materialList.isNotEmpty)
          ? mb.materialList
          : (_masterJenisKerja[pekerjaan]?.defaultMaterials ?? const []);

      final Set<String> namaMatBlok = {};
      final List<Map<String, dynamic>> detailMaterialBlok = [];
      double sisaMatUtamaBlok = 0.0;
      String satuanMatUtamaBlok = isPup ? 'Kg' : 'L';

      if (daftarMatMaster.isNotEmpty) {
        for (int idxM = 0; idxM < daftarMatMaster.length; idxM++) {
          final md = daftarMatMaster[idxM];
          namaMatBlok.add(md.nama);
          final kebBlok = md.hitungKebutuhan(
            luasHa: luasPlan,
            pokok: pokokPlan,
            rencanaUtama: planUtama,
          );

          final isBasisPokok = md.basisDosis.toLowerCase() == 'pokok';
          final rawPakaiHi = isBasisPokok
              ? (realPokokHi * md.dosis)
              : (realHaHi * md.dosis);
          final rawPakaiShi = isBasisPokok
              ? (realPokokShi * md.dosis)
              : (realHaShi * md.dosis);

          final pakaiHiValid =
              kebBlok > 0 ? rawPakaiHi.clamp(0.0, kebBlok) : rawPakaiHi;
          final pakaiShiValid = kebBlok > 0
              ? rawPakaiShi.clamp(pakaiHiValid, kebBlok)
              : rawPakaiShi;
          final sisaMatBlok =
              kebBlok > 0 ? math.max(0.0, kebBlok - pakaiShiValid) : 0.0;

          if (idxM == 0) {
            sisaMatUtamaBlok = sisaMatBlok;
            satuanMatUtamaBlok = md.satuan;
          }

          detailMaterialBlok.add({
            'nama': md.nama,
            'satuan': md.satuan,
            'dosis': md.dosis,
            'basis': md.basisDosis,
            'kebutuhan': kebBlok,
            'pakaiHi': pakaiHiValid,
            'pakaiShi': pakaiShiValid,
            'sisa': sisaMatBlok,
          });

          final keyM = '${md.nama.toLowerCase()}__${md.satuan.toLowerCase()}';
          rekapMaterialMap.putIfAbsent(
            keyM,
            () => {
              'nama': md.nama,
              'satuan': md.satuan,
              'keb': 0.0,
              'hi': 0.0,
              'shi': 0.0,
              'sisa': 0.0,
            },
          );
          rekapMaterialMap[keyM]!['keb'] =
              (rekapMaterialMap[keyM]!['keb'] as double) + kebBlok;
          rekapMaterialMap[keyM]!['hi'] =
              (rekapMaterialMap[keyM]!['hi'] as double) + pakaiHiValid;
          rekapMaterialMap[keyM]!['shi'] =
              (rekapMaterialMap[keyM]!['shi'] as double) + pakaiShiValid;
          rekapMaterialMap[keyM]!['sisa'] =
              (rekapMaterialMap[keyM]!['sisa'] as double) + sisaMatBlok;
        }
      } else {
        final Map<String, Map<String, dynamic>> matBlokAgg = {};
        for (final t in trBlok) {
          final dt = _parseTanggalItem(t.tanggal);
          final tIso = dt != null ? _tglKey(dt) : tglAktifKey;
          final isHariIni = tIso == tglAktifKey;

          for (final m in _materialBlokLengkap(t)) {
            namaMatBlok.add(m.nama);
            final keyM = '${m.nama.toLowerCase()}__${m.satuan.toLowerCase()}';

            matBlokAgg.putIfAbsent(
              keyM,
              () => {
                'nama': m.nama,
                'satuan': m.satuan,
                'dosis': m.dosis,
                'basis': isPup ? 'Pokok' : 'Ha',
                'kebutuhan': m.kebutuhanEfektif,
                'pakaiHi': 0.0,
                'pakaiShi': 0.0,
                'sisa': m.kebutuhanEfektif,
              },
            );
            final kebB = (matBlokAgg[keyM]!['kebutuhan'] as double);
            final addHiB = isHariIni ? m.pakaiHiAman : 0.0;
            final newHiB = (matBlokAgg[keyM]!['pakaiHi'] as double) + addHiB;
            final newShiB =
                (matBlokAgg[keyM]!['pakaiShi'] as double) + m.pakaiHiAman;
            final capShiB = kebB > 0 ? newShiB.clamp(0.0, kebB) : newShiB;
            final capHiB = kebB > 0 ? newHiB.clamp(0.0, capShiB) : newHiB;
            matBlokAgg[keyM]!['pakaiHi'] = capHiB;
            matBlokAgg[keyM]!['pakaiShi'] = capShiB;
            matBlokAgg[keyM]!['sisa'] =
                kebB > 0 ? math.max(0.0, kebB - capShiB) : 0.0;

            rekapMaterialMap.putIfAbsent(
              keyM,
              () => {
                'nama': m.nama,
                'satuan': m.satuan,
                'keb': m.kebutuhanEfektif,
                'hi': 0.0,
                'shi': 0.0,
                'sisa': 0.0,
              },
            );
            final keb = (rekapMaterialMap[keyM]!['keb'] as double);
            final addHi = isHariIni ? m.pakaiHiAman : 0.0;
            final newHi = (rekapMaterialMap[keyM]!['hi'] as double) + addHi;
            final newShi =
                (rekapMaterialMap[keyM]!['shi'] as double) + m.pakaiHiAman;
            final cappedShi = keb > 0 ? newShi.clamp(0.0, keb) : newShi;
            final cappedHi =
                keb > 0 ? newHi.clamp(0.0, cappedShi) : newHi;
            rekapMaterialMap[keyM]!['hi'] = cappedHi;
            rekapMaterialMap[keyM]!['shi'] = cappedShi;
            rekapMaterialMap[keyM]!['sisa'] =
                keb > 0 ? math.max(0.0, keb - cappedShi) : 0.0;
          }
        }
        detailMaterialBlok.addAll(matBlokAgg.values);
        if (detailMaterialBlok.isNotEmpty) {
          sisaMatUtamaBlok =
              (detailMaterialBlok.first['sisa'] as double?) ?? 0.0;
          satuanMatUtamaBlok =
              (detailMaterialBlok.first['satuan'] ?? satuanMatUtamaBlok)
                  .toString();
        }
      }

      final matStr = namaMatBlok.isEmpty
          ? (isPup ? rekomendasiPupuk : '-')
          : namaMatBlok.join(', ');

      final blokData = <String, dynamic>{
        'blok': kode,
        'luasPlan': luasPlan,
        'pokokPlan': pokokPlan,
        'realHi': realHaHi,
        'realShi': realHaShi,
        'sisaHa': sisaHa,
        'pokokHi': realPokokHi,
        'pokokShi': realPokokShi,
        'sisaPokok': sisaPokok,
        'kgHi': kgHi,
        'kgShi': kgShi,
        'tkHi': rawTkHi,
        'tkShi': rawTkShi,
        'outHaPerTk': outHaPerTkBlok,
        'outKgPerTk': outKgPerTkBlok,
        'persentase': persenBlok,
        'rekomendasiPupuk': rekomendasiPupuk,
        'dosis': dosisPupuk,
        'material': matStr,
        'detailMaterial': detailMaterialBlok,
        'sisaMaterial': sisaMatUtamaBlok,
        'satuanMaterial': satuanMatUtamaBlok,
      };

      rincianBlok.add(blokData);
      if (realHaShi > 0) {
        blokTerealisasiList.add(blokData);
      }
      if (sisaHa > 0) {
        blokRencanaList.add(blokData);
      }
    }

    shiBulanHa =
        planBulanHa > 0 ? shiBulanHa.clamp(0.0, planBulanHa) : shiBulanHa;
    shiBulanKg =
        planBulanKg > 0 ? shiBulanKg.clamp(0.0, planBulanKg) : shiBulanKg;
    shiBulanPokok =
        planBulanPokok > 0 ? shiBulanPokok.clamp(0, planBulanPokok) : shiBulanPokok;
    final sisaBulanHa =
        planBulanHa > 0 ? math.max(0.0, planBulanHa - shiBulanHa) : 0.0;
    final sisaBulanKg =
        planBulanKg > 0 ? math.max(0.0, planBulanKg - shiBulanKg) : 0.0;
    final sisaBulanPokok =
        planBulanPokok > 0 ? math.max(0, planBulanPokok - shiBulanPokok) : 0;
    final persenBulanIni = isPup
        ? (planBulanKg > 0
            ? ((shiBulanKg / planBulanKg) * 100.0).clamp(0.0, 100.0)
            : 0.0)
        : (planBulanHa > 0
            ? ((shiBulanHa / planBulanHa) * 100.0).clamp(0.0, 100.0)
            : 0.0);

    final outHaPerTkBulan =
        totalTkHiBulan > 0 ? (hiBulanHa / totalTkHiBulan) : 0.0;
    final outKgPerTkBulan =
        (totalTkHiBulan > 0 && isPup) ? (hiBulanKg / totalTkHiBulan) : 0.0;

    return {
      'isPupuk': isPup,
      'bulanNama': _namaBulanIndo(_tanggal),
      'planBulanHa': planBulanHa,
      'planBulanKg': planBulanKg,
      'sisaBulanKg': sisaBulanKg,
      'planBulanPokok': planBulanPokok,
      'hiBulanHa': hiBulanHa,
      'shiBulanHa': shiBulanHa,
      'shiBulanPokok': shiBulanPokok,
      'hiBulanKg': hiBulanKg,
      'shiBulanKg': shiBulanKg,
      'totalTkHi': totalTkHiBulan,
      'totalTkShi': totalTkShiBulan,
      'outHaPerTkBulan': outHaPerTkBulan,
      'outKgPerTkBulan': outKgPerTkBulan,
      'sisaBulanHa': sisaBulanHa,
      'sisaBulanPokok': sisaBulanPokok,
      'persenBulanIni': persenBulanIni,
      'rincianBlok': rincianBlok,
      'blokRencanaList': blokRencanaList,
      'blokTerealisasiList': blokTerealisasiList,
      'rekapMaterial': rekapMaterialMap.values.toList(),
    };
  }

  String _susunWaFormatTerbaruUntukPekerjaan(String pek) {
    final data = _hitungDataSistematisBulanIni(pek);
    final isPup = data['isPupuk'] as bool;
    final bulanNama = data['bulanNama'] as String;
    final planBulanHa = (data['planBulanHa'] as double?) ?? 0.0;
    final planBulanKg = (data['planBulanKg'] as double?) ?? 0.0;
    final planBulanPokok = (data['planBulanPokok'] as int?) ?? 0;
    final hiBulanHa = (data['hiBulanHa'] as double?) ?? 0.0;
    final shiBulanHa = (data['shiBulanHa'] as double?) ?? 0.0;
    final shiBulanPokok = (data['shiBulanPokok'] as int?) ?? 0;
    final sisaBulanHa = (data['sisaBulanHa'] as double?) ?? 0.0;
    final sisaBulanPokok = (data['sisaBulanPokok'] as int?) ?? 0;
    final persenBulanIni = (data['persenBulanIni'] as double?) ?? 0.0;
    final totalTkHi = (data['totalTkHi'] as int?) ?? 0;
    final outHaPerTkBulan = (data['outHaPerTkBulan'] as double?) ?? 0.0;
    final outKgPerTkBulan = (data['outKgPerTkBulan'] as double?) ?? 0.0;

    String fmtAngkaSatuan(double v, String sat) {
      final s = sat.trim().isEmpty ? (isPup ? 'Kg' : 'L') : sat.trim();
      if (s.toLowerCase() == 'kg') {
        return '${_fmtNum(v, dec: 0)} $s';
      }
      return '${_fmtNum(v)} $s';
    }

    final rincianBlok = List<Map<String, dynamic>>.from(
        (data['rincianBlok'] as List?) ?? const []);
    final rekapMaterial = List<Map<String, dynamic>>.from(
        (data['rekapMaterial'] as List?) ?? const []);

    final blokRealisasiHariIni = rincianBlok
        .where((b) =>
            ((b['realHi'] as double?) ?? 0) > 0 ||
            ((b['kgHi'] as double?) ?? 0) > 0 ||
            ((b['pokokHi'] as int?) ?? 0) > 0 ||
            ((b['tkHi'] as int?) ?? 0) > 0)
        .toList();

    final blokRencanaLanjutan = rincianBlok
        .where((b) =>
            !blokRealisasiHariIni.contains(b) &&
            (((b['sisaHa'] as double?) ?? 0) > 0.001 ||
                ((b['sisaPokok'] as int?) ?? 0) > 0 ||
                ((b['persentase'] as double?) ?? 0) < 99.9))
        .toList();

    final tglStr = DateFormat('dd-MM-yyyy').format(_tanggal);
    final buf = StringBuffer();

    const gUtama = '══════════════════════';
    const gSub = '──────────────────────';

    // HEADER & RINGKASAN UTAMA
    buf.writeln('*REALISASI ${pek.toUpperCase()}*');
    buf.writeln('*PT KENCANA AGRI • $_afdeling*');
    buf.writeln(gUtama);
    buf.writeln('• Tanggal       : $tglStr ($bulanNama)');
    buf.writeln('• Kemandoran    : $_kemandoran');

    if (isPup) {
      final pokokHiTotal = blokRealisasiHariIni.fold<int>(
          0, (acc, b) => acc + ((b['pokokHi'] as int?) ?? 0));
      final kgHiTotal = (data['hiBulanKg'] as double?) ?? 0.0;
      final kgShiTotal = (data['shiBulanKg'] as double?) ?? 0.0;
      final totalKebPupukKg = rekapMaterial.fold<double>(
          0.0, (acc, m) => acc + ((m['keb'] as double?) ?? 0.0));
      final planKgBulanEfektif =
          totalKebPupukKg > 0 ? totalKebPupukKg : planBulanKg;
      final sisaKgPupukTotal = rekapMaterial.fold<double>(
          0.0, (acc, m) => acc + ((m['sisa'] as double?) ?? 0.0));

      buf.writeln(
          '• Realisasi HI  : *${_fmtNum(kgHiTotal, dec: 0)} Kg* (*${_fmtNum(hiBulanHa)} Ha* / *${_fmtInt(pokokHiTotal)} Pkk*)');
      buf.writeln(
          '• SHI Bulan     : *${_fmtNum(kgShiTotal, dec: 0)} Kg* (*${_fmtNum(shiBulanHa)} Ha* / *${_fmtInt(shiBulanPokok)} Pkk*)');
      buf.writeln(
          '• Plan Bulan    : ${_fmtNum(planKgBulanEfektif, dec: 0)} Kg (${_fmtNum(planBulanHa)} Ha / ${_fmtInt(planBulanPokok)} Pkk)');
      buf.writeln(
          '• Sisa Plan     : *${_fmtNum(sisaKgPupukTotal, dec: 0)} Kg* (*${_fmtNum(sisaBulanHa)} Ha* / *${_fmtInt(sisaBulanPokok)} Pkk*)');
      buf.writeln('• Pencapaian    : *${_fmtNum(persenBulanIni, dec: 1)}%*');
      buf.writeln('• Jumlah TK HI  : $totalTkHi Org');
      buf.writeln(
          '• Output TK     : *${_fmtNum(outKgPerTkBulan, dec: 0)} Kg/TK* (*${_fmtNum(outHaPerTkBulan)} Ha/TK*)');
    } else {
      buf.writeln('• Realisasi HI  : *${_fmtNum(hiBulanHa)} Ha*');
      buf.writeln('• SHI Bulan     : *${_fmtNum(shiBulanHa)} Ha*');
      buf.writeln('• Plan Bulan    : ${_fmtNum(planBulanHa)} Ha');
      buf.writeln('• Sisa Plan     : *${_fmtNum(sisaBulanHa)} Ha*');
      buf.writeln('• Pencapaian    : *${_fmtNum(persenBulanIni, dec: 1)}%*');
      buf.writeln('• Jumlah TK HI  : $totalTkHi Org');
      buf.writeln('• Output TK     : *${_fmtNum(outHaPerTkBulan)} Ha/TK*');
    }

    // DETAIL REALISASI HARI INI PER BLOK (MEMANJANG KE BAWAH RAPI)
    buf.writeln(gSub);
    buf.writeln('*REALISASI HARI INI*');
    buf.writeln(gSub);

    if (blokRealisasiHariIni.isEmpty) {
      buf.writeln('_Belum ada blok realisasi hari ini._');
    } else {
      for (int i = 0; i < blokRealisasiHariIni.length; i++) {
        final b = blokRealisasiHariIni[i];
        final detMat = List<Map<String, dynamic>>.from(
            (b['detailMaterial'] as List?) ?? const []);
        final dosisVal = detMat.isNotEmpty
            ? ((detMat.first['dosis'] as double?) ??
                ((b['dosis'] as double?) ?? 0.0))
            : ((b['dosis'] as double?) ?? 0.0);
        final satDosis = detMat.isNotEmpty
            ? (detMat.first['satuan'] ?? (isPup ? 'Kg/Pkk' : 'L/Ha')).toString()
            : (isPup ? 'Kg/Pkk' : 'L/Ha');
        final tkHiBlok = (b['tkHi'] as int?) ?? 0;

        buf.writeln('*${i + 1}. BLOK ${b['blok']}*');
        if (isPup) {
          final kgHiBlok = (b['kgHi'] as double?) ?? 0.0;
          final kgShiBlok = (b['kgShi'] as double?) ?? 0.0;
          final haHiBlok = (b['realHi'] as double?) ?? 0.0;
          final haShiBlok = (b['realShi'] as double?) ?? 0.0;
          final pkkHiBlok = (b['pokokHi'] as int?) ?? 0;
          final pkkShiBlok = (b['pokokShi'] as int?) ?? 0;
          final pkkPlanBlok = (b['pokokPlan'] as int?) ?? 0;
          final sisaPkkBlok = (b['sisaPokok'] as int?) ?? 0;
          final outKgBlok = (b['outKgPerTk'] as double?) ?? 0.0;
          final outHaBlok = (b['outHaPerTk'] as double?) ?? 0.0;

          buf.writeln(
              '• Realisasi HI  : *${_fmtNum(kgHiBlok, dec: 0)} Kg* (*${_fmtNum(haHiBlok)} Ha* / *${_fmtInt(pkkHiBlok)} Pkk*)');
          buf.writeln(
              '• SHI Blok      : *${_fmtNum(kgShiBlok, dec: 0)} Kg* (*${_fmtNum(haShiBlok)} Ha* / *${_fmtInt(pkkShiBlok)} Pkk*)');
          buf.writeln(
              '• Plan Blok     : ${_fmtInt(pkkPlanBlok)} Pkk (${_fmtNum((b['luasPlan'] as double?) ?? 0)} Ha)');
          buf.writeln('• Sisa Blok     : *${_fmtInt(sisaPkkBlok)} Pkk*');
          buf.writeln('• TK Blok HI    : $tkHiBlok Org');
          buf.writeln(
              '• Output Blok   : *${_fmtNum(outKgBlok, dec: 0)} Kg/TK* (*${_fmtNum(outHaBlok)} Ha/TK*)');
        } else {
          final haHiBlok = (b['realHi'] as double?) ?? 0.0;
          final haShiBlok = (b['realShi'] as double?) ?? 0.0;
          final haPlanBlok = (b['luasPlan'] as double?) ?? 0.0;
          final sisaHaBlok = (b['sisaHa'] as double?) ?? 0.0;
          final outHaBlok = (b['outHaPerTk'] as double?) ?? 0.0;

          buf.writeln('• Realisasi HI  : *${_fmtNum(haHiBlok)} Ha*');
          buf.writeln('• SHI Blok      : *${_fmtNum(haShiBlok)} Ha*');
          buf.writeln('• Plan Blok     : ${_fmtNum(haPlanBlok)} Ha');
          buf.writeln('• Sisa Blok     : *${_fmtNum(sisaHaBlok)} Ha*');
          buf.writeln('• TK Blok HI    : $tkHiBlok Org');
          buf.writeln('• Output Blok   : *${_fmtNum(outHaBlok)} Ha/TK*');
        }
        buf.writeln('• Dosis         : ${_fmtNum(dosisVal)} $satDosis');
        if (detMat.isNotEmpty) {
          buf.writeln('• Material Blok :');
          for (final dm in detMat) {
            final namaDm = (dm['nama'] ?? 'Material').toString();
            final satDm = (dm['satuan'] ?? (isPup ? 'Kg' : 'L')).toString();
            final kebDm = (dm['kebutuhan'] as double?) ?? 0.0;
            final hiDm = (dm['pakaiHi'] as double?) ?? 0.0;
            final shiDm = (dm['pakaiShi'] as double?) ?? 0.0;
            final sisaDm = (dm['sisa'] as double?) ?? 0.0;
            buf.writeln('  - *$namaDm*');
            buf.writeln('    Kebutuhan : ${fmtAngkaSatuan(kebDm, satDm)}');
            buf.writeln('    Real. HI  : *${fmtAngkaSatuan(hiDm, satDm)}*');
            buf.writeln('    Real. SHI : *${fmtAngkaSatuan(shiDm, satDm)}*');
            buf.writeln('    Sisa      : *${fmtAngkaSatuan(sisaDm, satDm)}*');
          }
        }
        if (i < blokRealisasiHariIni.length - 1) buf.writeln(gSub);
      }
    }

    // RENCANA BELUM TEREALISASI PER BLOK (MEMANJANG KE BAWAH RAPI)
    if (blokRencanaLanjutan.isNotEmpty) {
      buf.writeln(gUtama);
      buf.writeln('*RENCANA BELUM TEREALISASI*');
      buf.writeln(gUtama);
      for (int i = 0; i < blokRencanaLanjutan.length; i++) {
        final b = blokRencanaLanjutan[i];
        final detMat = List<Map<String, dynamic>>.from(
            (b['detailMaterial'] as List?) ?? const []);
        final dosisVal = detMat.isNotEmpty
            ? ((detMat.first['dosis'] as double?) ??
                ((b['dosis'] as double?) ?? 0.0))
            : ((b['dosis'] as double?) ?? 0.0);
        final satDosis = detMat.isNotEmpty
            ? (detMat.first['satuan'] ?? (isPup ? 'Kg/Pkk' : 'L/Ha')).toString()
            : (isPup ? 'Kg/Pkk' : 'L/Ha');

        buf.writeln('*${i + 1}. BLOK ${b['blok']}*');
        if (isPup) {
          final pkkPlanBlok = (b['pokokPlan'] as int?) ?? 0;
          final sisaPkkBlok = (b['sisaPokok'] as int?) ?? 0;
          buf.writeln(
              '• Plan Blok     : ${_fmtInt(pkkPlanBlok)} Pkk (${_fmtNum((b['luasPlan'] as double?) ?? 0)} Ha)');
          buf.writeln('• Sisa Blok     : *${_fmtInt(sisaPkkBlok)} Pkk*');
        } else {
          buf.writeln(
              '• Plan Blok     : ${_fmtNum((b['luasPlan'] as double?) ?? 0)} Ha');
          buf.writeln(
              '• Sisa Plan     : *${_fmtNum((b['sisaHa'] as double?) ?? 0)} Ha*');
        }
        buf.writeln('• Dosis         : ${_fmtNum(dosisVal)} $satDosis');
        if (detMat.isNotEmpty) {
          buf.writeln('• Material Blok :');
          for (final dm in detMat) {
            final namaDm = (dm['nama'] ?? 'Material').toString();
            final satDm = (dm['satuan'] ?? (isPup ? 'Kg' : 'L')).toString();
            final kebDm = (dm['kebutuhan'] as double?) ?? 0.0;
            final shiDm = (dm['pakaiShi'] as double?) ?? 0.0;
            final sisaDm = (dm['sisa'] as double?) ?? 0.0;
            buf.writeln('  - *$namaDm*');
            buf.writeln('    Kebutuhan : ${fmtAngkaSatuan(kebDm, satDm)}');
            buf.writeln('    Real. SHI : *${fmtAngkaSatuan(shiDm, satDm)}*');
            buf.writeln('    Sisa      : *${fmtAngkaSatuan(sisaDm, satDm)}*');
          }
        }
        if (i < blokRencanaLanjutan.length - 1) buf.writeln(gSub);
      }
    }

    // REKAP MATERIAL TOTAL (MEMANJANG KE BAWAH RAPI)
    if (rekapMaterial.isNotEmpty) {
      buf.writeln(gUtama);
      buf.writeln('*REKAP MATERIAL ${pek.toUpperCase()}*');
      buf.writeln(gSub);
      for (final m in rekapMaterial) {
        final namaM = (m['nama'] ?? 'Material').toString();
        final satM = (m['satuan'] ?? (isPup ? 'Kg' : 'L')).toString();
        final kebM = (m['keb'] as double?) ?? 0.0;
        final hiM = (m['hi'] as double?) ?? 0.0;
        final shiM = (m['shi'] as double?) ?? 0.0;
        final sisaM = (m['sisa'] as double?) ?? 0.0;
        buf.writeln('*$namaM*');
        buf.writeln('• Kebutuhan : ${fmtAngkaSatuan(kebM, satM)}');
        buf.writeln('• Real. HI  : *${fmtAngkaSatuan(hiM, satM)}*');
        buf.writeln('• Real. SHI : *${fmtAngkaSatuan(shiM, satM)}*');
        buf.writeln('• Sisa      : *${fmtAngkaSatuan(sisaM, satM)}*');
      }
    }

    buf.writeln(gUtama);
    return buf.toString().trim();
  }

  String _susunWaPerJenisKerjaAktif() {
    return _susunWaFormatTerbaruUntukPekerjaan(_activePekerjaan);
  }

  String _susunWaRekapitulasiPerJenisTab() {
    final sections = <String>[];
    for (final p in _jenisPekerjaan) {
      sections.add(_susunWaFormatTerbaruUntukPekerjaan(p));
    }
    return sections.join('\n\n==============================\n\n');
  }

  Future<void> _bagikanGambarPoster({BuildContext? anchorContext}) async {
    if (_isGeneratingPoster) return;
    setState(() => _isGeneratingPoster = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      await Future.delayed(const Duration(milliseconds: 220));

      RenderRepaintBoundary? boundary;
      for (int attempt = 0; attempt < 10; attempt++) {
        final obj = _posterKey.currentContext?.findRenderObject();
        if (obj is RenderRepaintBoundary &&
            obj.hasSize &&
            obj.size.width > 0 &&
            obj.size.height > 0) {
          boundary = obj;
          break;
        }
        await WidgetsBinding.instance.endOfFrame;
        await Future.delayed(const Duration(milliseconds: 100));
      }

      if (boundary == null) {
        throw Exception(
            'Kanvas poster belum siap dirender. Silakan buka tab Poster Sawit (PNG) lalu coba lagi.');
      }

      // Tunggu frame paint selesai agar gambar tidak kosong/blank
      await WidgetsBinding.instance.endOfFrame;
      await Future.delayed(const Duration(milliseconds: 160));

      final double logicalW = boundary.size.width;
      final double logicalH = boundary.size.height;
      // Render HD tajam (target lebar fisik ~1620px - 1800px) dengan batas aman memori
      double hdRatio = 3.2;
      if (logicalW > 0 && (logicalW * hdRatio) > 1920) {
        hdRatio = (1920 / logicalW).clamp(2.5, 3.2);
      }
      if (logicalH > 0 && (logicalH * hdRatio) > 7680) {
        hdRatio = math.max(2.2, 7680 / logicalH);
      }

      final ui.Image image = await boundary.toImage(pixelRatio: hdRatio);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null || byteData.lengthInBytes == 0) {
        throw Exception('Gagal mengonversi gambar poster ke PNG.');
      }

      final dir = await getTemporaryDirectory();
      final tglStr = DateFormat('dd-MM-yyyy').format(_tanggal);
      final cleanJob =
          _activePekerjaan.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final file = File(
          '${dir.path}/Poster_KencanaAgri_${cleanJob}_${tglStr}_$stamp.png');
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      if (!await file.exists() || await file.length() == 0) {
        throw Exception('File PNG poster gagal disimpan ke penyimpanan sementara.');
      }

      Rect? origin;
      final box = (anchorContext ?? context).findRenderObject() as RenderBox?;
      if (box != null && box.hasSize && box.localToGlobal(Offset.zero).dx.isFinite) {
        final topLeft = box.localToGlobal(Offset.zero);
        origin = topLeft & box.size;
      }

      if (mounted) {
        await Share.shareXFiles(
          [
            XFile(
              file.path,
              name: 'Poster_KencanaAgri_${cleanJob}_$tglStr.png',
              mimeType: 'image/png',
            ),
          ],
          text: 'Kencana Agri • $_activePekerjaan • $_afdeling ($tglStr)',
          sharePositionOrigin: origin,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red,
            content: Text('Gagal membagikan poster: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingPoster = false);
    }
  }

  Widget _buildPosterCanvas(
      List<MaterialBlokItem> rows, Map<String, double> ring) {
    final tglLabel = _formatTanggalAman(_tanggal, pattern: 'dd MMM yyyy');
    final bulanLabel = _formatTanggalAman(_tanggal, pattern: 'MMMM yyyy');
    final isRekapSemua = _posterScope == 'rekap_semua';

    final List<String> targetPekerjaanList =
        isRekapSemua ? List<String>.from(_jenisPekerjaan) : <String>[_activePekerjaan];

    Color accentColor = const Color(0xFFFACC15);
    if (_posterStyle == PosterTemplateStyle.cleanScorecard) {
      accentColor = const Color(0xFF34D399);
    } else if (_posterStyle == PosterTemplateStyle.highImpactBanner) {
      accentColor = const Color(0xFFFBBF24);
    }

    String judulBanner = isRekapSemua
        ? 'REKAPITULASI PER JENIS PEKERJAAN'
        : 'REKAPITULASI ${_activePekerjaan.toUpperCase()}';
    if (_posterJudulMode == 'chemis') {
      judulBanner = 'MONITORING PEKERJAAN CHEMIS';
    } else if (_posterJudulMode == 'pemupukan') {
      judulBanner = 'MONITORING PEKERJAAN PEMUPUKAN';
    }

    return Material(
      color: Colors.transparent,
      child: Container(
        width: 420,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accentColor, width: 1.8),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF022C22),
              Color(0xFF064E3B),
              Color(0xFF021F18),
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF012119),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: accentColor.withOpacity(0.8)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 46,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: accentColor, width: 1.2),
                    ),
                    child: CustomPaint(
                      painter: _KencanaAgriEmblemPainter(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'KENCANA AGRI • $_afdeling',
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 13.0,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          judulBanner,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.0,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '$_kemandoran • $tglLabel ($bulanLabel)',
                          style: const TextStyle(
                            color: Color(0xFFA7F3D0),
                            fontSize: 9.8,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            ...List.generate(targetPekerjaanList.length, (idx) {
              final pek = targetPekerjaanList[idx];
              final d = _hitungDataSistematisBulanIni(pek);
              final isPup = d['isPupuk'] == true;
              final satuanUtama = isPup ? 'Kg' : 'Ha';
              final hiVal = isPup
                  ? (((d['hiBulanKg'] as double?) ?? 0.0).round().toDouble())
                  : ((d['hiBulanHa'] as double?) ?? 0.0);
              final shiVal = isPup
                  ? (((d['shiBulanKg'] as double?) ?? 0.0).round().toDouble())
                  : ((d['shiBulanHa'] as double?) ?? 0.0);
              final planVal = isPup
                  ? (((d['planBulanKg'] as double?) ?? 0.0).round().toDouble())
                  : ((d['planBulanHa'] as double?) ?? 0.0);
              final sisaPlanVal = isPup
                  ? (((d['sisaBulanKg'] as double?) ?? 0.0).round().toDouble())
                  : ((d['sisaBulanHa'] as double?) ?? 0.0);
              final pctVal = (d['persenBulanIni'] as double?) ?? 0.0;
              final tkHi = (d['totalTkHi'] as int?) ?? 0;
              final outPerTk = isPup
                  ? (((d['outKgPerTkBulan'] as double?) ?? 0.0).round().toDouble())
                  : ((d['outHaPerTkBulan'] as double?) ?? 0.0);
              final progressVal = (pctVal / 100.0).clamp(0.0, 1.0);

              return Container(
                margin: EdgeInsets.only(
                    bottom: idx < targetPekerjaanList.length - 1 ? 8 : 0),
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFF022C22),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accentColor.withOpacity(0.45)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${idx + 1}. ${pek.toUpperCase()}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.8,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: accentColor.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(6),
                            border:
                                Border.all(color: accentColor.withOpacity(0.6)),
                          ),
                          child: Text(
                            '${_fmtNum(pctVal, dec: 1)}%',
                            style: TextStyle(
                              color: accentColor,
                              fontSize: 11.0,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'HI: ${_fmtNum(hiVal)} $satuanUtama   |   SHI: ${_fmtNum(shiVal)} $satuanUtama',
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Plan: ${_fmtNum(planVal)} $satuanUtama   |   Sisa Plan: ${_fmtNum(sisaPlanVal)} $satuanUtama',
                      style: const TextStyle(
                        color: Color(0xFFA7F3D0),
                        fontSize: 10.3,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'TK HI: $tkHi Org   |   Output: ${_fmtNum(outPerTk)} $satuanUtama/TK',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 9.8,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progressVal,
                        minHeight: 5,
                        backgroundColor: Colors.white12,
                        valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                'Kencana Agri • $_afdeling',
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 9.0,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportExcelProfesional() async {
    if (_isExporting) return;
    await _saveData(showSnack: false);
    setState(() => _isExporting = true);

    try {
      final excel = xls.Excel.createExcel();
      final defaultSheet = excel.getDefaultSheet();
      final sheetRekapJenis = excel['Rekapitulasi'];
      final sheetPerHari = excel['Rincian_Blok'];
      final sheetMasterKerja = excel['Master_Blok_Kerja'];

      if (defaultSheet != null && defaultSheet != 'Rekapitulasi') {
        excel.delete(defaultSheet);
      }

      final tglStr = DateFormat('dd-MM-yyyy').format(_tanggal);

      final titleStyle = xls.CellStyle(
        bold: true,
        fontSize: 12,
        fontColorHex: xls.ExcelColor.fromHexString('#FFFFFF'),
        backgroundColorHex: xls.ExcelColor.fromHexString('#1E293B'),
        horizontalAlign: xls.HorizontalAlign.Left,
        verticalAlign: xls.VerticalAlign.Center,
      );

      final headerStyle = xls.CellStyle(
        bold: true,
        fontSize: 10,
        fontColorHex: xls.ExcelColor.fromHexString('#FFFFFF'),
        backgroundColorHex: xls.ExcelColor.fromHexString('#2D4A3E'),
        horizontalAlign: xls.HorizontalAlign.Center,
        verticalAlign: xls.VerticalAlign.Center,
      );

      final zebraStyle = xls.CellStyle(
        backgroundColorHex: xls.ExcelColor.fromHexString('#F8FAFC'),
        verticalAlign: xls.VerticalAlign.Center,
      );

      final totalStyle = xls.CellStyle(
        bold: true,
        fontSize: 10,
        fontColorHex: xls.ExcelColor.fromHexString('#0F172A'),
        backgroundColorHex: xls.ExcelColor.fromHexString('#DCE5DF'),
        verticalAlign: xls.VerticalAlign.Center,
      );

      void gayakanBaris(
          xls.Sheet s, int rowIndex, xls.CellStyle style, int colCount) {
        for (var c = 0; c < colCount; c++) {
          s
              .cell(xls.CellIndex.indexByColumnRow(
                  columnIndex: c, rowIndex: rowIndex))
              .cellStyle = style;
        }
      }

      sheetRekapJenis.appendRow([
        xls.TextCellValue('LAPORAN TOTAL PER JENIS KERJA — $_afdeling'),
        xls.TextCellValue('Tanggal: $tglStr'),
        xls.TextCellValue('Kemandoran: $_kemandoran'),
      ]);
      gayakanBaris(sheetRekapJenis, 0, titleStyle, 13);

      final rekapHeaders = [
        'Jenis Pekerjaan',
        'Daftar Blok',
        'Jumlah Blok',
        'Luasan Rencana (Ha)',
        'Kebutuhan Material',
        'Realisasi HI',
        'Realisasi SHI',
        'Mat Pakai HI',
        'Mat Pakai SHI',
        'Sisa Luas (Ha)',
        'Sisa Material',
        '% Luasan',
        '% Material',
      ];
      sheetRekapJenis.appendRow(
        rekapHeaders.map((h) => xls.TextCellValue(h)).toList(),
      );
      gayakanBaris(sheetRekapJenis, 1, headerStyle, rekapHeaders.length);

      int sumBlok = 0;
      double sumLuas = 0,
          sumKeb = 0,
          sumHi = 0,
          sumShi = 0,
          sumMatHi = 0,
          sumMatShi = 0,
          sumSisaHa = 0,
          sumSisaMat = 0;

      var rIdx = 2;
      for (final p in _jenisPekerjaan) {
        final rows = _listByPekerjaan(p);
        final ring = _ringkasanPekerjaan(p);
        final blokGabung = rows.map((e) => e.blok).toSet().join(', ');

        final jmlBlok = rows.length;
        final luasV = ring['luas'] ?? 0;
        final kebV = ring['kebutuhan'] ?? 0;
        final hiV = ring['hi'] ?? 0;
        final shiV = ring['shi'] ?? 0;
        final matHiV = ring['pakaiHi'] ?? 0;
        final matShiV = ring['pakaiShi'] ?? 0;
        final sisaHaV = ring['sisaHa'] ?? 0;
        final sisaMatV = ring['sisaMaterial'] ?? 0;
        final pctLuasV = ring['persenLuas'] ?? 0;
        final pctMatV = ring['persenMaterial'] ?? 0;

        sumBlok += jmlBlok;
        sumLuas += luasV;
        sumKeb += kebV;
        sumHi += hiV;
        sumShi += shiV;
        sumMatHi += matHiV;
        sumMatShi += matShiV;
        sumSisaHa += sisaHaV;
        sumSisaMat += sisaMatV;

        sheetRekapJenis.appendRow([
          xls.TextCellValue(p),
          xls.TextCellValue(blokGabung),
          xls.IntCellValue(jmlBlok),
          xls.DoubleCellValue(luasV),
          xls.DoubleCellValue(kebV),
          xls.DoubleCellValue(hiV),
          xls.DoubleCellValue(shiV),
          xls.DoubleCellValue(matHiV),
          xls.DoubleCellValue(matShiV),
          xls.DoubleCellValue(sisaHaV),
          xls.DoubleCellValue(sisaMatV),
          xls.DoubleCellValue(pctLuasV),
          xls.DoubleCellValue(pctMatV),
        ]);
        if (rIdx.isOdd) {
          gayakanBaris(sheetRekapJenis, rIdx, zebraStyle, rekapHeaders.length);
        }
        rIdx++;
      }

      final totalPctLuas = sumLuas > 0
          ? ((sumShi / sumLuas) * 100.0).clamp(0.0, 100.0)
          : 0.0;
      final totalPctMat = sumKeb > 0
          ? ((sumMatShi / sumKeb) * 100.0).clamp(0.0, 100.0)
          : 0.0;
      sheetRekapJenis.appendRow([
        xls.TextCellValue('TOTAL KESELURUHAN'),
        xls.TextCellValue(''),
        xls.IntCellValue(sumBlok),
        xls.DoubleCellValue(sumLuas),
        xls.DoubleCellValue(sumKeb),
        xls.DoubleCellValue(sumHi),
        xls.DoubleCellValue(sumShi),
        xls.DoubleCellValue(sumMatHi),
        xls.DoubleCellValue(sumMatShi),
        xls.DoubleCellValue(sumSisaHa),
        xls.DoubleCellValue(sumSisaMat),
        xls.DoubleCellValue(totalPctLuas),
        xls.DoubleCellValue(totalPctMat),
      ]);
      gayakanBaris(sheetRekapJenis, rIdx, totalStyle, rekapHeaders.length);

      final hariHeaders = [
        'Tanggal',
        'Afdeling',
        'Kemandoran',
        'Jenis Pekerjaan',
        'Blok',
        'Opsi Blok',
        'Luas Rencana (Ha)',
        'Pokok',
        'Rencana',
        'Satuan',
        'Realisasi HI',
        'Realisasi SHI',
        'TK HI',
        'Output Ha/TK',
        'Output Kg/TK (Pupuk)',
        'Sisa Luas (Ha)',
        '% Luasan',
        'Material Utama',
        'Dosis',
        'Kebutuhan Material',
        'Pakai HI',
        'Pakai SHI',
        'Sisa Material',
        '% Material',
      ];
      sheetPerHari.appendRow(
        hariHeaders.map((h) => xls.TextCellValue(h)).toList(),
      );
      gayakanBaris(sheetPerHari, 0, headerStyle, hariHeaders.length);

      var dIdx = 1;
      for (final r in _items) {
        sheetPerHari.appendRow([
          xls.TextCellValue(r.tanggal.isNotEmpty ? r.tanggal : tglStr),
          xls.TextCellValue(r.afdeling),
          xls.TextCellValue(r.kemandoran),
          xls.TextCellValue(r.pekerjaan),
          xls.TextCellValue(r.blok),
          xls.TextCellValue(modeSatuanBlokLabel(r.modeSatuan)),
          xls.DoubleCellValue(r.luasRencana),
          xls.IntCellValue(r.pokok),
          xls.DoubleCellValue(r.planBlok),
          xls.TextCellValue(r.satuanPlan),
          xls.DoubleCellValue(r.realisasiHiAman),
          xls.DoubleCellValue(r.realisasiShiAman),
          xls.IntCellValue(r.jumlahTk),
          xls.DoubleCellValue(r.outputHaPerTk),
          xls.DoubleCellValue(r.outputKgPerTk),
          xls.DoubleCellValue(r.sisaHa),
          xls.DoubleCellValue(r.persenLuasan),
          xls.TextCellValue(r.namaMaterial),
          xls.DoubleCellValue(r.dosis),
          xls.DoubleCellValue(r.kebutuhanEfektif),
          xls.DoubleCellValue(r.pakaiMaterialHiAman),
          xls.DoubleCellValue(r.pakaiMaterialShiAman),
          xls.DoubleCellValue(r.sisaMaterial),
          xls.DoubleCellValue(r.persenMaterial),
        ]);
        if (dIdx.isEven) {
          gayakanBaris(sheetPerHari, dIdx, zebraStyle, hariHeaders.length);
        }
        dIdx++;
      }

      final masterHeaders = [
        'Afdeling',
        'Kemandoran',
        'Jenis Pekerjaan',
        'Blok',
        'Opsi Blok',
        'Luas (Ha)',
        'Pokok',
        'Rencana',
        'Satuan',
        'Material & Dosis',
      ];
      sheetMasterKerja.appendRow(
        masterHeaders.map((h) => xls.TextCellValue(h)).toList(),
      );
      gayakanBaris(sheetMasterKerja, 0, headerStyle, masterHeaders.length);

      var mIdx = 1;
      for (final m in _masterBlokKerja) {
        final listMatStr = m.materialList
            .map((x) =>
                '${x.nama}: ${_fmtNum(x.dosis)} ${x.satuan}/${x.basisDosis}')
            .join(' | ');
        sheetMasterKerja.appendRow([
          xls.TextCellValue(m.afdeling),
          xls.TextCellValue(m.kemandoran),
          xls.TextCellValue(m.pekerjaan),
          xls.TextCellValue(m.kodeBlok),
          xls.TextCellValue(modeSatuanBlokLabel(m.modeSatuan)),
          xls.DoubleCellValue(m.luasHa),
          xls.IntCellValue(m.pokok),
          xls.DoubleCellValue(m.rencanaEfektif),
          xls.TextCellValue(m.satuanRencana),
          xls.TextCellValue(listMatStr),
        ]);
        if (mIdx.isEven) {
          gayakanBaris(sheetMasterKerja, mIdx, zebraStyle, masterHeaders.length);
        }
        mIdx++;
      }

      final bytes = excel.encode();
      if (bytes == null) return;
      final dir = await getTemporaryDirectory();
      final fileName =
          'Rekap_Ops_${_afdeling.replaceAll(' ', '_')}_$tglStr.xlsx';
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);

      if (mounted) {
        await Share.shareXFiles(
          [
            XFile(
              file.path,
              mimeType:
                  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            ),
          ],
          text:
              'Rekapan Excel Harian & Rekap Total Jenis Kerja ($_afdeling - $tglStr)',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              backgroundColor: Colors.red,
              content: Text('Gagal export Excel: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _tampilkanSheetLaporanWa() async {
    await _saveData(showSnack: false);
    if (!mounted) return;
    String tabAktif = 'per_jenis';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setModal) {
          final rawRowsPoster =
              _semuaBlokRiwayatAfdeling(hanyaPekerjaan: _activePekerjaan);
          final rowsPoster = rawRowsPoster.isNotEmpty
              ? rawRowsPoster
              : _listByPekerjaan(_activePekerjaan);
          final ringAktif = _ringkasanPekerjaan(_activePekerjaan);
          final teksWa = tabAktif == 'per_jenis'
              ? _susunWaPerJenisKerjaAktif()
              : _susunWaRekapitulasiPerJenisTab();

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Laporan WA & Poster Sawit Kencana Agri',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF064E3B)),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: Text('WA $_activePekerjaan'),
                            selected: tabAktif == 'per_jenis',
                            selectedColor: const Color(0xFF065F46),
                            labelStyle: TextStyle(
                                color: tabAktif == 'per_jenis'
                                    ? Colors.white
                                    : Colors.black87,
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold),
                            onSelected: (_) =>
                                setModal(() => tabAktif = 'per_jenis'),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('WA Semua Pekerjaan'),
                            selected: tabAktif == 'rekap_tab',
                            selectedColor: const Color(0xFF065F46),
                            labelStyle: TextStyle(
                                color: tabAktif == 'rekap_tab'
                                    ? Colors.white
                                    : Colors.black87,
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold),
                            onSelected: (_) =>
                                setModal(() => tabAktif = 'rekap_tab'),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Poster Sawit (HD PNG)'),
                            selected: tabAktif == 'poster_img',
                            selectedColor: const Color(0xFF065F46),
                            labelStyle: TextStyle(
                                color: tabAktif == 'poster_img'
                                    ? Colors.white
                                    : Colors.black87,
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold),
                            onSelected: (_) =>
                                setModal(() => tabAktif = 'poster_img'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (tabAktif != 'poster_img') ...[
                      Container(
                        constraints: const BoxConstraints(maxHeight: 290),
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: SingleChildScrollView(
                          child: SelectableText(
                            teksWa,
                            style: const TextStyle(fontSize: 11.5, height: 1.35),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            Share.share(teksWa);
                          },
                          icon: const Icon(Icons.send, size: 18),
                          label: Text(
                            tabAktif == 'per_jenis'
                                ? 'Kirim WA $_activePekerjaan'
                                : 'Kirim WA Rekapitulasi per Tab',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _posterScope,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Isi Poster',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: const [
                                DropdownMenuItem(
                                    value: 'rekap_semua',
                                    child: Text('Rekap Per Jenis Kerja',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 11.5))),
                                DropdownMenuItem(
                                    value: 'per_jenis',
                                    child: Text('Jenis Aktif Saja',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 11.5))),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setModal(() => _posterScope = v);
                                  if (mounted) setState(() => _posterScope = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<PosterTemplateStyle>(
                              value: _posterStyle,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Template Poster',
                                isDense: true,
                                border: OutlineInputBorder(),
                              ),
                              items: PosterTemplateStyle.values
                                  .map((st) => DropdownMenuItem(
                                        value: st,
                                        child: Text(posterTemplateLabel(st),
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                const TextStyle(fontSize: 11.5)),
                                      ))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModal(() => _posterStyle = v);
                                  if (mounted) setState(() => _posterStyle = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        constraints:
                            const BoxConstraints(minHeight: 220, maxHeight: 380),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF022C22),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: const Color(0xFF10B981).withOpacity(0.35)),
                        ),
                        child: SingleChildScrollView(
                          child: Center(
                            child: RepaintBoundary(
                              key: _posterKey,
                              child: _buildPosterCanvas(rowsPoster, ringAktif),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF065F46),
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: const Color(0xFF1E3A34),
                            disabledForegroundColor: Colors.white70,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: _isGeneratingPoster
                              ? null
                              : () async {
                                  setModal(() {});
                                  await _bagikanGambarPoster(
                                      anchorContext: innerCtx);
                                  if (innerCtx.mounted) setModal(() {});
                                },
                          icon: Icon(
                              _isGeneratingPoster
                                  ? Icons.hourglass_top
                                  : Icons.image_rounded,
                              size: 18),
                          label: Text(
                            _isGeneratingPoster
                                ? 'Membuat Poster HD...'
                                : 'Bagikan Gambar Poster (HD PNG)',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tglStr = _formatTanggalAman(_tanggal, pattern: 'dd MMM yyyy');
    final jamStr = DateFormat('HH:mm:ss').format(_jamNow);
    final rowsAktif = _listByPekerjaan(_activePekerjaan);
    final ringAktif = _ringkasanPekerjaan(_activePekerjaan);
    final isPupukAktif = _activePekerjaan.toLowerCase().contains('pupuk');
    final satMatAktif =
        _defaultSatuanMaterial[_activePekerjaan] ?? (isPupukAktif ? 'Kg' : 'L');
    final unitItems = <String>{..._afdelingList, _afdeling}.toList();

    final hiAcuanAktif =
        isPupukAktif ? (ringAktif['hiKg'] ?? 0) : (ringAktif['hi'] ?? 0);
    final shiAcuanAktif =
        isPupukAktif ? (ringAktif['shiKg'] ?? 0) : (ringAktif['shi'] ?? 0);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF042F2E),
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('HOME MATERIAL & PERAWATAN',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
            Text('Multi-Tanggal, Cloud Sync, Kunci Host & Poster',
                style: TextStyle(fontSize: 10.5, color: Color(0xFFA7F3D0))),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Pantau Real-Time Tim',
            onPressed: () => _mulaiRealtimeMonitor(silent: false),
            icon: Icon(
              _isRealtimePolling ? Icons.sync : Icons.sensors_rounded,
              color: const Color(0xFF34D399),
            ),
          ),
          IconButton(
            tooltip: 'Sinkronisasi Cloud & Kunci Host',
            onPressed: _dialogCloudDanKunciHost,
            icon: Icon(
              _cloudConfig.lockedByHost
                  ? Icons.lock_rounded
                  : Icons.cloud_sync_rounded,
              color: _cloudConfig.lockedByHost
                  ? const Color(0xFFFACC15)
                  : Colors.white,
            ),
          ),
          IconButton(
            tooltip: 'Master Jenis Kerja & Blok',
            onPressed: _dialogMasterPerJenisKerja,
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF065F46),
        foregroundColor: Colors.white,
        onPressed: () => _dialogFormBlokMenyesuaikanMaster(),
        icon: const Icon(Icons.add),
        label: Text('Input $_activePekerjaan',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF064E3B)))
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF042F2E),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: const Color(0xFFFACC15).withOpacity(0.55)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('$jamStr WITA',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w900)),
                      Text(
                          '$_afdeling • $_kemandoran • $tglStr${_cloudConfig.lockedByHost ? " • LOCK" : ""}',
                          style: const TextStyle(
                              color: Color(0xFFA7F3D0),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  await _saveData();
                                  if (!mounted) return;
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _tanggal,
                                    firstDate: DateTime(2023, 1, 1),
                                    lastDate: DateTime(2035, 12, 31),
                                  );
                                  if (picked != null) {
                                    setState(() => _tanggal = picked);
                                    await _loadData();
                                  }
                                },
                                icon:
                                    const Icon(Icons.calendar_today, size: 15),
                                label: Text(tglStr,
                                    style: const TextStyle(fontSize: 12)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _lanjutkanLaporanKeTanggalBerikutnya,
                                icon: const Icon(Icons.skip_next_rounded,
                                    size: 16),
                                label: const Text('Lanjut Besok',
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _afdeling,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Afdeling',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                items: unitItems
                                    .map((u) => DropdownMenuItem(
                                        value: u,
                                        child: Text(u,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontSize: 12))))
                                    .toList(),
                                onChanged: (val) async {
                                  if (val == null) return;
                                  await _saveData();
                                  setState(() => _afdeling = val);
                                  await _loadData();
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _kemandoranList.contains(_kemandoran)
                                    ? _kemandoran
                                    : (_kemandoranList.isNotEmpty
                                        ? _kemandoranList.first
                                        : 'Kemandoran 1'),
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Kemandoran',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                items: _kemandoranList
                                    .map((k) => DropdownMenuItem(
                                        value: k,
                                        child: Text(k,
                                            style: const TextStyle(
                                                fontSize: 12))))
                                    .toList(),
                                onChanged: (v) async {
                                  if (v == null) return;
                                  setState(() => _kemandoran = v);
                                  await _saveData();
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: _jenisPekerjaan.map((p) {
                              final sel = _activePekerjaan == p;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(p),
                                  selected: sel,
                                  selectedColor: const Color(0xFF065F46),
                                  labelStyle: TextStyle(
                                    color: sel
                                        ? Colors.white
                                        : const Color(0xFF064E3B),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                  onSelected: (_) =>
                                      setState(() => _activePekerjaan = p),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF064E3B),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'LAPORAN TOTAL — $_activePekerjaan (${rowsAktif.length} Blok)',
                        style: const TextStyle(
                            color: Color(0xFFFACC15),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Luas Rencana: ${_fmtNum(ringAktif['luas'] ?? 0)} Ha | Keb. Mat: ${_fmtNum(ringAktif['kebutuhan'] ?? 0)} $satMatAktif',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'HI / SHI: ${_fmtNum(hiAcuanAktif)} / ${_fmtNum(shiAcuanAktif)} | Sisa Luas: ${_fmtNum(ringAktif['sisaHa'] ?? 0)} Ha | Sisa Mat: ${_fmtNum(ringAktif['sisaMaterial'] ?? 0)} $satMatAktif',
                        style: const TextStyle(
                            color: Color(0xFFA7F3D0),
                            fontSize: 11,
                            fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '% Luasan Realisasi: ${_fmtNum(ringAktif['persenLuas'] ?? 0, dec: 1)}%  |  % Material: ${_fmtNum(ringAktif['persenMaterial'] ?? 0, dec: 1)}%',
                        style: const TextStyle(
                            color: Color(0xFFFEF08A),
                            fontSize: 11,
                            fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isPupukAktif
                            ? 'TK HI: ${(ringAktif['totalTk'] ?? 0).toInt()} Org | Output/TK: ${_fmtNum(ringAktif['outputHaPerTk'] ?? 0)} Ha/TK • ${_fmtNum(ringAktif['outputKgPerTk'] ?? 0, dec: 0)} Kg/TK'
                            : 'TK HI: ${(ringAktif['totalTk'] ?? 0).toInt()} Org | Output/TK: ${_fmtNum(ringAktif['outputHaPerTk'] ?? 0)} Ha/TK',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (rowsAktif.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Text(
                      'Belum ada realisasi $_activePekerjaan untuk tanggal $tglStr. Tekan "Input $_activePekerjaan" atau "Lanjut Besok".',
                      textAlign: TextAlign.center,
                      style:
                          const TextStyle(color: Colors.black54, fontSize: 12),
                    ),
                  )
                else
                  ...rowsAktif.map((item) {
                    final itemPupuk = item.isPemupukan;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Blok ${item.blok} • ${item.kemandoran} (${modeSatuanBlokLabel(item.modeSatuan)})',
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF064E3B)),
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextButton.icon(
                                      style: TextButton.styleFrom(
                                          foregroundColor:
                                              const Color(0xFF1D4ED8),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6)),
                                      onPressed: () =>
                                          _dialogFormBlokMenyesuaikanMaster(
                                              existing: item),
                                      icon: const Icon(Icons.edit, size: 16),
                                      label: const Text('Edit',
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold)),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.delete_outline,
                                          color: Colors.red, size: 18),
                                      onPressed: () =>
                                          _hapusItemRealisasi(item),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Text(
                              'Luas Rencana: ${_fmtNum(item.luasRencana)} Ha | Keb. Mat: ${_fmtNum(item.kebutuhanEfektif)} ${item.satuanMaterial}',
                              style: const TextStyle(
                                  fontSize: 11.5, color: Colors.black87),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              itemPupuk
                                  ? 'Kg HI/SHI: ${_fmtNum(item.realisasiHiKgAman, dec: 0)} / ${_fmtNum(item.realisasiShiKgAman, dec: 0)} Kg | Ha HI/SHI: ${_fmtNum(item.realisasiHaPupukHiAman)} / ${_fmtNum(item.realisasiHaPupukShiAman)} Ha | Sisa Ha: ${_fmtNum(item.sisaHa)} Ha (${_fmtNum(item.persenLuasan, dec: 1)}%)'
                                  : 'Real HI/SHI: ${_fmtNum(item.realisasiHiAman)} / ${_fmtNum(item.realisasiShiAman)} ${item.satuanPlan} | Sisa Ha: ${_fmtNum(item.sisaHa)} Ha (% Luas: ${_fmtNum(item.persenLuasan, dec: 1)}%)',
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF065F46)),
                            ),
                            if (item.jumlahTk > 0) ...[
                              const SizedBox(height: 2),
                              Text(
                                itemPupuk
                                    ? 'TK HI: ${item.jumlahTk} Org | Output/TK: ${_fmtNum(item.outputHaPerTk)} Ha/TK • ${_fmtNum(item.outputKgPerTk, dec: 0)} Kg/TK'
                                    : 'TK HI: ${item.jumlahTk} Org | Output/TK: ${_fmtNum(item.outputHaPerTk)} Ha/TK',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF047857)),
                              ),
                            ],
                            const SizedBox(height: 2),
                            Text(
                              itemPupuk && item.satuanMaterial.toLowerCase() == 'kg' ? '1. ${item.namaMaterial} HI/SHI: ${_fmtNum(item.pakaiMaterialHiAman, dec: 0)} / ${_fmtNum(item.pakaiMaterialShiAman, dec: 0)} ${item.satuanMaterial} | Sisa: ${_fmtNum(item.sisaMaterial, dec: 0)} ${item.satuanMaterial} (% Mat: ${_fmtNum(item.persenMaterial, dec: 1)}%)' : '1. ${item.namaMaterial} HI/SHI: ${_fmtNum(item.pakaiMaterialHiAman)} / ${_fmtNum(item.pakaiMaterialShiAman)} ${item.satuanMaterial} | Sisa: ${_fmtNum(item.sisaMaterial)} ${item.satuanMaterial} (% Mat: ${_fmtNum(item.persenMaterial, dec: 1)}%)',
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFB45309)),
                            ),
                            ...item.materialTambahan.asMap().entries.map((e) {
                              final idx = e.key + 2;
                              final m = e.value;
                              return Text(
                                itemPupuk && m.satuan.toLowerCase() == 'kg' ? '$idx. ${m.nama} HI/SHI: ${_fmtNum(m.pakaiHiAman, dec: 0)} / ${_fmtNum(m.pakaiShiAman, dec: 0)} ${m.satuan} | Sisa: ${_fmtNum(m.sisaMaterial, dec: 0)} ${m.satuan} (% Mat: ${_fmtNum(m.persenPakai, dec: 1)}%)' : '$idx. ${m.nama} HI/SHI: ${_fmtNum(m.pakaiHiAman)} / ${_fmtNum(m.pakaiShiAman)} ${m.satuan} | Sisa: ${_fmtNum(m.sisaMaterial)} ${m.satuan} (% Mat: ${_fmtNum(m.persenPakai, dec: 1)}%)',
                                style: const TextStyle(
                                    fontSize: 11, color: Color(0xFF1D4ED8)),
                              );
                            }),
                          ],
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF064E3B),
                          side: const BorderSide(color: Color(0xFF064E3B)),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _isSyncingCloud
                            ? null
                            : () => _sinkronkanKeCloud(pullFirst: true),
                        icon: Icon(
                            _isSyncingCloud
                                ? Icons.hourglass_top
                                : Icons.cloud_upload_rounded,
                            size: 17),
                        label: Text(
                            _isSyncingCloud ? 'Sync...' : 'Sync Cloud',
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFB45309),
                          side: const BorderSide(color: Color(0xFFB45309)),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _exportExcelProfesional,
                        icon: Icon(
                            _isExporting
                                ? Icons.hourglass_top
                                : Icons.table_view_rounded,
                            size: 17),
                        label: Text(
                            _isExporting ? 'Proses...' : 'Excel',
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _tampilkanSheetLaporanWa,
                        icon: const Icon(Icons.campaign_rounded, size: 17),
                        label: const Text('Laporan WA',
                            style: TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _SawitPosterBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final skyPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, size.height),
        const [
          Color(0xFF0F766E),
          Color(0xFF14532D),
          Color(0xFF052E16),
        ],
      );
    canvas.drawRect(Offset.zero & size, skyPaint);

    final sunGlow = Paint()
      ..shader = ui.Gradient.radial(
        Offset(size.width * 0.82, size.height * 0.16),
        size.width * 0.35,
        [
          const Color(0xFFFACC15).withOpacity(0.32),
          const Color(0xFFFACC15).withOpacity(0.0),
        ],
      );
    canvas.drawCircle(
      Offset(size.width * 0.82, size.height * 0.16),
      size.width * 0.35,
      sunGlow,
    );

    final trunkPaint = Paint()
      ..color = const Color(0xFF021A12).withOpacity(0.55)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    final frondPaint = Paint()
      ..color = const Color(0xFF15803D).withOpacity(0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    void gambarPohonSawit(Offset pangkal, Offset puncak) {
      canvas.drawLine(pangkal, puncak, trunkPaint);
      for (var i = -3; i <= 3; i++) {
        final angle = -math.pi / 2 + i * 0.42;
        final ujung = Offset(
          puncak.dx + math.cos(angle) * 44,
          puncak.dy + math.sin(angle) * 28 + (i.abs() * 3),
        );
        final ctrl = Offset(
          (puncak.dx + ujung.dx) / 2,
          (puncak.dy + ujung.dy) / 2 - 10,
        );
        final path = Path()
          ..moveTo(puncak.dx, puncak.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, ujung.dx, ujung.dy);
        canvas.drawPath(path, frondPaint);
      }
    }

    gambarPohonSawit(
      Offset(size.width * 0.10, size.height * 0.45),
      Offset(size.width * 0.15, size.height * 0.22),
    );
    gambarPohonSawit(
      Offset(size.width * 0.90, size.height * 0.55),
      Offset(size.width * 0.84, size.height * 0.30),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _KencanaAgriLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final leafPaint = Paint()
      ..color = const Color(0xFF064E3B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(c.dx, c.dy + 13),
      Offset(c.dx, c.dy - 11),
      leafPaint,
    );

    for (final dy in [-7.0, -1.0, 5.0]) {
      canvas.drawLine(
        Offset(c.dx, c.dy + dy),
        Offset(c.dx - 9, c.dy + dy - 5),
        leafPaint,
      );
      canvas.drawLine(
        Offset(c.dx, c.dy + dy),
        Offset(c.dx + 9, c.dy + dy - 5),
        leafPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}


class _KencanaAgriEmblemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bannerH = h * 0.255;
    final bannerTop = h - bannerH;
    final crownBottom = bannerTop - (h * 0.018);

    final cx = w * 0.5;
    final baseY = crownBottom;
    final radX = w * 0.445;
    final radY = crownBottom * 0.95;

    // Kipas setengah lingkaran hijau tua
    final greenPaint = Paint()
      ..color = const Color(0xFF0A6837)
      ..style = PaintingStyle.fill;

    final crownRect = Rect.fromCenter(
      center: Offset(cx, baseY - radY * 0.03),
      width: radX * 2,
      height: radY * 2,
    );
    canvas.drawArc(crownRect, math.pi, math.pi, true, greenPaint);

    // Garis belahan membentuk 5 cuping daun sawit
    final slitPaint = Paint()
      ..color = const Color(0xFFF1F5F9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, w * 0.035)
      ..strokeCap = StrokeCap.round;

    final slitAngles = [-2.68, -2.22, -0.92, -0.46];
    for (final ang in slitAngles) {
      final pStart = Offset(
        cx + math.cos(ang) * (radX * 0.35),
        baseY - radY * 0.03 + math.sin(ang) * (radY * 0.35),
      );
      final pEnd = Offset(
        cx + math.cos(ang) * (radX * 1.03),
        baseY - radY * 0.03 + math.sin(ang) * (radY * 1.03),
      );
      canvas.drawLine(pStart, pEnd, slitPaint);
    }

    // Tulang kipas & pangkal kuning cerah menyatu di bawah
    final veinPaint = Paint()
      ..color = const Color(0xFFE6E600)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.35, w * 0.031)
      ..strokeCap = StrokeCap.round;

    final pangkal = Offset(cx, baseY - 0.5);
    final targets = [
      Offset(cx - w * 0.355, baseY - crownBottom * 0.30),
      Offset(cx - w * 0.215, baseY - crownBottom * 0.68),
      Offset(cx, baseY - crownBottom * 0.86),
      Offset(cx + w * 0.215, baseY - crownBottom * 0.68),
      Offset(cx + w * 0.355, baseY - crownBottom * 0.30),
    ];

    for (final tgt in targets) {
      final ctrl = Offset(
        (pangkal.dx + tgt.dx) * 0.5,
        (pangkal.dy + tgt.dy) * 0.56,
      );
      final path = Path()
        ..moveTo(pangkal.dx, pangkal.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, tgt.dx, tgt.dy);
      canvas.drawPath(path, veinPaint);
    }

    canvas.drawCircle(
      Offset(cx, baseY - 1.0),
      math.max(1.7, w * 0.038),
      Paint()..color = const Color(0xFFE6E600),
    );

    // Banner keemasan bawah dengan tulisan KENCANA
    final bannerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.055, bannerTop, w * 0.89, bannerH),
      Radius.circular(math.max(1.5, bannerH * 0.14)),
    );
    canvas.drawRRect(
      bannerRect,
      Paint()
        ..color = const Color(0xFF9C8412)
        ..style = PaintingStyle.fill,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: 'KENCANA',
        style: TextStyle(
          color: Colors.white,
          fontSize: math.max(6.0, bannerH * 0.66),
          fontWeight: FontWeight.w600,
          letterSpacing: 0.65,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: w * 0.85);

    tp.paint(
      canvas,
      Offset(
        cx - tp.width / 2,
        bannerTop + (bannerH - tp.height) / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
