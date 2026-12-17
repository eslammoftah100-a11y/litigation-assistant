/// كل بيانات التطبيق على جهاز المستخدم: مجلد «مساعد الدعاوى» على D (أو المستندات إن لم يوجد D).
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'models.dart';

class Storage {
  Storage(this.root);

  final Directory root;

  static const appFolderName = 'مساعد الدعاوى';
  static const casesDir = 'الدعاوى';
  static const libraryDir = 'المكتبة';
  static const templatesDir = 'القوالب';
  static const settingsDir = 'الإعدادات';
  static const libraryFile = 'مكتبة_الدفوع.json';
  static const lawsuitsDirName = 'ملفات_الدعاوى';

  Directory get cases => Directory(p.join(root.path, casesDir));
  Directory get library => Directory(p.join(root.path, libraryDir));
  Directory get templates => Directory(p.join(root.path, templatesDir));
  Directory get settings => Directory(p.join(root.path, settingsDir));
  Directory get lawsuits => Directory(p.join(root.path, lawsuitsDirName));

  /// يحدد المجلد الرئيسي: اختيار المستخدم المحفوظ، وإلا D:\مساعد الدعاوى، وإلا المستندات.
  static Future<Storage> open({String? override}) async {
    if (override != null) return Storage(Directory(override))..ensure();
    final pointer = await _pointerFile();
    if (pointer != null && pointer.existsSync()) {
      final saved = pointer.readAsStringSync().trim();
      if (saved.isNotEmpty) return Storage(Directory(saved))..ensure();
    }
    return Storage(Directory(await defaultRoot()))..ensure();
  }

