import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/ops_models.dart';
import '../services/storage_service.dart';
import '../services/wa_formatter_service.dart';

class InputRealisasiScreen extends StatefulWidget {
  final RealisasiLaporan? existing;
  final RealisasiLaporan? continueFrom;
  const InputRealisasiScreen({super.key, this.existing, this.continueFrom});

  @override
  State<InputRealisasiScreen> createState() => _InputRealisasiScreenState();
}

class _InputRealisasiScreenState extends State<InputRealisasiScreen> {
  DateTime _tanggal = DateTime.now();
  String _selectedKoperasi = 'KOP. BSP';
  String _selectedMandor = '';
  KategoriPekerjaanConfig? _selectedKategori;
  final TextEditingController _namaAktivitasCtrl = TextEditingController();
  final TextEditingController _catatanCtrl = TextEditingController();

  List<String> _koperasiList = [];
  List<String> _mandorList = [];
  List<KategoriPekerjaanConfig> _kategoriList = [];
  List<BlokMasterConfig> _blokMasterList = [];
  List<String> _pemanenMasterList = [];

  final List<_SubFormController> _subControllers = [];
  bool _isContinuedMode = false;
  final List<_BlokLhpForm> _lhpBlokForms = [];

  final TextEditingController _resKmrnJjgCtrl = TextEditingController(text: '0');
  final TextEditingController _resKmrnKgCtrl = TextEditingController(text: '0');
  final TextEditingController _resPanenJjgCtrl = TextEditingController(text: '0');
  final TextEditingController _resPanenKgCtrl = TextEditingController(text: '0');
  final TextEditingController _resBrondolCtrl = TextEditingController(text: '0');

  List<RestanBlokEntry> _panenBlokSummary = [];
  List<RestanBlokEntry> _baseBlokRestan = [];
  List<RestanBlokEntry> _baseTerminalRestan = [];
  final List<_RestanRowForm> _kirimForms = [];
  final List<_RestanRowForm> _blokRestanForms = [];
  final List<_RestanRowForm> _terminalRestanForms = [];

  @override
  void initState() {
    super.initState();
    _initMaster();
  }

  Future<void> _initMaster() async {
    final kops = await StorageService.getKoperasiList();
    final mands = await StorageService.getMandorList();
    final kats = await StorageService.getKategoriList();
    final bloks = await StorageService.getBlokMasterList();
    final pems = await StorageService.getPemanenList();

    setState(() {
      _koperasiList = kops;
      _mandorList = mands;
      _kategoriList = kats;
      _blokMasterList = bloks;
      _pemanenMasterList = pems;
    });

    if (widget.existing != null) {
      final ex = widget.existing!;
      setState(() {
        _tanggal = ex.tanggal;
        _selectedKoperasi = ex.koperasi;
        _selectedMandor = ex.mandor;
        _namaAktivitasCtrl.text = ex.namaAktivitas;
        _catatanCtrl.text = ex.catatan;
        _selectedKategori = kats.firstWhere(
          (k) => k.id == ex.kategoriId,
          orElse: () => kats.first,
        );
      });
      if (ex.jenisTemplate == JenisTemplate.lhpPanen) {
        _loadLhpFromExisting(ex);
      } else if (ex.jenisTemplate == JenisTemplate.restanPanen ||
          ex.jenisTemplate == JenisTemplate.lhpRestanGabungan) {
        _loadRestanFromExisting(ex);
      } else {
        setState(() {
          _subControllers.clear();
          for (final item in ex.items) {
            _subControllers.add(_SubFormController.fromExisting(item));
          }
        });
      }
    } else if (widget.continueFrom != null) {
      final prev = widget.continueFrom!;
      final prevDate =
          DateTime(prev.tanggal.year, prev.tanggal.month, prev.tanggal.day);
      final now = DateTime.now();
      final todayDate = DateTime(now.year, now.month, now.day);
      final isRestan = prev.jenisTemplate == JenisTemplate.restanPanen ||
          prev.jenisTemplate == JenisTemplate.lhpRestanGabungan;

      setState(() {
        _tanggal = isRestan ? prev.tanggal : DateTime.now();
        _selectedKoperasi = prev.koperasi;
        _selectedMandor = prev.mandor;
        _namaAktivitasCtrl.text = prev.namaAktivitas;
        _catatanCtrl.text = prev.catatan;
        _selectedKategori = kats.firstWhere(
          (k) => k.id == prev.kategoriId,
          orElse: () => kats.first,
        );
      });

      if (prev.jenisTemplate == JenisTemplate.lhpPanen) {
        if (prevDate == todayDate) {
          _loadLhpFromExisting(prev);
        } else {
          _initDefaultLhp();
        }
      } else if (isRestan) {
        // Muat data kirim & restan yang sudah tersimpan pada laporan ini agar tidak hilang
        _loadRestanFromExisting(prev);
      } else {
        _applyContinuedFrom(prev);
      }
    } else {
      _selectedKoperasi = kops.isNotEmpty ? kops.first : 'KOP. BSP';
      _selectedMandor = mands.isNotEmpty ? mands.first : 'Mandor';
      await _loadDefaultOrPrevious(kats.first);
    }
  }

  Future<void> _loadDefaultOrPrevious(KategoriPekerjaanConfig kat) async {
    setState(() {
      _selectedKategori = kat;
      _namaAktivitasCtrl.text = kat.nama;
    });

    if (kat.template == JenisTemplate.lhpPanen) {
      _initDefaultLhp();
      return;
    }
    if (kat.template == JenisTemplate.restanPanen ||
        kat.template == JenisTemplate.lhpRestanGabungan) {
      await _initAutoRestan();
      return;
    }

    final latest = await StorageService.getLatestLaporan(
      kategoriId: kat.id,
      koperasi: _selectedKoperasi,
    );
    if (latest != null && widget.existing == null) {
      setState(() => _namaAktivitasCtrl.text = latest.namaAktivitas);
      _applyContinuedFrom(latest);
      return;
    }

    setState(() {
      _isContinuedMode = false;
      _subControllers.clear();
      if (kat.template == JenisTemplate.panenDual) {
        _subControllers.add(_SubFormController(
          subJudul: 'HA PANEN',
          satuan: 'Ha',
          targetBulan: '316',
          hkEfektif: '24',
          targetShi: '13',
          sisaHari: '23',
        ));
        _subControllers.add(_SubFormController(
          subJudul: 'TONASE PANEN',
          satuan: 'ton',
          targetBulan: '60',
          hkEfektif: '24',
          targetShi: '2.5',
          sisaHari: '23',
          bjr: '9',
        ));
      } else if (kat.defaultSubItems.isNotEmpty) {
        for (final sub in kat.defaultSubItems) {
          _subControllers.add(
              _SubFormController(subJudul: sub, satuan: kat.defaultSatuan));
        }
      } else {
        _subControllers.add(
            _SubFormController(subJudul: kat.nama, satuan: kat.defaultSatuan));
      }
    });
  }

