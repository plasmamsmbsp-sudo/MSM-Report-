import 'dart:convert';

enum JenisTemplate {
  panenDual,
  singleTarget,
  multiSubTarget,
  lhpPanen,
  restanPanen,
  lhpRestanGabungan,
}

class PemanenLhpItem {
  String nama;
  int jjg;
  double ha;
  double brndl;

  PemanenLhpItem({
    required this.nama,
    this.jjg = 0,
    this.ha = 0,
    this.brndl = 0,
  });

  Map<String, dynamic> toMap() => {
        'nama': nama,
        'jjg': jjg,
        'ha': ha,
        'brndl': brndl,
      };

  factory PemanenLhpItem.fromMap(Map<String, dynamic> map) => PemanenLhpItem(
        nama: map['nama'] ?? '',
        jjg: (map['jjg'] ?? 0).toInt(),
        ha: (map['ha'] ?? 0).toDouble(),
        brndl: (map['brndl'] ?? 0).toDouble(),
      );
}

class BlokLhpItem {
  String kodeBlok;
  bool isScoutHarvesting;
  List<PemanenLhpItem> pemanenList;

  BlokLhpItem({
    required this.kodeBlok,
    this.isScoutHarvesting = false,
    this.pemanenList = const [],
  });

  int get totalJjg => pemanenList.fold<int>(0, (s, e) => s + e.jjg);
  double get totalHa => pemanenList.fold<double>(0, (s, e) => s + e.ha);
  double get totalBrndl => pemanenList.fold<double>(0, (s, e) => s + e.brndl);
  int get totalHk => pemanenList.where((e) => e.nama.trim().isNotEmpty).length;

  Map<String, dynamic> toMap() => {
        'kodeBlok': kodeBlok,
        'isScoutHarvesting': isScoutHarvesting,
        'pemanenList': pemanenList.map((e) => e.toMap()).toList(),
      };

  factory BlokLhpItem.fromMap(Map<String, dynamic> map) => BlokLhpItem(
        kodeBlok: map['kodeBlok'] ?? '',
        isScoutHarvesting: map['isScoutHarvesting'] ?? false,
        pemanenList: List<PemanenLhpItem>.from(
            (map['pemanenList'] ?? []).map((e) => PemanenLhpItem.fromMap(e))),
      );
}

class RestanBlokEntry {
  String blok;
  int jjg;
  double kg;
  double brndlKg;

  RestanBlokEntry({
    required this.blok,
    this.jjg = 0,
    this.kg = 0,
    this.brndlKg = 0,
  });

  Map<String, dynamic> toMap() => {
        'blok': blok,
        'jjg': jjg,
        'kg': kg,
        'brndlKg': brndlKg,
      };

  factory RestanBlokEntry.fromMap(Map<String, dynamic> map) => RestanBlokEntry(
        blok: map['blok'] ?? '',
        jjg: (map['jjg'] ?? 0).toInt(),
        kg: (map['kg'] ?? 0).toDouble(),
        brndlKg: (map['brndlKg'] ?? 0).toDouble(),
      );
}

class RestanData {
  int restanKmrnJjg;
  double restanKmrnKg;
  int panenHiJjg;
  double panenHiKg;
  double brondolKg;
  List<RestanBlokEntry> panenPerBlokList;
  List<RestanBlokEntry> kirimList;
  List<RestanBlokEntry> blokRestanList;
  List<RestanBlokEntry> terminalRestanList;

  RestanData({
    this.restanKmrnJjg = 0,
    this.restanKmrnKg = 0,
    this.panenHiJjg = 0,
    this.panenHiKg = 0,
    this.brondolKg = 0,
    this.panenPerBlokList = const [],
    this.kirimList = const [],
    this.blokRestanList = const [],
    this.terminalRestanList = const [],
  });

  int get totalKirimJjg => kirimList.fold<int>(0, (s, e) => s + e.jjg);
  double get totalKirimKg => kirimList.fold<double>(0, (s, e) => s + e.kg);
  double get totalKirimBrndlKg =>
      kirimList.fold<double>(0, (s, e) => s + e.brndlKg);