  static Future<String> defaultRoot() async {
    if (Platform.isWindows && Directory(r'D:\').existsSync()) {
      return p.join(r'D:\', appFolderName);
    }
    final docs = await getApplicationDocumentsDirectory();
    return p.join(docs.path, appFolderName);
  }

  static Future<File?> _pointerFile() async {
    try {
      final dir = await getApplicationSupportDirectory();
      return File(p.join(dir.path, 'root_folder.txt'));
    } catch (_) {
      return null;
    }
  }

  /// يحفظ اختيار المستخدم لمكان المجلد الرئيسي.
  static Future<Storage> relocate(String newRoot) async {
    final f = await _pointerFile();
    if (f != null) {
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(newRoot);
    }
    return Storage(Directory(newRoot))..ensure();
  }

  void ensure() {
    for (final d in [root, cases, library, templates, settings, lawsuits]) {
      if (!d.existsSync()) d.createSync(recursive: true);
    }
  }

  // ───── الدعاوى ─────

  Directory caseDir(CaseFile c) => Directory(p.join(cases.path, c.folderName));
  Directory caseDocsDir(CaseFile c) => Directory(p.join(caseDir(c).path, 'المستندات'));
  Directory caseMemosDir(CaseFile c) => Directory(p.join(caseDir(c).path, 'المذكرات'));

  List<CaseFile> listCases() {
    final out = <CaseFile>[];
    if (!cases.existsSync()) return out;
    for (final d in cases.listSync().whereType<Directory>()) {
      final f = File(p.join(d.path, 'case.json'));
      if (!f.existsSync()) continue;
      try {
        out.add(CaseFile.fromJson(jsonDecode(f.readAsStringSync())));
      } catch (_) {}
    }
    out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return out;
  }

  /// يحفظ الدعوى، وينقل مجلدها إن تغير رقمها أو سنتها.
  void saveCase(CaseFile c) {
    c.updatedAt = DateTime.now();
    final target = caseDir(c);
    if (!target.existsSync()) {
      final old = _findFolderById(c.id);
      if (old != null && old.path != target.path) {
        old.renameSync(target.path);
      } else {
        target.createSync(recursive: true);
      }
    }
    final f = File(p.join(target.path, 'case.json'));
    final tmp = File('${f.path}.tmp');
    tmp.writeAsStringSync(c.encode());
    if (f.existsSync()) f.deleteSync();
    tmp.renameSync(f.path);
  }

  Directory? _findFolderById(String id) {
    if (!cases.existsSync()) return null;
    for (final d in cases.listSync().whereType<Directory>()) {
      if (d.path.endsWith('_$id')) return d;
    }
    return null;
  }

  void deleteCase(CaseFile c) {
    final d = caseDir(c);
    if (d.existsSync()) d.deleteSync(recursive: true);
  }

  /// ينسخ مستنداً إلى مجلد الدعوى ويعيد اسمه.
  String addDocument(CaseFile c, File src) {
    final dir = caseDocsDir(c)..createSync(recursive: true);
    var name = p.basename(src.path);
    var dest = File(p.join(dir.path, name));
    var i = 2;
    while (dest.existsSync()) {
      name = '${p.basenameWithoutExtension(src.path)} ($i)${p.extension(src.path)}';
      dest = File(p.join(dir.path, name));
      i++;
    }
    src.copySync(dest.path);
    if (!c.documents.contains(name)) c.documents.add(name);
    return name;
  }

  // ───── ملفات الدعاوى ─────

  Directory lawsuitDir(Lawsuit l) => Directory(p.join(lawsuits.path, l.folderName));
  Directory attachmentsDir(Lawsuit l) => Directory(p.join(lawsuitDir(l).path, 'المرفقات'));

  List<Lawsuit> listLawsuits() {
    final out = <Lawsuit>[];
    if (!lawsuits.existsSync()) return out;
    for (final d in lawsuits.listSync().whereType<Directory>()) {
      final f = File(p.join(d.path, 'lawsuit.json'));
      if (!f.existsSync()) continue;
      try {
        out.add(Lawsuit.fromJson(jsonDecode(f.readAsStringSync())));
      } catch (_) {}
    }
    out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return out;
  }

  void saveLawsuit(Lawsuit l) {
    l.updatedAt = DateTime.now();
    final target = lawsuitDir(l);
    if (!target.existsSync()) {
      Directory? old;
      for (final d in lawsuits.listSync().whereType<Directory>()) {
        if (d.path.endsWith('_${l.id}')) old = d;
      }
      if (old != null && old.path != target.path) {
        old.renameSync(target.path);
      } else {
        target.createSync(recursive: true);
      }
    }
    final f = File(p.join(target.path, 'lawsuit.json'));
    final tmp = File('${f.path}.tmp')..writeAsStringSync(l.encode());
    if (f.existsSync()) f.deleteSync();
    tmp.renameSync(f.path);
  }

  void deleteLawsuit(Lawsuit l) {
    final d = lawsuitDir(l);
    if (d.existsSync()) d.deleteSync(recursive: true);
  }

  /// ينسخ مرفقاً إلى مجلد الدعوى ويعيد اسمه.
  String addAttachment(Lawsuit l, File src) {
    final dir = attachmentsDir(l)..createSync(recursive: true);
    var name = p.basename(src.path);
    var dest = File(p.join(dir.path, name));
    var i = 2;
    while (dest.existsSync()) {
      name = '${p.basenameWithoutExtension(src.path)} ($i)${p.extension(src.path)}';
      dest = File(p.join(dir.path, name));
      i++;
    }
    src.copySync(dest.path);
    return name;
  }

  File attachmentFile(Lawsuit l, Attachment a) => File(p.join(attachmentsDir(l).path, a.file));

  // ───── المكتبة ─────

  File get libraryJson => File(p.join(library.path, libraryFile));

  List<Defense> loadLibrary() {
    if (!libraryJson.existsSync()) return [];
    try {
      final j = jsonDecode(libraryJson.readAsStringSync());
      final list = (j is Map ? j['defenses'] : j) as List;
      return [for (final d in list) Defense.fromJson(d)];
    } catch (_) {
      return [];
    }
  }

  /// يحفظ المكتبة مع الإبقاء على العبارات الثابتة (phrases) ما لم تُمرَّر بدائلها.
  void saveLibrary(List<Defense> items, {Map<String, dynamic>? phrases}) {
    var keep = phrases;
    if (keep == null) {
      try {
        final j = jsonDecode(libraryJson.readAsStringSync());
        if (j is Map && j['phrases'] is Map) keep = Map<String, dynamic>.from(j['phrases']);
      } catch (_) {}
    }
    final data = const JsonEncoder.withIndent('  ').convert({
      'version': 1,
      if (keep != null && keep.isNotEmpty) 'phrases': keep,
      'defenses': [for (final d in items) d.toJson()],
    });
    final tmp = File('${libraryJson.path}.tmp')..writeAsStringSync(data);
    if (libraryJson.existsSync()) libraryJson.deleteSync();
    tmp.renameSync(libraryJson.path);
  }

  // ───── القوالب ─────

  /// قالب المرحلة، أو القالب البديل (قالب الرد على تقرير الخبير) إن لم يُستورد قالب خاص بها.
  File templateFor(MemoKind kind) {
    final own = File(p.join(templates.path, kind.templateFile));
    if (own.existsSync() || kind.fallback == null) return own;
    return File(p.join(templates.path, kind.fallback!.templateFile));
  }

  bool hasTemplate(MemoKind kind) => templateFor(kind).existsSync();

  /// هل للمرحلة قالب خاص بها (لا البديل)؟
  bool hasOwnTemplate(MemoKind kind) => File(p.join(templates.path, kind.templateFile)).existsSync();

  // ───── الإعدادات ─────

  File get settingsJson => File(p.join(settings.path, 'settings.json'));

  AppSettings loadSettings() {
    try {
      return AppSettings.fromJson(jsonDecode(settingsJson.readAsStringSync()));
    } catch (_) {
      return AppSettings();
    }
  }

  void saveSettings(AppSettings s) =>
      settingsJson.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(s.toJson()));

  // ───── حزمة البداية ─────

  /// يستورد حزمة (zip) فيها «القوالب/» و«المكتبة/». الدفوع تُدمج بالمعرّف، والقوالب تُستبدل.
  /// يعيد (عدد القوالب، عدد الدفوع الجديدة).
  (int, int) importPack(File zip) {
    final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    var templatesCount = 0;
    var added = 0;
    for (final f in archive.files) {
      if (!f.isFile) continue;
      final name = f.name.replaceAll('\\', '/');
      final parts = name.split('/').where((s) => s.isNotEmpty).toList();
      if (parts.length < 2) continue;
      final folder = parts[parts.length - 2];
      final base = parts.last;
      if (base.contains('..')) continue;
      if (folder == templatesDir && base.toLowerCase().endsWith('.docx')) {
        File(p.join(templates.path, base)).writeAsBytesSync(f.content as List<int>);
        templatesCount++;
      } else if (folder == libraryDir && base.toLowerCase().endsWith('.json')) {
        final incoming = jsonDecode(utf8.decode(f.content as List<int>));
        final list = (incoming is Map ? incoming['defenses'] : incoming) as List;
        final current = loadLibrary();
        final ids = current.map((d) => d.id).toSet();
        for (final d in list) {
          final def = Defense.fromJson(d);
          if (ids.add(def.id)) {
            current.add(def);
            added++;
          }
        }
        saveLibrary(current);
      }
    }
    return (templatesCount, added);
  }
}