  void _initDefaultLhp() {
    final defBlok =
        _blokMasterList.isNotEmpty ? _blokMasterList.first.kodeBlok : 'E.10';
    final defPem =
        _pemanenMasterList.isNotEmpty ? _pemanenMasterList.first : 'Pemanen 1';
    setState(() {
      _isContinuedMode = false;
      _lhpBlokForms.clear();
      _lhpBlokForms.add(_BlokLhpForm(
        kodeBlok: defBlok,
        isScout: false,
        pemanenForms: [_PemanenForm(nama: defPem)],
      ));
    });
  }

  void _loadLhpFromExisting(RealisasiLaporan ex) {
    setState(() {
      _isContinuedMode = true;
      _lhpBlokForms.clear();
      for (final b in ex.blokLhpList) {
        _lhpBlokForms.add(_BlokLhpForm(
          kodeBlok: b.kodeBlok,
          isScout: b.isScoutHarvesting,
          pemanenForms: b.pemanenList
              .map((p) => _PemanenForm(
                    nama: p.nama,
                    jjg: p.jjg.toString(),
                    ha: _cleanNum(p.ha),
                    brndl: _cleanNum(p.brndl),
                  ))
              .toList(),
        ));
      }
    });
  }
    void _loadRestanFromExisting(RealisasiLaporan ex) {
    final r = ex.restanData ?? RestanData();
    setState(() {
      _isContinuedMode = true;
      _resKmrnJjgCtrl.text = r.restanKmrnJjg.toString();
      _resKmrnKgCtrl.text = _cleanNum(r.restanKmrnKg);
      _resPanenJjgCtrl.text = r.panenHiJjg.toString();
      _resPanenKgCtrl.text = _cleanNum(r.panenHiKg);
      _resBrondolCtrl.text = _cleanNum(r.brondolKg);
      _panenBlokSummary = List<RestanBlokEntry>.from(r.panenPerBlokList);

      _kirimForms.clear();
      for (final k in r.kirimList) {
        _kirimForms.add(_RestanRowForm(
          blok: k.blok,
          jjg: k.jjg.toString(),
          kg: _cleanNum(k.kg),
          brndl: _cleanNum(k.brndlKg),
        ));
      }

      _blokRestanForms.clear();
      _baseBlokRestan = [];
      for (final b in r.blokRestanList) {
        _blokRestanForms.add(_RestanRowForm(
          blok: b.blok,
          jjg: b.jjg.toString(),
          kg: _cleanNum(b.kg),
          brndl: _cleanNum(b.brndlKg),
        ));
      }

      _terminalRestanForms.clear();
      _baseTerminalRestan = [];
      for (final t in r.terminalRestanList) {
        _terminalRestanForms.add(_RestanRowForm(
          blok: t.blok,
          jjg: t.jjg.toString(),
          kg: _cleanNum(t.kg),
          brndl: _cleanNum(t.brndlKg),
        ));
        _baseTerminalRestan.add(RestanBlokEntry(
          blok: t.blok,
          jjg: t.jjg,
          kg: t.kg,
          brndlKg: t.brndlKg,
        ));
      }

      // Rekonstruksi stok awal TPH sebelum potongan agar jika edit kirim PKS tetap presisi
      final Map<String, RestanBlokEntry> rebuildBaseMap = {};
      for (final b in r.blokRestanList) {
        final key = _normBlok(b.blok);
        rebuildBaseMap[key] = RestanBlokEntry(
          blok: b.blok,
          jjg: b.jjg,
          kg: b.kg,
          brndlKg: b.brndlKg,
        );
      }
      for (final k in r.kirimList) {
        final key = _normBlok(k.blok);
        if (rebuildBaseMap.containsKey(key)) {
          final old = rebuildBaseMap[key]!;
          rebuildBaseMap[key] = RestanBlokEntry(
            blok: old.blok,
            jjg: old.jjg + k.jjg,
            kg: old.kg + k.kg,
            brndlKg: old.brndlKg + k.brndlKg,
          );
        } else {
          rebuildBaseMap[key] = RestanBlokEntry(
            blok: k.blok,
            jjg: k.jjg,
            kg: k.kg,
            brndlKg: k.brndlKg,
          );
        }
      }
      _baseBlokRestan = rebuildBaseMap.values.toList();
    });
  }

  String _normBlok(String s) =>
      s.replaceAll('.', '').replaceAll(' ', '').toUpperCase().trim();

  String? get _activeEditId => widget.existing?.id ??
      ((widget.continueFrom != null &&
              DateTime(
                    widget.continueFrom!.tanggal.year,
                    widget.continueFrom!.tanggal.month,
                    widget.continueFrom!.tanggal.day,
                  ) ==
                  DateTime(_tanggal.year, _tanggal.month, _tanggal.day) &&
              widget.continueFrom!.koperasi == _selectedKoperasi &&
              widget.continueFrom!.kategoriId == _selectedKategori?.id)
          ? widget.continueFrom!.id
          : null);