  int get totalBlokRestanJjg =>
      blokRestanList.fold<int>(0, (s, e) => s + e.jjg);
  double get totalBlokRestanKg =>
      blokRestanList.fold<double>(0, (s, e) => s + e.kg);
  double get totalBlokRestanBrndlKg =>
      blokRestanList.fold<double>(0, (s, e) => s + e.brndlKg);

  int get totalTerminalJjg =>
      terminalRestanList.fold<int>(0, (s, e) => s + e.jjg);
  double get totalTerminalKg =>
      terminalRestanList.fold<double>(0, (s, e) => s + e.kg);
  double get totalTerminalBrndlKg =>
      terminalRestanList.fold<double>(0, (s, e) => s + e.brndlKg);

  int get restanHiJjg => totalBlokRestanJjg + totalTerminalJjg;
  double get restanHiKg => totalBlokRestanKg + totalTerminalKg;

  Map<String, dynamic> toMap() => {
        'restanKmrnJjg': restanKmrnJjg,
        'restanKmrnKg': restanKmrnKg,
        'panenHiJjg': panenHiJjg,
        'panenHiKg': panenHiKg,
        'brondolKg': brondolKg,
        'panenPerBlokList': panenPerBlokList.map((e) => e.toMap()).toList(),
        'kirimList': kirimList.map((e) => e.toMap()).toList(),
        'blokRestanList': blokRestanList.map((e) => e.toMap()).toList(),
        'terminalRestanList':
            terminalRestanList.map((e) => e.toMap()).toList(),
      };

  factory RestanData.fromMap(Map<String, dynamic> map) => RestanData(
        restanKmrnJjg: (map['restanKmrnJjg'] ?? 0).toInt(),
        restanKmrnKg: (map['restanKmrnKg'] ?? 0).toDouble(),
        panenHiJjg: (map['panenHiJjg'] ?? 0).toInt(),
        panenHiKg: (map['panenHiKg'] ?? 0).toDouble(),
        brondolKg: (map['brondolKg'] ?? 0).toDouble(),
        panenPerBlokList: List<RestanBlokEntry>.from(
            (map['panenPerBlokList'] ?? [])
                .map((e) => RestanBlokEntry.fromMap(e))),
        kirimList: List<RestanBlokEntry>.from(
            (map['kirimList'] ?? []).map((e) => RestanBlokEntry.fromMap(e))),
        blokRestanList: List<RestanBlokEntry>.from(
            (map['blokRestanList'] ?? [])
                .map((e) => RestanBlokEntry.fromMap(e))),
        terminalRestanList: List<RestanBlokEntry>.from(
            (map['terminalRestanList'] ?? [])
                .map((e) => RestanBlokEntry.fromMap(e))),
      );
}
class SubRealisasiItem {
  String subJudul;
  String periodeLabel;
  String ketHari;
  String satuan;
  double targetBulan;
  double hariKerjaEfektif;
  double targetPerHari;
  double targetShi;
  double actualHi;
  double actualShi;
  double sisaHari;
  double? bjr;
  int? jjgHi;
  int? jjgShi;

  SubRealisasiItem({
    required this.subJudul,
    this.periodeLabel = 'Des',
    this.ketHari = '',
    required this.satuan,
    this.targetBulan = 0,
    this.hariKerjaEfektif = 24,
    this.targetPerHari = 0,
    this.targetShi = 0,
    this.actualHi = 0,
    this.actualShi = 0,
    this.sisaHari = 0,
    this.bjr,
    this.jjgHi,
    this.jjgShi,
  });

  double get achievement =>
      targetBulan > 0 ? ((actualShi / targetBulan) * 100) : 0;
  double get sisaTarget {
    final s = targetBulan - actualShi;
    return s < 0 ? 0 : s;
  }

  double get targetActualPerHari =>
      sisaHari > 0 ? (sisaTarget / sisaHari) : sisaTarget;

