import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'core/ai_service.dart';
import 'core/memo_composer.dart';
import 'core/models.dart';
import 'core/references.dart';
import 'core/storage.dart';

class AppState extends ChangeNotifier {
  AppState._(this.storage);

  Storage storage;
  late AppSettings settings;
  List<Defense> library = [];
  List<CaseFile> cases = [];
  Phrases phrases = Phrases(null);
  ReferenceIndex refs = ReferenceIndex([]);
  String? _apiKey;

  static const _keyName = 'anthropic_api_key';
  static const _secure = FlutterSecureStorage();

  static Future<AppState> load({String? rootOverride}) async {
    final st = await Storage.open(override: rootOverride);
    final s = AppState._(st);
    s._reloadAll();
    try {
      s._apiKey = await _secure.read(key: _keyName);
    } catch (_) {}
    return s;
  }

  void _reloadAll() {
    settings = storage.loadSettings();
    library = storage.loadLibrary();
    cases = storage.listCases();
    lawsuits = storage.listLawsuits();
    _migrateOrphans();
    phrases = Phrases(_readPhrases());
    refs = ReferenceIndex.load(storage.root);
  }

  Map<String, dynamic>? _readPhrases() {
    try {
      final j = jsonDecode(storage.libraryJson.readAsStringSync());
      return j is Map<String, dynamic> ? (j['phrases'] as Map<String, dynamic>?) : null;
    } catch (_) {
      return null;
    }
  }

  void refresh() {
    _reloadAll();
    notifyListeners();
  }

  // ───── ملفات الدعاوى ─────

  List<Lawsuit> lawsuits = [];

  Lawsuit? lawsuitOf(CaseFile c) {
    for (final l in lawsuits) {
      if (l.id == c.lawsuitId) return l;
    }
    return null;
  }

  List<CaseFile> memosOf(Lawsuit l) => [for (final c in cases) if (c.lawsuitId == l.id) c];

  /// المذكرات القديمة (قبل ملفات الدعاوى) تُجمع في ملفات دعاوى حسب رقمها وسنتها.
  void _migrateOrphans() {
    for (final c in cases.where((c) => c.lawsuitId.isEmpty).toList()) {
      Lawsuit? l;
      if (c.caseNo.isNotEmpty) {
        for (final x in lawsuits) {
          if (x.caseNo == c.caseNo && x.caseYear == c.caseYear) l = x;
        }
      }
      l ??= _lawsuitFromCase(c);
      c.lawsuitId = l.id;
      storage.saveCase(c);
    }
  }

  Lawsuit _lawsuitFromCase(CaseFile c) {
    final l = Lawsuit(
      id: '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${lawsuits.length}',
      caseNo: c.caseNo,
      caseYear: c.caseYear,
      court: c.court,
      plaintiff: c.plaintiff,
      regNo: c.regNo,
      years: c.years,
      taxType: c.taxType,
      committeeName: c.committeeName,
      appealNo: c.appealNo,
      appealYear: c.appealYear,
      sessionDate: c.sessionDate,
      circuit: c.judgmentCircuit,
      judgmentSession: c.judgmentSession,
      judgmentOperative: c.judgmentOperative,
      sltBranch: c.sltBranch,
      status: switch (c.kind) {
        MemoKind.petitionReply => LawsuitStatus.inSessions,
        MemoKind.expertReply => LawsuitStatus.expertReportFiled,
        MemoKind.judgmentOpinion => LawsuitStatus.judged,
        MemoKind.appeal => LawsuitStatus.appealRequested,
      },
    );
    l.events.add(TimelineEvent(status: l.status, date: '', note: 'أُنشئ الملف'));
    storage.saveLawsuit(l);
    lawsuits.insert(0, l);
    return l;
  }

  Lawsuit newLawsuit() {
    final l = Lawsuit(
      id: DateTime.now().millisecondsSinceEpoch.toRadixString(36),
      court: settings.letterhead.defaultCourt,
    );
    l.events.add(TimelineEvent(status: l.status, date: '', note: 'أُنشئ الملف'));
    storage.saveLawsuit(l);
    lawsuits.insert(0, l);
    notifyListeners();
    return l;
  }

