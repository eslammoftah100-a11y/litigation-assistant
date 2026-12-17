/// يبني ملف Word من القالب المعتمد: يستنسخ الفقرات النموذجية ولا يخترع أي تنسيق.
library;

import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'arabic.dart';
import 'memo_composer.dart';
import 'models.dart';

class TemplateException implements Exception {
  TemplateException(this.message);
  final String message;
  @override
  String toString() => message;
}

class _Proto {
  _Proto(this.pPr, this.plain, this.emphasis);
  final XmlElement? pPr;
  final XmlElement? plain;
  final XmlElement? emphasis;
}

String _text(XmlElement e) => e.findAllElements('w:t').map((t) => t.innerText).join();

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// قيم الرموز في الصندوق العلوي وترويسة التتابع.
Map<String, String> caseTokens(CaseFile c) => {
      '⟦PLAINTIFF⟧': c.plaintiff,
      '⟦CASE_NO⟧': c.caseNo,
      '⟦CASE_YEAR⟧': c.caseYear,
      '⟦COURT⟧': c.court,
      '⟦REG_NO⟧': c.regNo,
      '⟦YEARS⟧': c.taxType.trim().isEmpty ? c.years : '${c.years} ( ${c.taxType} )',
    };

/// [logoPng]: شعار بديل بصيغة PNG مع عرضه وارتفاعه بالبكسل (لضبط النسبة).
List<int> buildDocx(List<int> templateBytes, CaseFile c, List<Block> blocks,
    {Letterhead? letterhead, (List<int>, int, int)? logoPng, Map<String, String> extraTokens = const {}}) {
  final archive = ZipDecoder().decodeBytes(templateBytes);
  final docEntry = archive.findFile('word/document.xml');
  if (docEntry == null) throw TemplateException('ملف القالب غير صالح.');
  final ph = Phrases(null);
  final tokens = {
    ...caseTokens(c),
    ...(letterhead ?? Letterhead()).tokens(),
    '⟦MEMO_TITLE⟧': ph.title(c.kind),
    '⟦MEMO_TITLE_PLAIN⟧': ph.plainTitle(c.kind),
    '⟦LBL_PARTY⟧': c.kind == MemoKind.appeal ? 'المطعون ضده' : 'اسم الطاعن',
    ...extraTokens,
  };
  final logoTarget = logoPng == null ? null : _letterheadLogo(archive);

  var docXml = utf8.decode(docEntry.content as List<int>);
  for (final e in tokens.entries) {
    docXml = docXml.replaceAll(e.key, _esc(fixTanween(e.value)));
  }
  final doc = XmlDocument.parse(docXml);
  final body = doc.findAllElements('w:body').first;

  // النماذج
  final protos = <String, _Proto>{};
  final toRemove = <XmlElement>[];
  XmlElement? marker;
  for (final p in body.childElements.where((e) => e.name.qualified == 'w:p').toList()) {
    final m = RegExp(r'⟦P:([A-Z_0-9]+)⟧').firstMatch(_text(p));
    if (m == null) continue;
    final name = m.group(1)!;
    final runs = p.findElements('w:r').toList();
    XmlElement? rpr(int i) => i < runs.length ? runs[i].getElement('w:rPr') : null;
    protos[name] = _Proto(p.getElement('w:pPr'), rpr(0), rpr(1));
    if (name == 'CONTENT') {
      marker = p;
    } else {
      toRemove.add(p);
    }
  }
  if (marker == null) throw TemplateException('القالب لا يحوي موضع المحتوى. استورد حزمة القوالب من جديد.');

  XmlElement? tableProto;
  for (final t in body.childElements.where((e) => e.name.qualified == 'w:tbl')) {
    if (t.children.whereType<XmlComment>().any((cm) => cm.value.contains('⟦T:TABLE⟧'))) {
      tableProto = t;
      toRemove.add(t);
    }
  }

  final newNodes = <XmlNode>[];
  for (final b in blocks) {
    switch (b) {
      case ParaBlock():
        final proto = protos[b.proto] ?? protos['BODY'] ?? protos.values.first;
        newNodes.add(_paragraph(proto, b.segs));
      case TableBlock():
        if (tableProto != null) newNodes.add(_table(tableProto, b.data));
    }
  }

  final idx = body.children.indexOf(marker);
  body.children.insertAll(idx, newNodes);
  marker.remove();
  for (final e in toRemove) {
    e.remove();
  }

  final out = Archive();
  for (final f in archive.files) {
    if (!f.isFile) continue;
    List<int> data = f.content as List<int>;
    if (f.name == 'word/document.xml') {
      data = utf8.encode(doc.toXmlString());
    } else if (RegExp(r'^word/(header|footer)\d+\.xml$').hasMatch(f.name)) {
      var s = utf8.decode(data);
      if (logoTarget != null && f.name == logoTarget.$1) s = _retargetLogo(s, logoTarget.$2, logoPng!.$2, logoPng.$3);
      for (final e in tokens.entries) {
        s = s.replaceAll(e.key, _esc(fixTanween(e.value)));
      }
      data = utf8.encode(s);
    } else if (logoTarget != null && f.name == logoTarget.$3) {
      data = logoPng!.$1;
    }
    out.addFile(ArchiveFile(f.name, data.length, data));
  }
  return ZipEncoder().encode(out);
}