  Future<void> _initAutoRestan() async {
    final allLaps = await StorageService.getLaporanList();
    final targetDate = DateTime(_tanggal.year, _tanggal.month, _tanggal.day);
    final activeId = _activeEditId;

    // 1. Cari Restan terakhir SEBELUM tanggal yang dipilih
    RealisasiLaporan? prevRestan;
    for (final lap in allLaps) {
      if (lap.koperasi != _selectedKoperasi) continue;
      if (lap.id == activeId) continue;
      final isRestan = lap.jenisTemplate == JenisTemplate.restanPanen ||
          lap.jenisTemplate == JenisTemplate.lhpRestanGabungan;
      if (!isRestan) continue;

      final lapDate =
          DateTime(lap.tanggal.year, lap.tanggal.month, lap.tanggal.day);
      if (lapDate.isBefore(targetDate)) {
        if (prevRestan == null || lap.tanggal.isAfter(prevRestan.tanggal)) {
          prevRestan = lap;
        }
      }
    }

    // 2. Kumpulkan SEMUA LHP Panen pada TANGGAL YANG SAMA & koperasi yang sama
    final lhpHariIni = allLaps.where((lap) {
      if (lap.koperasi != _selectedKoperasi) return false;
      if (lap.jenisTemplate != JenisTemplate.lhpPanen) return false;
      final lapDate =
          DateTime(lap.tanggal.year, lap.tanggal.month, lap.tanggal.day);
      return lapDate == targetDate;
    }).toList();

    int kmrnJjg = 0;
    double kmrnKg = 0;
    final Map<String, RestanBlokEntry> blokMap = {};
    final Map<String, RestanBlokEntry> termMap = {};

    if (prevRestan != null && prevRestan.restanData != null) {
      final pr = prevRestan.restanData!;
      kmrnJjg = pr.restanHiJjg;
      kmrnKg = pr.restanHiKg;

      for (final b in pr.blokRestanList) {
        final key = _normBlok(b.blok);
        final bjr = StorageService.getBjrForBlok(_blokMasterList, b.blok);
        final kgVal = b.kg > 0 ? b.kg : (b.jjg * bjr);
        if (blokMap.containsKey(key)) {
          final old = blokMap[key]!;
          blokMap[key] = RestanBlokEntry(
            blok: old.blok,
            jjg: old.jjg + b.jjg,
            kg: old.kg + kgVal,
            brndlKg: old.brndlKg + b.brndlKg,
          );
        } else {
          blokMap[key] = RestanBlokEntry(
            blok: b.blok.trim(),
            jjg: b.jjg,
            kg: kgVal,
            brndlKg: b.brndlKg,
          );
        }
      }

      for (final t in pr.terminalRestanList) {
        final key = _normBlok(t.blok);
        final bjr = StorageService.getBjrForBlok(_blokMasterList, t.blok);
        final kgVal = t.kg > 0 ? t.kg : (t.jjg * bjr);
        if (termMap.containsKey(key)) {
          final old = termMap[key]!;
          termMap[key] = RestanBlokEntry(
            blok: old.blok,
            jjg: old.jjg + t.jjg,
            kg: old.kg + kgVal,
            brndlKg: old.brndlKg + t.brndlKg,
          );
        } else {
          termMap[key] = RestanBlokEntry(
            blok: t.blok.trim(),
            jjg: t.jjg,
            kg: kgVal,
            brndlKg: t.brndlKg,
          );
        }
      }
    }

    int panenJjg = 0;
    double panenKg = 0;
    double brondol = 0;
    final Map<String, RestanBlokEntry> panenPerBlokMap = {};

    for (final lhp in lhpHariIni) {
      for (final b in lhp.blokLhpList) {
        final key = _normBlok(b.kodeBlok);
        final bjr = StorageService.getBjrForBlok(_blokMasterList, b.kodeBlok);
        final int bJjg = b.totalJjg.toInt();
        final double bKg = double.parse((bJjg * bjr).toStringAsFixed(0));
        final double bBrndl = b.totalBrndl;

        panenJjg += bJjg;
        panenKg += bKg;
        brondol += bBrndl;

        if (panenPerBlokMap.containsKey(key)) {
          final old = panenPerBlokMap[key]!;
          panenPerBlokMap[key] = RestanBlokEntry(
            blok: old.blok,
            jjg: old.jjg + bJjg,
            kg: old.kg + bKg,
            brndlKg: old.brndlKg + bBrndl,
          );
        } else {
          panenPerBlokMap[key] = RestanBlokEntry(
            blok: b.kodeBlok.trim(),
            jjg: bJjg,
            kg: bKg,
            brndlKg: bBrndl,
          );
        }

        // Panen HI (termasuk brondolan per blok) otomatis menambah stok Blok Restan (TPH)
        if (blokMap.containsKey(key)) {
          final old = blokMap[key]!;
          blokMap[key] = RestanBlokEntry(
            blok: old.blok,
            jjg: old.jjg + bJjg,
            kg: old.kg + bKg,
            brndlKg: old.brndlKg + bBrndl,
          );
        } else {
          blokMap[key] = RestanBlokEntry(
            blok: b.kodeBlok.trim(),
            jjg: bJjg,
            kg: bKg,
            brndlKg: bBrndl,
          );
        }
      }
    }

    setState(() {
      _isContinuedMode = (prevRestan != null || lhpHariIni.isNotEmpty);
      _resKmrnJjgCtrl.text = kmrnJjg.toString();
      _resKmrnKgCtrl.text = _cleanNum(kmrnKg);
      _resPanenJjgCtrl.text = panenJjg.toString();
      _resPanenKgCtrl.text = _cleanNum(panenKg);
      _resBrondolCtrl.text = _cleanNum(brondol);
      _panenBlokSummary = panenPerBlokMap.values.toList();

      _baseBlokRestan = blokMap.values.toList();
      _baseTerminalRestan = termMap.values.toList();

      // Pertahankan _kirimForms jika sudah ada inputan di tanggal yang sama
      if (_terminalRestanForms.isEmpty) {
        for (final t in _baseTerminalRestan) {
          _terminalRestanForms.add(_RestanRowForm(
            blok: t.blok,
            jjg: t.jjg.toString(),
            kg: t.kg.round().toString(),
            brndl: _cleanNum(t.brndlKg),
          ));
        }
      }
      _recalculateBlokRestanAfterShipment();
    });
  }

  double _getBrndlPanenForBlok(String blok) {
    final key = _normBlok(blok);
    for (final p in _panenBlokSummary) {
      if (_normBlok(p.blok) == key) return p.brndlKg;
    }
    for (final b in _baseBlokRestan) {
      if (_normBlok(b.blok) == key) return b.brndlKg;
    }
    return 0;
  }

