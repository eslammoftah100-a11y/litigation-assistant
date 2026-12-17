/// قراءة نص المستندات: Word (docx/doc)، PDF النصي، ونص عادي.
/// ملفات PDF وdoc تُحوَّل محلياً عبر برنامج Word على الجهاز (أو LibreOffice إن وُجد).
/// الملف الممسوح ضوئياً بلا نص يُرفض هنا، ويمكن قراءته بالذكاء الاصطناعي إن سمح المستخدم.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

class DocReadException implements Exception {
  DocReadException(this.message, {this.scanned = false});
  final String message;

  /// الملف صورة ممسوحة بلا طبقة نص.
  final bool scanned;
  @override
  String toString() => message;
}

/// يقرأ أي مستند مدعوم، ويحوّل PDF وdoc عبر Word/LibreOffice على الجهاز.
Future<String> readAnyDocument(File f) async {
  final ext = f.path.toLowerCase().split('.').last;
  if (ext != 'pdf' && ext != 'doc') return readDocumentText(f);
  final tmp = Directory.systemTemp.createTempSync('la_read_');
  try {
    final docx = await _convertToDocx(f, tmp);
    final text = docxToText(docx.readAsBytesSync());
    final letters = RegExp(r'[\u0621-\u064Aa-zA-Z]').allMatches(text).length;
    if (ext == 'pdf' && letters < 80) {
      throw DocReadException(
          'الملف صورة ممسوحة ضوئياً بلا نص قابل للقراءة. يمكن قراءته بالذكاء الاصطناعي إن سمحت بذلك من الإعدادات، أو الصق نصه يدوياً.',
          scanned: true);
    }
    return text;
  } finally {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  }
}

Future<File> _convertToDocx(File src, Directory out) async {
  final dst = p.join(out.path, '${p.basenameWithoutExtension(src.path)}.docx');
  if (Platform.isWindows) {
    String q(String s) => s.replaceAll("'", "''");
    final script = '''
\$ErrorActionPreference = 'Stop'
\$w = New-Object -ComObject Word.Application
\$w.Visible = \$false
\$w.DisplayAlerts = 0
try {
  \$d = \$w.Documents.Open('${q(src.path)}', \$false, \$true, \$false)
  \$d.SaveAs2('${q(dst)}', 16)
  \$d.Close(\$false)
} finally { \$w.Quit() }
''';
    final r = await Process.run('powershell', ['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-Command', script]);
    if (r.exitCode == 0 && File(dst).existsSync()) return File(dst);
  }
  for (final exe in [
    r'C:\Program Files\LibreOffice\program\soffice.exe',
    r'C:\Program Files (x86)\LibreOffice\program\soffice.exe',
    '/usr/bin/soffice',
  ]) {
    if (!File(exe).existsSync()) continue;
    final args = ['--headless'];
    if (src.path.toLowerCase().endsWith('.pdf')) args.add('--infilter=writer_pdf_import');
    args.addAll(['--convert-to', 'docx', '--outdir', out.path, src.path]);
    final r = await Process.run(exe, args);
    if (r.exitCode == 0 && File(dst).existsSync()) return File(dst);
  }
  throw DocReadException('تعذر فتح الملف: قراءة PDF وdoc تحتاج برنامج Microsoft Word على الجهاز. '
      'افتح الملف وانسخ نصه ثم الصقه في الخانة.');
}

String readDocumentText(File f) {
  final ext = f.path.toLowerCase().split('.').last;
  switch (ext) {
    case 'docx':
      return docxToText(f.readAsBytesSync());
    case 'txt':
      final bytes = f.readAsBytesSync();
      try {
        return utf8.decode(bytes);
      } catch (_) {
        return latin1.decode(bytes);
      }
    case 'pdf':
    case 'doc':
      throw DocReadException('استخدم readAnyDocument لملفات PDF وdoc.');
    default:
      throw DocReadException('صيغة غير مدعومة: $ext');
  }
}

/// نص ملف Word فقرةً فقرة (يشمل الجداول وصناديق النص).
String docxToText(List<int> bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final entry = archive.findFile('word/document.xml');
  if (entry == null) throw DocReadException('الملف ليس مستند Word صالحاً.');
  final doc = XmlDocument.parse(utf8.decode(entry.content as List<int>));
  final out = <String>[];
  for (final para in doc.findAllElements('w:p')) {
    // فقرات صناديق النص تتكرر في Choice وFallback: نتجنب التكرار المتتالي
    if (para.ancestors.whereType<XmlElement>().any((a) => a.name.qualified == 'mc:Fallback')) continue;
    final b = StringBuffer();
    for (final node in para.descendants.whereType<XmlElement>()) {
      switch (node.name.qualified) {
        case 'w:t':
          b.write(node.innerText);
        case 'w:tab':
          b.write('\t');
        case 'w:br':
          b.write('\n');
      }
    }
    final t = b.toString();
    // الفقرات المتداخلة (صندوق نص داخل فقرة) تُقرأ مرتين؛ نحتفظ بالداخلية
    if (para.descendants.whereType<XmlElement>().any((e) => e.name.qualified == 'w:p')) continue;
    if (t.trim().isEmpty) {
      out.add('');
      continue;
    }
    out.add(t);
  }
  return out.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}