XmlElement _paragraph(_Proto proto, List<Seg> segs) {
  final children = <XmlNode>[];
  if (proto.pPr != null) children.add(proto.pPr!.copy());
  for (final s in segs) {
    final rPr = (s.emphasis ? proto.emphasis : proto.plain) ?? proto.plain;
    final lines = fixTanween(s.text).split('\n');
    for (var i = 0; i < lines.length; i++) {
      final runKids = <XmlNode>[];
      if (rPr != null) runKids.add(rPr.copy());
      if (i > 0) runKids.add(XmlElement(XmlName('w:br')));
      runKids.add(XmlElement(XmlName('w:t'), [XmlAttribute(XmlName('xml:space'), 'preserve')], [XmlText(lines[i])]));
      children.add(XmlElement(XmlName('w:r'), [], runKids));
    }
  }
  return XmlElement(XmlName('w:p'), [], children);
}

/// جدول بخصائص جدول القالب: الصف الأول عناوين، والباقي بيانات، والأعمدة بعرض متساوٍ.
XmlElement _table(XmlElement proto, TableData data) {
  final t = proto.copy();
  t.children.removeWhere((n) => n is XmlComment);
  final rows = t.findElements('w:tr').toList();
  if (rows.isEmpty) return t;
  final headRow = rows.first;
  final dataRow = rows.length > 1 ? rows[1] : rows.first;
  for (final r in rows) {
    r.remove();
  }
  final cols = [data.headers.length, ...data.rows.map((r) => r.length)].reduce((a, b) => a > b ? a : b);
  if (cols == 0) return t;

  final tblW = int.tryParse(t.getElement('w:tblPr')?.getElement('w:tblW')?.getAttribute('w:w') ?? '') ?? 8482;
  final colW = tblW ~/ cols;
  final grid = t.getElement('w:tblGrid');
  if (grid != null) {
    grid.children.clear();
    for (var i = 0; i < cols; i++) {
      grid.children.add(XmlElement(XmlName('w:gridCol'), [XmlAttribute(XmlName('w:w'), '$colW')]));
    }
  }

  XmlElement makeRow(XmlElement protoRow, List<String> values) {
    final row = protoRow.copy();
    final cellProto = row.findElements('w:tc').first.copy();
    row.children.removeWhere((n) => n is XmlElement && n.name.qualified == 'w:tc');
    for (var i = 0; i < cols; i++) {
      final cell = cellProto.copy();
      final tcPr = cell.getElement('w:tcPr');
      tcPr?.children.removeWhere((n) => n is XmlElement && (n.name.qualified == 'w:gridSpan' || n.name.qualified == 'w:vMerge'));
      final tcW = tcPr?.getElement('w:tcW');
      if (tcW != null) {
        tcW.setAttribute('w:w', '$colW');
        tcW.setAttribute('w:type', 'dxa');
      }
      final paras = cell.findElements('w:p').toList();
      for (var k = 1; k < paras.length; k++) {
        paras[k].remove();
      }
      final p = paras.first;
      final runs = p.findElements('w:r').toList();
      final rPr = runs.isNotEmpty ? runs.first.getElement('w:rPr')?.copy() : null;
      for (final r in runs) {
        r.remove();
      }
      p.children.add(XmlElement(XmlName('w:r'), [], [
        if (rPr != null) rPr,
        XmlElement(XmlName('w:t'), [XmlAttribute(XmlName('xml:space'), 'preserve')],
            [XmlText(fixTanween(i < values.length ? values[i] : ''))]),
      ]));
      row.children.add(cell);
    }
    return row;
  }

  if (data.headers.isNotEmpty) t.children.add(makeRow(headRow, data.headers));
  for (final r in data.rows) {
    t.children.add(makeRow(dataRow, r));
  }
  return t;
}


/// يحدد شعار الترويسة الأولى: (ملف الترويسة، معرّف الصورة، مسار الصورة).
(String, String, String)? _letterheadLogo(Archive archive) {
  for (final f in archive.files) {
    if (!RegExp(r'^word/header\d+\.xml$').hasMatch(f.name)) continue;
    final s = utf8.decode(f.content as List<int>);
    if (!s.contains('⟦ORG1⟧')) continue;
    final m = RegExp(r'<a:blip r:embed="([^"]+)"').firstMatch(s);
    if (m == null) return null;
    final rels = archive.findFile('word/_rels/${f.name.split('/').last}.rels');
    if (rels == null) return null;
    final r = RegExp('Id="${m.group(1)}"[^>]*Target="([^"]+)"').firstMatch(utf8.decode(rels.content as List<int>)) ??
        RegExp('Target="([^"]+)"[^>]*Id="${m.group(1)}"').firstMatch(utf8.decode(rels.content as List<int>));
    if (r == null || !r.group(1)!.toLowerCase().endsWith('.png')) return null;
    return (f.name, m.group(1)!, 'word/${r.group(1)!}');
  }
  return null;
}

/// يزيل مؤثرات الصورة القديمة ويضبط الارتفاع على نسبة الشعار الجديد بنفس العرض.
String _retargetLogo(String xml, String rid, int w, int h) {
  var s = xml.replaceAllMapped(
      RegExp('(<a:blip r:embed="$rid")>(?:(?!</a:blip>).)*</a:blip>', dotAll: true), (m) => '${m.group(1)}/>');
  if (w > 0 && h > 0) {
    final ext = RegExp(r'<wp:extent cx="(\d+)" cy="(\d+)"/>').firstMatch(s);
    if (ext != null) {
      final cx = int.parse(ext.group(1)!);
      final oldCy = ext.group(2)!;
      final cy = (cx * h / w).round();
      s = s.replaceFirst('<wp:extent cx="$cx" cy="$oldCy"/>', '<wp:extent cx="$cx" cy="$cy"/>');
      s = s.replaceFirst(RegExp('<a:ext cx="$cx" cy="\\d+"/>'), '<a:ext cx="$cx" cy="$cy"/>');
    }
  }
  return s;
}