  void saveLawsuit(Lawsuit l) {
    storage.saveLawsuit(l);
    lawsuits = storage.listLawsuits();
    notifyListeners();
  }

  /// يحذف ملف الدعوى ومرفقاته ومذكراته.
  void deleteLawsuit(Lawsuit l) {
    for (final c in memosOf(l)) {
      storage.deleteCase(c);
    }
    storage.deleteLawsuit(l);
    cases.removeWhere((c) => c.lawsuitId == l.id);
    lawsuits.removeWhere((x) => x.id == l.id);
    notifyListeners();
  }

  /// ينشئ مذكرة مرحلة داخل ملف الدعوى، مملوءة ببياناته.
  CaseFile newMemoFor(Lawsuit l, MemoKind kind) {
    final c = CaseFile(
      id: DateTime.now().millisecondsSinceEpoch.toRadixString(36),
      kind: kind,
      lawsuitId: l.id,
      caseNo: l.caseNo,
      caseYear: l.caseYear,
      court: l.court.isEmpty ? settings.letterhead.defaultCourt : l.court,
      plaintiff: l.plaintiff,
      regNo: l.regNo,
      years: l.years,
      taxType: l.taxType,
      committeeName: l.committeeName,
      appealNo: l.appealNo,
      appealYear: l.appealYear,
      sessionDate: l.sessionDate,
      judgmentCourt: l.court,
      judgmentCircuit: l.circuit,
      judgmentSession: l.judgmentSession,
      judgmentOperative: l.judgmentOperative,
      sltBranch: l.sltBranch,
    );
    // الرأي والطعن يرثان أوجه آخر مذكرة رأي في الملف
    if (kind == MemoKind.appeal) {
      final op = memosOf(l).where((m) => m.kind == MemoKind.judgmentOpinion).toList();
      if (op.isNotEmpty) {
        final src = op.first;
        c.points = [for (final p in src.points) DisputePoint.fromJson(p.toJson())];
        c.judgmentReasons = List.of(src.judgmentReasons);
        c.facts = List.of(src.facts);
        c.linkedCaseId = src.id;
      }
    }
    storage.saveCase(c);
    cases.insert(0, c);
    notifyListeners();
    return c;
  }

  /// يكمل بيانات ملف الدعوى من المذكرة (الحقول الفارغة فقط).
  void _syncToLawsuit(CaseFile c) {
    final l = lawsuitOf(c);
    if (l == null) return;
    var changed = false;
    void fill(String cur, String v, void Function(String) set) {
      if (cur.trim().isEmpty && v.trim().isNotEmpty) {
        set(v);
        changed = true;
      }
    }

    fill(l.caseNo, c.caseNo, (v) => l.caseNo = v);
    fill(l.caseYear, c.caseYear, (v) => l.caseYear = v);
    fill(l.plaintiff, c.plaintiff, (v) => l.plaintiff = v);
    fill(l.regNo, c.regNo, (v) => l.regNo = v);
    fill(l.years, c.years, (v) => l.years = v);
    fill(l.taxType, c.taxType, (v) => l.taxType = v);
    fill(l.committeeName, c.committeeName, (v) => l.committeeName = v);
    fill(l.appealNo, c.appealNo, (v) => l.appealNo = v);
    fill(l.appealYear, c.appealYear, (v) => l.appealYear = v);
    fill(l.sessionDate, c.sessionDate, (v) => l.sessionDate = v);
    fill(l.circuit, c.judgmentCircuit, (v) => l.circuit = v);
    fill(l.judgmentSession, c.judgmentSession, (v) => l.judgmentSession = v);
    fill(l.judgmentOperative, c.judgmentOperative, (v) => l.judgmentOperative = v);
    fill(l.sltBranch, c.sltBranch, (v) => l.sltBranch = v);
    if (changed) storage.saveLawsuit(l);
  }

  // ───── المذكرات ─────

  /// مذكرة جديدة في ملف دعوى جديد.
  CaseFile newCase(MemoKind kind) {
    final l = newLawsuit();
    l.moveTo(switch (kind) {
      MemoKind.petitionReply => LawsuitStatus.inSessions,
      MemoKind.expertReply => LawsuitStatus.expertReportFiled,
      MemoKind.judgmentOpinion => LawsuitStatus.judged,
      MemoKind.appeal => LawsuitStatus.judged,
    });
    storage.saveLawsuit(l);
    return newMemoFor(l, kind);
  }

