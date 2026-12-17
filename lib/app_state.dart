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

  // ───── الدعاوى ─────

  CaseFile newCase(MemoKind kind) {
    final c = CaseFile(
      id: DateTime.now().millisecondsSinceEpoch.toRadixString(36),
      kind: kind,
      court: settings.letterhead.defaultCourt,
    );
    storage.saveCase(c);
    cases.insert(0, c);
    notifyListeners();
    return c;
  }

  void saveCase(CaseFile c) {
    storage.saveCase(c);
    cases = storage.listCases();
    notifyListeners();
  }

  /// ينشئ ملف مرحلة تالية من دعوى قائمة (مثل الطعن من الرأي في الحكم) بنقل بياناتها وأوجهها.
  CaseFile newCaseFrom(CaseFile src, MemoKind kind) {
    final j = Map<String, dynamic>.from(jsonDecode(jsonEncode(src.toJson())));
    j['id'] = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    j['kind'] = kind.name;
    j['linkedCaseId'] = src.id;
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