  void _recalculateBlokRestanAfterShipment() {
    // 1. Stok awal terminal per blok
    final Map<String, int> baseTermMap = {};
    for (final bt in _baseTerminalRestan) {
      final key = _normBlok(bt.blok);
      baseTermMap[key] = (baseTermMap[key] ?? 0) + bt.jjg;
    }

    // 2. Kenaikan janjang baru di Terminal (otomatis potong TPH)
    final Map<String, int> naikKeTerminal = {};
    final Map<String, double> brndlNaikTerminal = {};
    for (final t in _terminalRestanForms) {
      final key = _normBlok(t.blok);
      final currTerm = int.tryParse(t.jjgCtrl.text.trim()) ?? 0;
      final baseTerm = baseTermMap[key] ?? 0;
      if (currTerm > baseTerm) {
        naikKeTerminal[key] =
            (naikKeTerminal[key] ?? 0) + (currTerm - baseTerm);
      }
      final tBrndl =
          double.tryParse(t.brndlCtrl.text.trim().replaceAll(',', '.')) ?? 0;
      if (tBrndl > 0) {
        brndlNaikTerminal[key] = (brndlNaikTerminal[key] ?? 0) + tBrndl;
      }
    }

    // 3. Rekap Kirim PKS HI per blok (jjg & brondolan)
    final Map<String, int> kirimPerBlok = {};
    final Map<String, double> kirimBrndlPerBlok = {};
    for (final k in _kirimForms) {
      final key = _normBlok(k.blok);
      final jKirim = int.tryParse(k.jjgCtrl.text.trim()) ?? 0;
      final bKirim =
          double.tryParse(k.brndlCtrl.text.trim().replaceAll(',', '.')) ?? 0;
      if (jKirim > 0) {
        kirimPerBlok[key] = (kirimPerBlok[key] ?? 0) + jKirim;
      }
      if (bKirim > 0) {
        kirimBrndlPerBlok[key] = (kirimBrndlPerBlok[key] ?? 0) + bKirim;
      }
    }

    // 4. Kirim PKS memotong Restan Terminal terlebih dahulu
    if (kirimPerBlok.isNotEmpty) {
      for (final t in _terminalRestanForms) {
        final key = _normBlok(t.blok);
        final sent = kirimPerBlok[key] ?? 0;
        if (sent > 0) {
          final currTerm = int.tryParse(t.jjgCtrl.text.trim()) ?? 0;
          final dipotongTerm = sent <= currTerm ? sent : currTerm;
          final sisaTerm = currTerm - dipotongTerm;
          final bjr = StorageService.getBjrForBlok(_blokMasterList, t.blok);
          t.jjgCtrl.text = sisaTerm.toString();
          t.kgCtrl.text = (sisaTerm * bjr).round().toString();
          kirimPerBlok[key] = sent - dipotongTerm;
        }
      }
      _terminalRestanForms
          .removeWhere((t) => (int.tryParse(t.jjgCtrl.text.trim()) ?? 0) <= 0);
    }

    // 5. Bangun ulang sisa Blok Restan (TPH): Stok Awal - Naik Terminal - Sisa Kirim PKS
    _blokRestanForms.clear();
    for (final base in _baseBlokRestan) {
      final key = _normBlok(base.blok);
      final potongTerm = naikKeTerminal[key] ?? 0;
      final potongKirim = kirimPerBlok[key] ?? 0;
      final sisaJjg = base.jjg - potongTerm - potongKirim;

      final potongBrndl =
          (brndlNaikTerminal[key] ?? 0) + (kirimBrndlPerBlok[key] ?? 0);
      final sisaBrndl =
          (base.brndlKg - potongBrndl) < 0 ? 0.0 : (base.brndlKg - potongBrndl);

      if (sisaJjg > 0 || sisaBrndl > 0) {
        final safeJjg = sisaJjg < 0 ? 0 : sisaJjg;
        final bjr = StorageService.getBjrForBlok(_blokMasterList, base.blok);
        final sisaKg = (base.jjg > 0 && base.kg > 0)
            ? (base.kg * (safeJjg / base.jjg))
            : (safeJjg * bjr);
        _blokRestanForms.add(_RestanRowForm(
          blok: base.blok,
          jjg: safeJjg.toString(),
          kg: sisaKg.round().toString(),
          brndl: _cleanNum(sisaBrndl),
        ));
      }
    }
  }

  void _applyContinuedFrom(RealisasiLaporan prev) {
    setState(() {
      _isContinuedMode = true;
      _subControllers.clear();
      for (final item in prev.items) {
        final nextTargetShi = item.targetShi + item.targetPerHari;
        final double nextSisaHari =
            (item.sisaHari - 1) < 0 ? 0.0 : (item.sisaHari - 1);
        _subControllers.add(_SubFormController(
          subJudul: item.subJudul,
          periode: item.periodeLabel,
          ketHari: item.ketHari,
          satuan: item.satuan,
          targetBulan: _cleanNum(item.targetBulan),
          hkEfektif: _cleanNum(item.hariKerjaEfektif),
          targetShi: _cleanNum(nextTargetShi),
          prevActualShi: item.actualShi,
          sisaHari: _cleanNum(nextSisaHari),
          bjr: _cleanNum(item.bjr ?? 0),
          prevJjgShi: item.jjgShi ?? 0,
        ));
      }
    });
  }

  String _cleanNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

  RestanData _buildCurrentRestanData() {
    return RestanData(
      restanKmrnJjg: int.tryParse(_resKmrnJjgCtrl.text) ?? 0,
      restanKmrnKg:
          double.tryParse(_resKmrnKgCtrl.text.replaceAll(',', '.')) ?? 0,
      panenHiJjg: int.tryParse(_resPanenJjgCtrl.text) ?? 0,
      panenHiKg:
          double.tryParse(_resPanenKgCtrl.text.replaceAll(',', '.')) ?? 0,
      brondolKg:
          double.tryParse(_resBrondolCtrl.text.replaceAll(',', '.')) ?? 0,
      panenPerBlokList: _panenBlokSummary,
      kirimList: _kirimForms.map((e) => e.toEntry()).toList(),
      blokRestanList: _blokRestanForms.map((e) => e.toEntry()).toList(),
      terminalRestanList: _terminalRestanForms.map((e) => e.toEntry()).toList(),
    );
  }