  Map<String, dynamic> toMap() => {
        'subJudul': subJudul,
        'periodeLabel': periodeLabel,
        'ketHari': ketHari,
        'satuan': satuan,
        'targetBulan': targetBulan,
        'hariKerjaEfektif': hariKerjaEfektif,
        'targetPerHari': targetPerHari,
        'targetShi': targetShi,
        'actualHi': actualHi,
        'actualShi': actualShi,
        'sisaHari': sisaHari,
        'bjr': bjr,
        'jjgHi': jjgHi,
        'jjgShi': jjgShi,
      };

  factory SubRealisasiItem.fromMap(Map<String, dynamic> map) =>
      SubRealisasiItem(
        subJudul: map['subJudul'] ?? '',
        periodeLabel: map['periodeLabel'] ?? 'Des',
        ketHari: map['ketHari'] ?? '',
        satuan: map['satuan'] ?? 'Ha',
        targetBulan: (map['targetBulan'] ?? 0).toDouble(),
        hariKerjaEfektif: (map['hariKerjaEfektif'] ?? 24).toDouble(),
        targetPerHari: (map['targetPerHari'] ?? 0).toDouble(),
        targetShi: (map['targetShi'] ?? 0).toDouble(),
        actualHi: (map['actualHi'] ?? 0).toDouble(),
        actualShi: (map['actualShi'] ?? 0).toDouble(),
        sisaHari: (map['sisaHari'] ?? 0).toDouble(),
        bjr: map['bjr'] != null ? (map['bjr']).toDouble() : null,
        jjgHi: map['jjgHi'] != null ? (map['jjgHi']).toInt() : null,
        jjgShi: map['jjgShi'] != null ? (map['jjgShi']).toInt() : null,
      );
}

class RealisasiLaporan {
  String id;
  DateTime tanggal;
  String koperasi;
  String mandor;
  String kategoriId;
  String namaAktivitas;
  JenisTemplate jenisTemplate;
  List<SubRealisasiItem> items;
  List<BlokLhpItem> blokLhpList;
  RestanData? restanData;
  String catatan;
  bool isLockedByHost;
  String updatedBy;
  String updatedAtIso;

  RealisasiLaporan({
    required this.id,
    required this.tanggal,
    required this.koperasi,
    this.mandor = '',
    required this.kategoriId,
    required this.namaAktivitas,
    required this.jenisTemplate,
    this.items = const [],
    this.blokLhpList = const [],
    this.restanData,
    this.catatan = '',
    this.isLockedByHost = false,
    this.updatedBy = 'User',
    String? updatedAtIso,
  }) : updatedAtIso = updatedAtIso ?? DateTime.now().toIso8601String();

  Map<String, dynamic> toMap() => {
        'id': id,
        'tanggal': tanggal.toIso8601String(),
        'koperasi': koperasi,
        'mandor': mandor,
        'kategoriId': kategoriId,
        'namaAktivitas': namaAktivitas,
        'jenisTemplate': jenisTemplate.index,
        'items': items.map((x) => x.toMap()).toList(),
        'blokLhpList': blokLhpList.map((x) => x.toMap()).toList(),
        'restanData': restanData?.toMap(),
        'catatan': catatan,
        'isLockedByHost': isLockedByHost,
        'updatedBy': updatedBy,
        'updatedAtIso': updatedAtIso,
      };

  factory RealisasiLaporan.fromMap(Map<String, dynamic> map) => RealisasiLaporan(
        id: map['id'],
        tanggal: DateTime.parse(map['tanggal']),
        koperasi: map['koperasi'] ?? 'KOP. BSP',
        mandor: map['mandor'] ?? '',
        kategoriId: map['kategoriId'] ?? 'custom',
        namaAktivitas: map['namaAktivitas'] ?? '',
        jenisTemplate: JenisTemplate.values[map['jenisTemplate'] ?? 1],
        items: List<SubRealisasiItem>.from(
            (map['items'] ?? []).map((x) => SubRealisasiItem.fromMap(x))),
        blokLhpList: List<BlokLhpItem>.from(
            (map['blokLhpList'] ?? []).map((x) => BlokLhpItem.fromMap(x))),
        restanData: map['restanData'] != null
            ? RestanData.fromMap(map['restanData'])
            : null,
        catatan: map['catatan'] ?? '',
        isLockedByHost: map['isLockedByHost'] ?? false,
        updatedBy: map['updatedBy'] ?? 'User',
        updatedAtIso:
            map['updatedAtIso'] ?? DateTime.now().toIso8601String(),
      );

