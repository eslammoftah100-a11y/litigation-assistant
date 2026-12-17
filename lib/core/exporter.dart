/// حفظ المذكرة على الجهاز بصيغة Word، وتحويلها إلى PDF عبر Word نفسه (أو LibreOffice إن وُجد).
library;

import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import 'docx_writer.dart';
import 'memo_composer.dart';
import 'models.dart';
import 'storage.dart';

class ExportResult {
  ExportResult(this.docx, this.pdf, this.pdfError);
  final File docx;
  final File? pdf;
  final String? pdfError;
}

/// اسم الملف بإصدار مرقّم: مذكرة_دفاع_1234_26_ق_v1.docx
File nextMemoFile(Storage st, CaseFile c) {
  final dir = st.caseMemosDir(c)..createSync(recursive: true);
  final kind = switch (c.kind) {
    MemoKind.petitionReply => 'مذكرة_دفاع',
    MemoKind.expertReply => 'مذكرة_رد_على_تقرير_الخبير',
    MemoKind.judgmentOpinion => 'مذكرة_رأي_في_الحكم',
    MemoKind.appeal => 'مذكرة_أسباب_الطعن',
  };
  final base = '${kind}_${c.caseNo.isEmpty ? 'بلا_رقم' : c.caseNo}_${c.caseYear.isEmpty ? '0' : c.caseYear}_ق';
  var v = 1;
  File f;
  do {
    f = File(p.join(dir.path, '${base}_v$v.docx'));
    v++;
  } while (f.existsSync());
  return f;
}

(List<int>, int, int)? loadLogo(String path) {
  if (path.isEmpty) return null;
  final f = File(path);
  if (!f.existsSync()) return null;
  final decoded = img.decodeImage(f.readAsBytesSync());
  if (decoded == null) return null;
  return (img.encodePng(decoded), decoded.width, decoded.height);
}

Future<ExportResult> exportMemo(Storage st, CaseFile c, AppSettings s, Phrases ph, {required bool pdf}) async {
  final tpl = st.templateFor(c.kind);
  if (!tpl.existsSync()) {
    throw TemplateException('قالب «${c.kind.label}» غير موجود. استورد حزمة البداية من الإعدادات.');
  }
  final blocks = composeMemo(c, ph);
  final bytes = buildDocx(tpl.readAsBytesSync(), c, blocks,
      letterhead: s.letterhead,
      logoPng: loadLogo(s.letterhead.logoPath),
      extraTokens: {'⟦MEMO_TITLE⟧': ph.title(c.kind), '⟦MEMO_TITLE_PLAIN⟧': ph.plainTitle(c.kind)});
  final out = nextMemoFile(st, c)..writeAsBytesSync(bytes);
  if (!pdf) return ExportResult(out, null, null);
  try {
    final pdfFile = await convertToPdf(out);
    return ExportResult(out, pdfFile, null);
  } catch (e) {
    return ExportResult(out, null, e.toString());
  }
}

/// خطاب طلب الطعن على نفس القالب، بعنوانه الخاص.
Future<ExportResult> exportLetter(Storage st, CaseFile c, AppSettings s, Phrases ph, {bool pdf = false}) async {
  final tpl = st.templateFor(c.kind);
  if (!tpl.existsSync()) throw TemplateException('القالب غير موجود. استورد حزمة البداية من الإعدادات.');
  final bytes = buildDocx(tpl.readAsBytesSync(), c, composeLetter(c, ph),
      letterhead: s.letterhead,
      logoPng: loadLogo(s.letterhead.logoPath),
      extraTokens: {'⟦MEMO_TITLE⟧': ph.letterTitle, '⟦MEMO_TITLE_PLAIN⟧': ph.letterPlainTitle});
  final dir = st.caseMemosDir(c)..createSync(recursive: true);
  final base = 'خطاب_طلب_الطعن_${c.caseNo.isEmpty ? 'بلا_رقم' : c.caseNo}_${c.caseYear.isEmpty ? '0' : c.caseYear}_ق';
  var v = 1;
  File out;
  do {
    out = File(p.join(dir.path, '${base}_v$v.docx'));
    v++;
  } while (out.existsSync());
  out.writeAsBytesSync(bytes);
  if (!pdf) return ExportResult(out, null, null);
  try {
    return ExportResult(out, await convertToPdf(out), null);
  } catch (e) {
    return ExportResult(out, null, e.toString());
  }
}

Future<File> convertToPdf(File docx) async {
  final pdfPath = p.setExtension(docx.path, '.pdf');
  if (Platform.isWindows) {
    String q(String s) => s.replaceAll("'", "''");
    final script = '''
\$ErrorActionPreference = 'Stop'
\$w = New-Object -ComObject Word.Application
\$w.Visible = \$false
\$w.DisplayAlerts = 0
try {
  \$d = \$w.Documents.Open('${q(docx.path)}', \$false, \$true)
  \$d.ExportAsFixedFormat('${q(pdfPath)}', 17)
  \$d.Close(\$false)
} finally { \$w.Quit() }
''';
    final r = await Process.run('powershell', ['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-Command', script]);
    if (r.exitCode == 0 && File(pdfPath).existsSync()) return File(pdfPath);
    final office = _findSoffice();
    if (office != null) return _soffice(office, docx, pdfPath);
    throw Exception('تعذر التحويل إلى PDF: يلزم وجود Microsoft Word أو LibreOffice على الجهاز. ملف Word حُفظ بنجاح.');
  }
  final office = _findSoffice() ?? 'soffice';
  return _soffice(office, docx, pdfPath);
}

String? _findSoffice() {
  for (final c in [
    r'C:\Program Files\LibreOffice\program\soffice.exe',
    r'C:\Program Files (x86)\LibreOffice\program\soffice.exe',
    '/usr/bin/soffice',
  ]) {
    if (File(c).existsSync()) return c;
  }
  return null;
}

Future<File> _soffice(String exe, File docx, String pdfPath) async {
  final r = await Process.run(exe, ['--headless', '--convert-to', 'pdf', '--outdir', p.dirname(docx.path), docx.path]);
  if (r.exitCode != 0 || !File(pdfPath).existsSync()) {
    throw Exception('تعذر التحويل إلى PDF. ملف Word حُفظ بنجاح.');
  }
  return File(pdfPath);
}

/// يفتح ملفاً أو مجلداً في ويندوز.
Future<void> openInSystem(String path) async {
  if (Platform.isWindows) {
    await Process.run('explorer', [path]);
  } else if (Platform.isLinux) {
    await Process.run('xdg-open', [path]);
  }
}