  Future<void> _simpan() async {
    if (_selectedKategori == null) return;
    try {
      final tpl = _selectedKategori!.template;
      final isRestanType = tpl == JenisTemplate.restanPanen ||
          tpl == JenisTemplate.lhpRestanGabungan;

      final laporan = RealisasiLaporan(
        id: _activeEditId ?? DateTime.now().millisecondsSinceEpoch.toString(),
        tanggal: _tanggal,
        koperasi: _selectedKoperasi,
        mandor: _selectedMandor,
        kategoriId: _selectedKategori!.id,
        namaAktivitas: _namaAktivitasCtrl.text.trim().isEmpty
            ? _selectedKategori!.nama
            : _namaAktivitasCtrl.text.trim(),
        jenisTemplate: tpl,
        items: (tpl == JenisTemplate.lhpPanen || isRestanType)
            ? <SubRealisasiItem>[]
            : _subControllers.map((c) => c.toItem()).toList(),
        blokLhpList: tpl == JenisTemplate.lhpPanen
            ? _lhpBlokForms.map((b) => b.toBlokLhp()).toList()
            : <BlokLhpItem>[],
        restanData: isRestanType ? _buildCurrentRestanData() : null,
        catatan: _catatanCtrl.text.trim(),
        isLockedByHost: widget.existing?.isLockedByHost ??
            widget.continueFrom?.isLockedByHost ??
            false,
      );
      await StorageService.saveLaporan(laporan);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              backgroundColor: Colors.red,
              content: Text('Gagal menyimpan: $e')),
        );
      }
    }
  }
   @override
  Widget build(BuildContext context) {
    if (_kategoriList.isEmpty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final tpl = _selectedKategori!.template;
    final isRestanType = tpl == JenisTemplate.restanPanen ||
        tpl == JenisTemplate.lhpRestanGabungan;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing != null
            ? 'Edit Realisasi'
            : (_isContinuedMode
                ? 'Lanjutkan Realisasi'
                : 'Input Realisasi Baru')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<KategoriPekerjaanConfig>(
            value: _selectedKategori,
            decoration: const InputDecoration(
              labelText: 'Jenis Pekerjaan / Template WA',
              border: OutlineInputBorder(),
            ),
            items: _kategoriList
                .map((k) => DropdownMenuItem(value: k, child: Text(k.nama)))
                .toList(),
            onChanged: (val) {
              if (val != null) _loadDefaultOrPrevious(val);
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _tanggal,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2030),
                    );
                    if (picked != null) {
                      setState(() {
                        _tanggal = picked;
                        if (isRestanType) {
                          _kirimForms.clear();
                          _terminalRestanForms.clear();
                        }
                      });
                      if (isRestanType) {
                        await _initAutoRestan();
                      }
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Tanggal',
                      border: OutlineInputBorder(),
                    ),
                    child: Text(DateFormat('dd/MM/yyyy').format(_tanggal)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _koperasiList.contains(_selectedKoperasi)
                      ? _selectedKoperasi
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Unit / Koperasi',
                    border: OutlineInputBorder(),
                  ),
                  items: _koperasiList
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) async {
                    if (v == null) return;
                    setState(() {
                      _selectedKoperasi = v;
                      if (isRestanType) {
                        _kirimForms.clear();
                        _terminalRestanForms.clear();
                      }
                    });
                    if (_selectedKategori != null) {
                      if (isRestanType) {
                        await _initAutoRestan();
                      } else if (widget.existing == null) {
                        await _loadDefaultOrPrevious(_selectedKategori!);
                      }
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value:
                _mandorList.contains(_selectedMandor) ? _selectedMandor : null,
            decoration: const InputDecoration(
              labelText: 'Nama Mandor',
              border: OutlineInputBorder(),
            ),
            items: _mandorList
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _selectedMandor = v);
            },
          ),
          const SizedBox(height: 12),
          if (tpl != JenisTemplate.lhpPanen && !isRestanType) ...[
            TextFormField(
              controller: _namaAktivitasCtrl,
              decoration: const InputDecoration(
                labelText: 'Judul Aktivitas di Laporan WA',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (tpl == JenisTemplate.lhpPanen)
            _buildLhpFormSection()
          else if (isRestanType)
            _buildRestanFormSection()
          else
            _buildTargetFormSection(),
          const SizedBox(height: 12),
          TextFormField(
            controller: _catatanCtrl,
            decoration: const InputDecoration(
              labelText: 'Catatan Tambahan (Opsional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _simpan,
            icon: const Icon(Icons.save),
            label: const Text('SIMPAN LAPORAN',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1B5E20),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildLhpFormSection() {
    final blokNames = _blokMasterList.map((e) => e.kodeBlok).toList();
    int grandJjg = 0;
    double grandBrndl = 0;
    int grandHk = 0;
    double grandEstKg = 0;

    for (final b in _lhpBlokForms) {
      final item = b.toBlokLhp();
      final bjr = StorageService.getBjrForBlok(_blokMasterList, b.kodeBlok);
      grandJjg += item.totalJjg.toInt();
      grandBrndl += item.totalBrndl;
      grandHk += item.totalHk.toInt();
      grandEstKg += item.totalJjg * bjr;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFDCFCE7),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF16A34A)),
          ),
          child: Text(
            'TOTAL LHP: $grandJjg Jjg | Est. ${grandEstKg.round()} kg | Brndl: ${WaFormatterService.fmtNum(grandBrndl)} kg | HK: $grandHk',
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Color(0xFF14532D)),
          ),
        ),
        ...List.generate(_lhpBlokForms.length, (bIdx) {
          final bf = _lhpBlokForms[bIdx];
          final bjr = StorageService.getBjrForBlok(_blokMasterList, bf.kodeBlok);
          final blokCalc = bf.toBlokLhp();
          final estKgBlok = (blokCalc.totalJjg * bjr).round();

          return Card(
            margin: const EdgeInsets.only(bottom: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          value: blokNames.contains(bf.kodeBlok)
                              ? bf.kodeBlok
                              : null,
                          decoration: InputDecoration(
                            labelText: 'Blok (BJR ${bjr.toStringAsFixed(2)})',
                            border: const OutlineInputBorder(),
                          ),
                          items: blokNames
                              .map((e) =>
                                  DropdownMenuItem(value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => bf.kodeBlok = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Scout',
                              style: TextStyle(fontSize: 12)),
                          value: bf.isScout,
                          onChanged: (v) =>
                              setState(() => bf.isScout = v ?? false),
                        ),
                      ),
                      if (_lhpBlokForms.length > 1)
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () =>
                              setState(() => _lhpBlokForms.removeAt(bIdx)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Rekap Blok: ${blokCalc.totalJjg} Jjg (~$estKgBlok kg) • Brdl: ${WaFormatterService.fmtNum(blokCalc.totalBrndl)} kg • HK: ${blokCalc.totalHk} • Ha: ${WaFormatterService.fmtNum(blokCalc.totalHa)}',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF15803D)),
                  ),
                  const Divider(),
                  ...List.generate(bf.pemanenForms.length, (pIdx) {
                    final pf = bf.pemanenForms[pIdx];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String>(
                              value: _pemanenMasterList.contains(pf.nama)
                                  ? pf.nama
                                  : null,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'Pemanen ${pIdx + 1}',
                                border: const OutlineInputBorder(),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 8),
                              ),
                              items: _pemanenMasterList
                                  .map((e) => DropdownMenuItem(
                                      value: e,
                                      child: Text(e,
                                          style:
                                              const TextStyle(fontSize: 12))))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => pf.nama = v);
                              },
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: pf.jjgCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Jjg',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: pf.haCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Ha',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: pf.brndlCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Brdl',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 8),
                              ),
                            ),
                          ),
                          if (bf.pemanenForms.length > 1)
                            InkWell(
                              onTap: () => setState(
                                  () => bf.pemanenForms.removeAt(pIdx)),
                              child: const Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: Icon(Icons.close,
                                    color: Colors.red, size: 18),
                              ),
                            )
                        ],
                      ),
                    );
                  }),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        bf.pemanenForms.add(_PemanenForm(
                          nama: _pemanenMasterList.isNotEmpty
                              ? _pemanenMasterList.first
                              : 'Pemanen',
                        ));
                      });
                    },
                    icon: const Icon(Icons.person_add, size: 16),
                    label: const Text('Tambah Pemanen di Blok Ini',
                        style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          );
        }),
        OutlinedButton.icon(
          onPressed: () {
            setState(() {
              _lhpBlokForms.add(_BlokLhpForm(
                kodeBlok: blokNames.isNotEmpty ? blokNames.first : 'E.10',
                isScout: false,
                pemanenForms: [
                  _PemanenForm(
                      nama: _pemanenMasterList.isNotEmpty
                          ? _pemanenMasterList.first
                          : 'Pemanen 1')
                ],
              ));
            });
          },
          icon: const Icon(Icons.add_box_outlined),
          label: const Text('Tambah Blok Panen'),
        ),
      ],
    );
  }
    Widget _buildRestanFormSection() {
    final blokNames = _blokMasterList.map((e) => e.kodeBlok).toList();
    final calc = _buildCurrentRestanData();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _initAutoRestan,
            icon: const Icon(Icons.sync),
            label: const Text('Tarik Ulang dari LHP Hari Ini & Restan Kemarin'),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('RINGKASAN LHP, KIRIM & RESTAN',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                if (_panenBlokSummary.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEFCE8),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFEAB308)),
                    ),
                    child: Text(
                      'Rincian Panen HI: ${_panenBlokSummary.map((e) => '${e.blok} (${e.jjg} jjg / ${e.kg.round()} kg / Brdl ${_cleanNum(e.brndlKg)} kg)').join(', ')}',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _resKmrnJjgCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                            labelText: 'Restan Kmrn (Jjg)',
                            border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _resKmrnKgCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                            labelText: 'Restan Kmrn (Kg)',
                            border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _resPanenJjgCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                            labelText: 'Panen HI (Jjg)',
                            border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _resPanenKgCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                            labelText: 'Panen HI (Kg)',
                            border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _resBrondolCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                      labelText: 'Total Brondolan HI (Kg)',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF16A34A)),
                  ),
                  child: Text(
                    'Kirim HI: ${calc.totalKirimJjg} jjg (${WaFormatterService.fmtNum(calc.totalKirimKg)} kg) | Brdl: ${WaFormatterService.fmtNum(calc.totalKirimBrndlKg)} kg\n'
                    'Restan Blok: ${calc.totalBlokRestanJjg} jjg (${WaFormatterService.fmtNum(calc.totalBlokRestanKg)} kg) | Terminal: ${calc.totalTerminalJjg} jjg (${WaFormatterService.fmtNum(calc.totalTerminalKg)} kg)\n'
                    'TOTAL RESTAN HI: ${calc.restanHiJjg} jjg (${WaFormatterService.fmtNum(calc.restanHiKg)} kg)',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Color(0xFF14532D)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildRestanListCard(
          title: 'KIRIM PKS HI (Otomatis Potong Terminal & Blok)',
          rows: _kirimForms,
          blokNames: blokNames,
          onAdd: () {
            final defBlok = blokNames.isNotEmpty ? blokNames.first : 'E.10';
            final defBrndl = _getBrndlPanenForBlok(defBlok);
            setState(() => _kirimForms.add(_RestanRowForm(
                  blok: defBlok,
                  jjg: '0',
                  kg: '0',
                  brndl: _cleanNum(defBrndl),
                )));
          },
          onChangedRow: (row, {bool blokChanged = false}) {
            final j = int.tryParse(row.jjgCtrl.text.trim()) ?? 0;
            final bjr = StorageService.getBjrForBlok(_blokMasterList, row.blok);
            row.kgCtrl.text = (j * bjr).round().toString();
            if (blokChanged) {
              row.brndlCtrl.text = _cleanNum(_getBrndlPanenForBlok(row.blok));
            }
            setState(() => _recalculateBlokRestanAfterShipment());
          },
          onRemoveRow: (idx) {
            setState(() {
              _kirimForms.removeAt(idx);
              _recalculateBlokRestanAfterShipment();
            });
          },
        ),
        _buildRestanListCard(
          title: '√ BLOK RESTAN (TPH)',
          rows: _blokRestanForms,
          blokNames: blokNames,
          onAdd: () {
            final defBlok = blokNames.isNotEmpty ? blokNames.first : 'E.10';
            final defBrndl = _getBrndlPanenForBlok(defBlok);
            setState(() => _blokRestanForms.add(_RestanRowForm(
                  blok: defBlok,
                  jjg: '0',
                  kg: '0',
                  brndl: _cleanNum(defBrndl),
                )));
          },
          onChangedRow: (row, {bool blokChanged = false}) {
            final j = int.tryParse(row.jjgCtrl.text.trim()) ?? 0;
            final bjr = StorageService.getBjrForBlok(_blokMasterList, row.blok);
            row.kgCtrl.text = (j * bjr).round().toString();
            if (blokChanged) {
              row.brndlCtrl.text = _cleanNum(_getBrndlPanenForBlok(row.blok));
            }
            setState(() {});
          },
          onRemoveRow: (idx) => setState(() => _blokRestanForms.removeAt(idx)),
        ),
        _buildRestanListCard(
          title: '√ RESTAN TERMINAL (Naik Terminal Otomatis Potong TPH)',
          rows: _terminalRestanForms,
          blokNames: blokNames,
          onAdd: () {
            final defBlok = blokNames.isNotEmpty ? blokNames.first : 'E.10';
            setState(() => _terminalRestanForms.add(_RestanRowForm(
                  blok: defBlok,
                  jjg: '0',
                  kg: '0',
                  brndl: '0',
                )));
          },
          onChangedRow: (row, {bool blokChanged = false}) {
            final j = int.tryParse(row.jjgCtrl.text.trim()) ?? 0;
            final bjr = StorageService.getBjrForBlok(_blokMasterList, row.blok);
            row.kgCtrl.text = (j * bjr).round().toString();
            setState(() => _recalculateBlokRestanAfterShipment());
          },
          onRemoveRow: (idx) {
            setState(() {
              _terminalRestanForms.removeAt(idx);
              _recalculateBlokRestanAfterShipment();
            });
          },
        ),
      ],
    );
  }

  Widget _buildRestanListCard({
    required String title,
    required List<_RestanRowForm> rows,
    required List<String> blokNames,
    required VoidCallback onAdd,
    required Function(_RestanRowForm, {bool blokChanged}) onChangedRow,
    required Function(int) onRemoveRow,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Color(0xFF1B5E20))),
            const SizedBox(height: 8),
            ...List.generate(rows.length, (i) {
              final r = rows[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        value: blokNames.contains(r.blok) ? r.blok : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Blok',
                          border: OutlineInputBorder(),
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        ),
                        items: blokNames
                            .map((e) => DropdownMenuItem(
                                value: e,
                                child: Text(e,
                                    style: const TextStyle(fontSize: 11.5))))
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          r.blok = v;
                          onChangedRow(r, blokChanged: true);
                        },
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: r.jjgCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => onChangedRow(r),
                        decoration: const InputDecoration(
                          labelText: 'Jjg',
                          border: OutlineInputBorder(),
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 5, vertical: 8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: r.kgCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Est Kg',
                          border: OutlineInputBorder(),
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 5, vertical: 8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: r.brndlCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (_) =>
                            setState(() => _recalculateBlokRestanAfterShipment()),
                        decoration: const InputDecoration(
                          labelText: 'Brdl Kg',
                          border: OutlineInputBorder(),
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 5, vertical: 8),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => onRemoveRow(i),
                      child: const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(Icons.delete, color: Colors.red, size: 19),
                      ),
                    ),
                  ],
                ),
              );
            }),
            TextButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Tambah Baris Blok',
                  style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
    Widget _buildTargetFormSection() {
    return Column(
      children: [
        ...List.generate(_subControllers.length, (idx) {
          final sc = _subControllers[idx];
          final isTonase = sc.satuanCtrl.text.toLowerCase() == 'ton';
          final calc = sc.toItem();

          return Card(
            margin: const EdgeInsets.only(bottom: 16),
            elevation: 2,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('BAGIAN ${idx + 1}: ${sc.subJudulCtrl.text}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1B5E20))),
                      if (_subControllers.length > 1 &&
                          _selectedKategori?.template ==
                              JenisTemplate.multiSubTarget)
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () =>
                              setState(() => _subControllers.removeAt(idx)),
                        )
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: sc.subJudulCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                              labelText: 'Sub Pekerjaan',
                              border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: sc.satuanCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                              labelText: 'Satuan',
                              border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: sc.periodeCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Bln (Des / NOV-DES)',
                              border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: sc.ketHariCtrl,
                          decoration: const InputDecoration(
                              labelText: 'Ket Tgl (opsional)',
                              border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: sc.targetBulanCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                              labelText: 'Target Bulan',
                              border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: sc.hkEfektifCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                              labelText: 'HK Efektif',
                              border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: sc.targetShiCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                              labelText: 'Target SHI',
                              border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: sc.sisaHariCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                              labelText: 'Sisa Hari',
                              border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: sc.actualHiCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (val) {
                            final hi =
                                double.tryParse(val.replaceAll(',', '.')) ?? 0;
                            sc.actualShiCtrl.text =
                                _cleanNum(sc.prevActualShi + hi);
                            setState(() {});
                          },
                          decoration: InputDecoration(
                            labelText: 'Actual HI (Hari Ini)',
                            helperText:
                                'SHI Kemarin: ${WaFormatterService.fmtNum(sc.prevActualShi)}',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: sc.actualShiCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Actual SHI (Otomatis)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (isTonase) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: sc.bjrCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                    decimal: true),
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                                labelText: 'BJR (Kg)',
                                border: OutlineInputBorder()),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: sc.jjgHiCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (val) {
                              final jHi = int.tryParse(val) ?? 0;
                              sc.jjgShiCtrl.text =
                                  (sc.prevJjgShi + jHi).toString();
                              setState(() {});
                            },
                            decoration: const InputDecoration(
                                labelText: 'Jjg HI',
                                border: OutlineInputBorder()),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: sc.jjgShiCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                                labelText: 'Jjg SHI',
                                border: OutlineInputBorder()),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Ach: ${WaFormatterService.fmtNum(calc.achievement, maxDec: 1)}% | Sisa: ${WaFormatterService.fmtNum(calc.sisaTarget)} ${calc.satuan} | Tgt Act/Hari: ${WaFormatterService.fmtNum(calc.targetActualPerHari)}',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF14532D)),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        if (_selectedKategori?.template == JenisTemplate.multiSubTarget)
          OutlinedButton.icon(
            onPressed: () {
              setState(() {
                _subControllers.add(_SubFormController(
                  subJudul: 'Sub Pekerjaan Baru',
                  satuan: _selectedKategori!.defaultSatuan,
                ));
              });
            },
            icon: const Icon(Icons.add),
            label: const Text('Tambah Sub Pekerjaan'),
          ),
      ],
    );
  }
}

class _SubFormController {
  final TextEditingController subJudulCtrl;
  final TextEditingController periodeCtrl;
  final TextEditingController ketHariCtrl;
  final TextEditingController satuanCtrl;
  final TextEditingController targetBulanCtrl;
  final TextEditingController hkEfektifCtrl;
  final TextEditingController targetShiCtrl;
  final double prevActualShi;
  final TextEditingController actualHiCtrl;
  final TextEditingController actualShiCtrl;
  final TextEditingController sisaHariCtrl;
  final TextEditingController bjrCtrl;
  final int prevJjgShi;
  final TextEditingController jjgHiCtrl;
  final TextEditingController jjgShiCtrl;

  _SubFormController({
    required String subJudul,
    String periode = 'Des',
    String ketHari = '',
    required String satuan,
    String targetBulan = '0',
    String hkEfektif = '24',
    String targetShi = '0',
    this.prevActualShi = 0,
    String actualHi = '0',
    String? actualShi,
    String sisaHari = '20',
    String bjr = '0',
    this.prevJjgShi = 0,
    String jjgHi = '0',
    String? jjgShi,
  })  : subJudulCtrl = TextEditingController(text: subJudul),
        periodeCtrl = TextEditingController(text: periode),
        ketHariCtrl = TextEditingController(text: ketHari),
        satuanCtrl = TextEditingController(text: satuan),
        targetBulanCtrl = TextEditingController(text: targetBulan),
        hkEfektifCtrl = TextEditingController(text: hkEfektif),
        targetShiCtrl = TextEditingController(text: targetShi),
        actualHiCtrl = TextEditingController(text: actualHi),
        actualShiCtrl = TextEditingController(
            text: actualShi ??
                (prevActualShi + (double.tryParse(actualHi) ?? 0))
                    .toString()),
        sisaHariCtrl = TextEditingController(text: sisaHari),
        bjrCtrl = TextEditingController(text: bjr),
        jjgHiCtrl = TextEditingController(text: jjgHi),
        jjgShiCtrl = TextEditingController(
            text: jjgShi ?? (prevJjgShi + (int.tryParse(jjgHi) ?? 0)).toString());

  factory _SubFormController.fromExisting(SubRealisasiItem item) {
    final prevShi = item.actualShi - item.actualHi;
    final prevJjg = (item.jjgShi ?? 0) - (item.jjgHi ?? 0);
    return _SubFormController(
      subJudul: item.subJudul,
      periode: item.periodeLabel,
      ketHari: item.ketHari,
      satuan: item.satuan,
      targetBulan: item.targetBulan.toString(),
      hkEfektif: item.hariKerjaEfektif.toString(),
      targetShi: item.targetShi.toString(),
      prevActualShi: prevShi < 0 ? 0 : prevShi,
      actualHi: item.actualHi.toString(),
      actualShi: item.actualShi.toString(),
      sisaHari: item.sisaHari.toString(),
      bjr: (item.bjr ?? 0).toString(),
      prevJjgShi: prevJjg < 0 ? 0 : prevJjg,
      jjgHi: (item.jjgHi ?? 0).toString(),
      jjgShi: (item.jjgShi ?? 0).toString(),
    );
  }

  SubRealisasiItem toItem() {
    final isTon = satuanCtrl.text.trim().toLowerCase() == 'ton';
    final tgtBln =
        double.tryParse(targetBulanCtrl.text.replaceAll(',', '.')) ?? 0;
    final hkEf =
        double.tryParse(hkEfektifCtrl.text.replaceAll(',', '.')) ?? 0;
    final tgtPerHari = hkEf > 0 ? (tgtBln / hkEf) : 0.0;

    return SubRealisasiItem(
      subJudul: subJudulCtrl.text.trim(),
      periodeLabel: periodeCtrl.text.trim(),
      ketHari: ketHariCtrl.text.trim(),
      satuan: satuanCtrl.text.trim(),
      targetBulan: tgtBln,
      hariKerjaEfektif: hkEf,
      targetPerHari: tgtPerHari,
      targetShi: double.tryParse(targetShiCtrl.text.replaceAll(',', '.')) ?? 0,
      actualHi: double.tryParse(actualHiCtrl.text.replaceAll(',', '.')) ?? 0,
      actualShi: double.tryParse(actualShiCtrl.text.replaceAll(',', '.')) ?? 0,
      sisaHari: double.tryParse(sisaHariCtrl.text.replaceAll(',', '.')) ?? 0,
      bjr: isTon
          ? (double.tryParse(bjrCtrl.text.replaceAll(',', '.')) ?? 0)
          : null,
      jjgHi: isTon ? (int.tryParse(jjgHiCtrl.text) ?? 0) : null,
      jjgShi: isTon ? (int.tryParse(jjgShiCtrl.text) ?? 0) : null,
    );
  }
}

class _BlokLhpForm {
  String kodeBlok;
  bool isScout;
  List<_PemanenForm> pemanenForms;

  _BlokLhpForm({
    required this.kodeBlok,
    required this.isScout,
    required this.pemanenForms,
  });

  BlokLhpItem toBlokLhp() {
    return BlokLhpItem(
      kodeBlok: kodeBlok,
      isScoutHarvesting: isScout,
      pemanenList: pemanenForms.map((p) => p.toItem()).toList(),
    );
  }
}

class _PemanenForm {
  String nama;
  final TextEditingController jjgCtrl;
  final TextEditingController haCtrl;
  final TextEditingController brndlCtrl;

  _PemanenForm({
    required this.nama,
    String jjg = '0',
    String ha = '0',
    String brndl = '0',
  })  : jjgCtrl = TextEditingController(text: jjg),
        haCtrl = TextEditingController(text: ha),
        brndlCtrl = TextEditingController(text: brndl);

  PemanenLhpItem toItem() {
    return PemanenLhpItem(
      nama: nama,
      jjg: int.tryParse(jjgCtrl.text.trim()) ?? 0,
      ha: double.tryParse(haCtrl.text.trim().replaceAll(',', '.')) ?? 0,
      brndl: double.tryParse(brndlCtrl.text.trim().replaceAll(',', '.')) ?? 0,
    );
  }
}

class _RestanRowForm {
  String blok;
  final TextEditingController jjgCtrl;
  final TextEditingController kgCtrl;
  final TextEditingController brndlCtrl;

  _RestanRowForm({
    required this.blok,
    String jjg = '0',
    String kg = '0',
    String brndl = '0',
  })  : jjgCtrl = TextEditingController(text: jjg),
        kgCtrl = TextEditingController(text: kg),
        brndlCtrl = TextEditingController(text: brndl);

  RestanBlokEntry toEntry() {
    return RestanBlokEntry(
      blok: blok,
      jjg: int.tryParse(jjgCtrl.text.trim()) ?? 0,
      kg: double.tryParse(kgCtrl.text.trim().replaceAll(',', '.')) ?? 0,
      brndlKg: double.tryParse(brndlCtrl.text.trim().replaceAll(',', '.')) ?? 0,
    );
  }
}