  String toJson() => json.encode(toMap());
  factory RealisasiLaporan.fromJson(String source) =>
      RealisasiLaporan.fromMap(json.decode(source));
}

class KategoriPekerjaanConfig {
  String id;
  String nama;
  JenisTemplate template;
  String defaultSatuan;
  List<String> defaultSubItems;

  KategoriPekerjaanConfig({
    required this.id,
    required this.nama,
    required this.template,
    required this.defaultSatuan,
    this.defaultSubItems = const [],
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'nama': nama,
        'template': template.index,
        'defaultSatuan': defaultSatuan,
        'defaultSubItems': defaultSubItems,
      };

  factory KategoriPekerjaanConfig.fromMap(Map<String, dynamic> map) =>
      KategoriPekerjaanConfig(
        id: map['id'],
        nama: map['nama'],
        template: JenisTemplate.values[map['template'] ?? 1],
        defaultSatuan: map['defaultSatuan'] ?? 'Ha',
        defaultSubItems: List<String>.from(map['defaultSubItems'] ?? []),
      );
}

class BlokMasterConfig {
  String kodeBlok;
  double bjr;

  BlokMasterConfig({
    required this.kodeBlok,
    required this.bjr,
  });

  Map<String, dynamic> toMap() => {
        'kodeBlok': kodeBlok,
        'bjr': bjr,
      };

  factory BlokMasterConfig.fromMap(Map<String, dynamic> map) => BlokMasterConfig(
        kodeBlok: map['kodeBlok'] ?? '',
        bjr: (map['bjr'] ?? 9.0).toDouble(),
      );
}
enum KategoriAbsensi {
  supervisi,
  tkPanen,
  tkRawat,
  tkLoading,
}

enum StatusKehadiran {
  hadir,
  sakit,
  izin,
  cuti,
  mangkir,
  training,
  masukBaru,
  keluar,
}

class KaryawanKemandoran {
  String id;
  String nama;
  String kemandoran;
  String koperasi;
  KategoriAbsensi kategori;
  String subRawat; // 'Semprot' atau 'Manual' (khusus TK Rawat)

  KaryawanKemandoran({
    required this.id,
    required this.nama,
    required this.kemandoran,
    this.koperasi = 'KOP. BSP',
    this.kategori = KategoriAbsensi.tkPanen,
    this.subRawat = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'nama': nama,
        'kemandoran': kemandoran,
        'koperasi': koperasi,
        'kategori': kategori.index,
        'subRawat': subRawat,
      };

  factory KaryawanKemandoran.fromMap(Map<String, dynamic> map) =>
      KaryawanKemandoran(
        id: map['id'] ?? '',
        nama: map['nama'] ?? '',
        kemandoran: map['kemandoran'] ?? '',
        koperasi: map['koperasi'] ?? 'KOP. BSP',
        kategori: KategoriAbsensi.values[
            (map['kategori'] ?? 1).clamp(0, KategoriAbsensi.values.length - 1)],
        subRawat: map['subRawat'] ?? '',
      );
}

class ItemAbsensiKaryawan {
  String karyawanId;
  String nama;
  StatusKehadiran status;
  String keterangan;

  ItemAbsensiKaryawan({
    required this.karyawanId,
    required this.nama,
    this.status = StatusKehadiran.hadir,
    this.keterangan = '',
  });

  Map<String, dynamic> toMap() => {
        'karyawanId': karyawanId,
        'nama': nama,
        'status': status.index,
        'keterangan': keterangan,
      };

