/// مرجع المذكرات: فهرس محلي لمذكرات Word السابقة، مقسمة إلى دفوع تحت عناوينها، مع بحث بالتقارب اللفظي.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;

import 'arabic.dart';
import 'doc_reader.dart';

class RefSection {
  RefSection({required this.file, required this.heading, required this.body});
  final String file;
  final String heading;
  final String body;

  Map<String, dynamic> toJson() => {'file': file, 'heading': heading, 'body': body};
  factory RefSection.fromJson(Map<String, dynamic> j) =>
      RefSection(file: j['file'] ?? '', heading: j['heading'] ?? '', body: j['body'] ?? '');

  /// فقرات المتن.
  List<String> get paragraphs => body.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
}

class RefHit {
  RefHit(this.section, this.score);
  final RefSection section;
  final double score;
}

final _headingRe = RegExp(
  r'^\s*(?:(?:أولا|اولا|ثانيا|ثالثا|رابعا|خامسا|سادسا|سابعا|ثامنا|تاسعا|عاشرا|حادي عشر|ثاني عشر)[ًا]*)\s*[:：\-–]',
);
final _endRe = RegExp(r'^\s*(?:ومن جماع ما تقدم|وبناء[ًا]* عليه|بناء[ًا]* عليه|الطلبات|لهذه الأسباب|لذلك)');

String _strip(String s) => s.replaceAll(RegExp('[ًٌٍَُِّْـ]'), '');

/// يقسم نص مذكرة إلى دفوع تحت عناوينها المرتبة.
List<RefSection> splitMemo(String fileName, String text) {
  final out = <RefSection>[];
  String? heading;
  final body = <String>[];
  void flush() {
    if (heading != null) {
      final b = body.join('\n').trim();
      if (b.split(RegExp(r'\s+')).length >= 25) out.add(RefSection(file: fileName, heading: heading!, body: b));
    }
    heading = null;
    body.clear();
  }

  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final bare = _strip(line);
    if (_headingRe.hasMatch(bare) && line.length < 260 && !bare.contains('بصفة أصلية') && !bare.contains('احتياطيا')) {
      flush();
      heading = line;
      continue;
    }
    if (_endRe.hasMatch(bare)) {
      flush();
      continue;
    }
    if (heading != null) body.add(line);
  }
  flush();
  return out;
}

const _stop = {
  'على', 'الى', 'إلى', 'التي', 'الذي', 'ذلك', 'هذا', 'هذه', 'كما', 'وقد', 'قد', 'فيما', 'بشأن', 'الطاعن', 'الطاعنه',
  'المأموريه', 'اللجنه', 'قرار', 'الطعن', 'وهذا', 'النعي', 'مردود', 'عليه', 'عن', 'من', 'في', 'او', 'أو', 'ان', 'أن',
  'تم', 'كان', 'لم', 'مع', 'بما', 'وهو', 'وان', 'الثابت', 'الاوراق', 'سنه', 'سنوات', 'النزاع',
};

Iterable<String> _tokens(String s) =>
    normalizeAr(s).replaceAll(RegExp(r'[^\u0621-\u064A0-9 ]'), ' ').split(' ').where((w) => w.length > 2 && !_stop.contains(w)).map(
        (w) => w.startsWith('ال') && w.length > 4 ? w.substring(2) : (w.startsWith('وال') && w.length > 5 ? w.substring(3) : w));

class ReferenceIndex {
  ReferenceIndex(this.sections) {
    _rebuild();
  }

  final List<RefSection> sections;
  final Map<String, int> _df = {};
  final List<Map<String, int>> _tf = [];

  void _rebuild() {
    _df.clear();
    _tf.clear();
    for (final s in sections) {
      final tf = <String, int>{};
      for (final t in _tokens('${s.heading} ${s.heading} ${s.body}')) {
        tf[t] = (tf[t] ?? 0) + 1;
      }
      _tf.add(tf);
      for (final t in tf.keys) {
        _df[t] = (_df[t] ?? 0) + 1;
      }
    }
  }

  int get fileCount => sections.map((s) => s.file).toSet().length;

  List<RefHit> search(String query, {int top = 4}) {
    if (sections.isEmpty) return [];
    final q = _tokens(query).toSet();
    final n = sections.length;
    final hits = <RefHit>[];
    for (var i = 0; i < sections.length; i++) {
      var score = 0.0;
      final tf = _tf[i];
      for (final t in q) {
        final f = tf[t];
        if (f == null) continue;
        score += (1 + math.log(f)) * math.log(1 + n / (_df[t] ?? 1));
      }
      if (score > 0) hits.add(RefHit(sections[i], score / math.sqrt(1 + tf.length / 80)));
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.take(top).where((h) => h.score >= 2).toList();
  }

  // ───── التخزين ─────

  static File indexFile(Directory root) => File(p.join(root.path, 'المراجع', 'فهرس_المذكرات.json'));

  static ReferenceIndex load(Directory root) {
    final f = indexFile(root);
    if (!f.existsSync()) return ReferenceIndex([]);
    try {
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      return ReferenceIndex([for (final s in (j['sections'] as List)) RefSection.fromJson(s)]);
    } catch (_) {
      return ReferenceIndex([]);
    }
  }

  void save(Directory root) {
    final f = indexFile(root)..parent.createSync(recursive: true);
    f.writeAsStringSync(jsonEncode({'version': 1, 'sections': [for (final s in sections) s.toJson()]}));
  }

  /// يضيف مذكرات (يستبدل ما سبق فهرسته من الملف نفسه). يعيد (عدد الملفات المقروءة، عدد الدفوع، ملفات تعذرت).
  (int, int, List<String>) addFiles(List<File> files) {
    var read = 0;
    var added = 0;
    final failed = <String>[];
    for (final f in files) {
      final name = p.basename(f.path);
      if (name.startsWith('~\$')) continue; // ملفات Word المؤقتة
      try {
        final secs = splitMemo(name, docxToText(f.readAsBytesSync()));
        sections.removeWhere((s) => s.file == name);
        sections.addAll(secs);
        read++;
        added += secs.length;
      } catch (_) {
        failed.add(name);
      }
    }
    _rebuild();
    return (read, added, failed);
  }

  void removeFile(String name) {
    sections.removeWhere((s) => s.file == name);
    _rebuild();
  }

  void clear() {
    sections.clear();
    _rebuild();
  }
}