  void saveCase(CaseFile c) {
    storage.saveCase(c);
    _syncToLawsuit(c);
    cases = storage.listCases();
    notifyListeners();
  }

  /// ينشئ ملف مرحلة تالية من دعوى قائمة (مثل الطعن من الرأي في الحكم) بنقل بياناتها وأوجهها.
  CaseFile newCaseFrom(CaseFile src, MemoKind kind) {
    final j = Map<String, dynamic>.from(jsonDecode(jsonEncode(src.toJson())));
    j['id'] = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    j['kind'] = kind.name;
    j['linkedCaseId'] = src.id;
    j['lawsuitId'] = src.lawsuitId;
    j['documents'] = <String>[];
    j['chat'] = <dynamic>[];
    j['requests'] = <String>[];
    j['closing'] = <String>[];
    j['formalSection'] = '';
    j['createdAt'] = DateTime.now().toIso8601String();
    j['updatedAt'] = DateTime.now().toIso8601String();
    final c = CaseFile.fromJson(j);
    storage.saveCase(c);
    cases.insert(0, c);
    notifyListeners();
    return c;
  }

  /// يحفظ العبارات الثابتة المعدّلة (فارغ = القيم الأصلية).
  void savePhrases(Map<String, dynamic> m) {
    m.removeWhere((k, v) => v == null || (v is String && v.trim().isEmpty) || (v is List && v.isEmpty));
    storage.saveLibrary(library, phrases: m);
    phrases = Phrases(m);
    notifyListeners();
  }

  void deleteCase(CaseFile c) {
    storage.deleteCase(c);
    cases.removeWhere((x) => x.id == c.id);
    notifyListeners();
  }

  int memosCount() {
    var n = 0;
    for (final c in cases) {
      final d = storage.caseMemosDir(c);
      if (d.existsSync()) n += d.listSync().whereType<File>().where((f) => f.path.endsWith('.docx')).length;
    }
    return n;
  }

  // ───── المكتبة ─────

  void saveDefense(Defense d) {
    final i = library.indexWhere((x) => x.id == d.id);
    if (i >= 0) {
      library[i] = d;
    } else {
      library.add(d);
    }
    storage.saveLibrary(library);
    notifyListeners();
  }

  void deleteDefense(Defense d) {
    library.removeWhere((x) => x.id == d.id);
    storage.saveLibrary(library);
    notifyListeners();
  }

  (int, int) importPack(File zip) {
    final r = storage.importPack(zip);
    _reloadAll();
    notifyListeners();
    return r;
  }

  // ───── مرجع المذكرات ─────

  (int, int, List<String>) addReferenceFiles(List<File> files) {
    final r = refs.addFiles(files);
    refs.save(storage.root);
    notifyListeners();
    return r;
  }

  void removeReferenceFile(String name) {
    refs.removeFile(name);
    refs.save(storage.root);
    notifyListeners();
  }

  // ───── الإعدادات ─────

  void saveSettings() {
    storage.saveSettings(settings);
    notifyListeners();
  }

  Future<void> relocate(String newRoot) async {
    storage = await Storage.relocate(newRoot);
    _reloadAll();
    notifyListeners();
  }

  bool get hasApiKey => (_apiKey ?? '').isNotEmpty;

  Future<void> setApiKey(String? key) async {
    _apiKey = (key ?? '').trim().isEmpty ? null : key!.trim();
    try {
      if (_apiKey == null) {
        await _secure.delete(key: _keyName);
      } else {
        await _secure.write(key: _keyName, value: _apiKey);
      }
    } catch (_) {}
    notifyListeners();
  }

  /// خدمة الذكاء الاصطناعي إن كانت مفعّلة ولها مفتاح.
  AiService? get ai => settings.aiEnabled && hasApiKey ? AiService(apiKey: _apiKey!, model: settings.aiModel) : null;

  AiService? aiForTest() => hasApiKey ? AiService(apiKey: _apiKey!, model: settings.aiModel) : null;
}