  factory ItemAbsensiKaryawan.fromMap(Map<String, dynamic> map) =>
      ItemAbsensiKaryawan(
        karyawanId: map['karyawanId'] ?? '',
        nama: map['nama'] ?? '',
        status: StatusKehadiran.values[
            (map['status'] ?? 0).clamp(0, StatusKehadiran.values.length - 1)],
        keterangan: map['keterangan'] ?? '',
      );
}

class LaporanAbsensiHarian {
  String id;
  DateTime tanggal;
  String afdeling; // misal: Plasma BSP
  String estate; // misal: PT.STN
  String kemandoran;
  KategoriAbsensi kategori;
  String subRawat; // 'Semprot' / 'Manual' / 'Semprot & Manual'
  List<ItemAbsensiKaryawan> anggotaList;
  List<String> fotoPaths; // minimal 1, maksimal 4 foto (kamera/galeri)
  String catatan;
  String updatedBy;
  String updatedAtIso;

  LaporanAbsensiHarian({
    required this.id,
    required this.tanggal,
    this.afdeling = 'Plasma BSP',
    this.estate = 'PT.STN',
    required this.kemandoran,
    required this.kategori,
    this.subRawat = '',
    this.anggotaList = const [],
    this.fotoPaths = const [],
    this.catatan = '',
    this.updatedBy = 'Mandor',
    String? updatedAtIso,
  }) : updatedAtIso = updatedAtIso ?? DateTime.now().toIso8601String();

  int get tersediaHk => anggotaList
      .where((a) => a.status != StatusKehadiran.keluar)
      .length;

  int get hadirHk => anggotaList
      .where((a) =>
          a.status == StatusKehadiran.hadir ||
          a.status == StatusKehadiran.training ||
          a.status == StatusKehadiran.masukBaru)
      .length;

  int get sakitHk =>
      anggotaList.where((a) => a.status == StatusKehadiran.sakit).length;
  int get izinHk =>
      anggotaList.where((a) => a.status == StatusKehadiran.izin).length;
  int get cutiHk =>
      anggotaList.where((a) => a.status == StatusKehadiran.cuti).length;
  int get mangkirHk =>
      anggotaList.where((a) => a.status == StatusKehadiran.mangkir).length;
  int get trainingHk =>
      anggotaList.where((a) => a.status == StatusKehadiran.training).length;
  int get masukBaruHk =>
      anggotaList.where((a) => a.status == StatusKehadiran.masukBaru).length;
  int get keluarHk =>
      anggotaList.where((a) => a.status == StatusKehadiran.keluar).length;

  double get persenHadir =>
      tersediaHk > 0 ? (hadirHk / tersediaHk) * 100.0 : 0.0;

  Map<String, dynamic> toMap() => {
        'id': id,
        'tanggal': tanggal.toIso8601String(),
        'afdeling': afdeling,
        'estate': estate,
        'kemandoran': kemandoran,
        'kategori': kategori.index,
        'subRawat': subRawat,
        'anggotaList': anggotaList.map((x) => x.toMap()).toList(),
        'fotoPaths': fotoPaths,
        'catatan': catatan,
        'updatedBy': updatedBy,
        'updatedAtIso': updatedAtIso,
      };

  factory LaporanAbsensiHarian.fromMap(Map<String, dynamic> map) =>
      LaporanAbsensiHarian(
        id: map['id'] ?? '',
        tanggal: DateTime.tryParse(map['tanggal'] ?? '') ?? DateTime.now(),
        afdeling: map['afdeling'] ?? 'Plasma BSP',
        estate: map['estate'] ?? 'PT.STN',
        kemandoran: map['kemandoran'] ?? '',
        kategori: KategoriAbsensi.values[
            (map['kategori'] ?? 1).clamp(0, KategoriAbsensi.values.length - 1)],
        subRawat: map['subRawat'] ?? '',
        anggotaList: List<ItemAbsensiKaryawan>.from(
            (map['anggotaList'] ?? []).map((x) => ItemAbsensiKaryawan.fromMap(x))),
        fotoPaths: List<String>.from(map['fotoPaths'] ?? []),
        catatan: map['catatan'] ?? '',
        updatedBy: map['updatedBy'] ?? 'Mandor',
        updatedAtIso:
            map['updatedAtIso'] ?? DateTime.now().toIso8601String(),
      );

  String toJson() => json.encode(toMap());
  factory LaporanAbsensiHarian.fromJson(String source) =>
      LaporanAbsensiHarian.fromMap(json.decode(source));
}
