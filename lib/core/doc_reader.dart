/// قراءة نص المستندات: Word (docx) ونص عادي. ملفات PDF والصور المصوّرة في نسخة لاحقة.
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

class DocReadException implements Exception {
  DocReadException(this.message);
  final String message;
  @override
  String toString() => message;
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
      throw DocReadException(
          'قراءة ملفات PDF لم تُضف بعد في هذه النسخة. افتح الملف وانسخ نصه ثم الصقه في خانة «لصق النص».');
    case 'doc':
      throw DocReadException('صيغة doc القديمة غير مدعومة. احفظ الملف من Word بصيغة docx ثم أضفه.');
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
