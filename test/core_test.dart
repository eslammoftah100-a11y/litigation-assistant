import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:litigation_assistant/core/analyzer.dart';
import 'package:litigation_assistant/core/anonymizer.dart';
import 'package:litigation_assistant/core/arabic.dart';
import 'package:litigation_assistant/core/doc_reader.dart';
import 'package:litigation_assistant/core/docx_writer.dart';
import 'package:litigation_assistant/core/memo_composer.dart';
import 'package:litigation_assistant/core/models.dart';
import 'package:litigation_assistant/core/references.dart';

/// عريضة تجريبية مصطنعة (لا تخص ممولاً حقيقياً).
const samplePetition = '''
السيد المستشار / نائب رئيس مجلس الدولة
مقدمه لسيادتكم / شركة النموذج التجريبي للتجارة
ضد / رئيس مصلحة الضرائب بصفته
الموضوع
أصدرت لجنة الطعن الضريبي – اللجنة المدمجة الثالثة – قرارها في الطعن رقم ( 1234 ) لسنة 2025 بجلسة 10/03/2026 عن سنوات النزاع 2019/2021
أسباب الطعن
أولاً : الإيرادات المضافة تقديرياً
تنعى الشركة على القرار تأييد إضافة إيرادات تقديرية بمبلغ 500,000 جنيه عن سنة 2019 رغم تطابق المصادر.
ثانياً : نسبة صافي الربح
تطلب الشركة تخفيض نسبة صافي الربح المطبقة إلى 3% بدلاً من 6% لمغالاة التقدير.
ثالثاً : الإحالة إلى الخبراء
تطلب الشركة إحالة الدعوى إلى مكتب خبراء وزارة العدل.
لذلك
تلتمس الشركة إلغاء القرار.
''';

void main() {
  test('تفقيط المبالغ', () {
    expect(numberToArabicWords(8991860), 'ثمانية ملايين وتسعمائة وواحد وتسعون ألف وثمانمائة وستون');
    expect(numberToArabicWords(500000), 'خمسمائة ألف');
    expect(numberToArabicWords(2000), 'ألفان');
    expect(numberToArabicWords(3000), 'ثلاثة آلاف');
    expect(numberToArabicWords(1100), 'ألف ومائة');
    expect(numberToArabicWords(15), 'خمسة عشر');
    expect(parseAmount('500,000 جنيه'), 500000);
    expect(parseAmount('٨٩٩١٨٦٠'), 8991860);
  });

  test('تنوين الفتح على الألف', () {
    expect(fixTanween('استرشادًا وأعمالًا'), 'استرشاداً وأعمالاً');
    expect(ordinalAr(1), 'أولاً');
    expect(ordinalAr(11), 'حادي عشر');
  });

  test('استخراج بيانات الدعوى وأوجه النعي', () {
    final g = guessCaseInfo(samplePetition);
    expect(g.appealNo, '1234');
    expect(g.appealYear, '2025');
    expect(g.sessionDate, '10/03/2026');
    expect(g.years, '2019/2021');
    final pts = extractPoints(samplePetition);
    expect(pts.length, 3);
    expect(pts[0].title, contains('الإيرادات المضافة'));
    expect(pts[0].amount, '500000');
    expect(pts[1].title, contains('نسبة صافي الربح'));
  });

  test('مطابقة الدفوع', () {
    final lib = [
      Defense(id: 'profit-rate', title: 'نسبة صافي الربح', keywords: ['نسبة صافي الربح', 'المغالاة']),
      Defense(id: 'experts', title: 'طلب الإحالة للخبراء', keywords: ['خبراء وزارة العدل', 'الإحالة']),
    ];
    final pts = extractPoints(samplePetition);
    expect(matchDefenses(pts[1].source, lib, MemoKind.petitionReply).first.defense.id, 'profit-rate');
    expect(matchDefenses(pts[2].source, lib, MemoKind.petitionReply).first.defense.id, 'experts');
    final p = pts[0];
    applyDefense(p, Defense(id: 'x', title: 't', claimTemplate: 'يطلب الطاعن إلغاء {المبلغ}', response: ['وهذا النعي مردود عليه']));
    expect(p.claim, contains('500000 جنيه (خمسمائة ألف جنيهاً)'));
  });

  test('التجريد وإعادته', () {
    final a = Anonymizer();
    const src = 'الطاعن شركة النموذج رقم تسجيل 601101529 والرقم القومي 28501011234567';
    final hidden = a.hide(src, names: ['شركة النموذج'], numbers: ['601101529']);
    expect(hidden.contains('601101529'), isFalse);
    expect(hidden.contains('شركة النموذج'), isFalse);
    expect(hidden.contains('28501011234567'), isFalse);
    expect(a.restore(hidden), src);
  });

  test('بناء مذكرة من القالب', () {
    final tplPath = Platform.environment['LA_TEMPLATE'];
    if (tplPath == null || !File(tplPath).existsSync()) {
      markTestSkipped('LA_TEMPLATE غير محدد');
      return;
    }
    final c = CaseFile(
      id: 't1',
      caseNo: '1111',
      caseYear: '27',
      plaintiff: 'شركة النموذج التجريبي',
      regNo: '000000000',
      years: '2019/2021',
      committeeName: 'اللجنة المدمجة الثالثة',
      appealNo: '1234',
      appealYear: '2025',
      sessionDate: '10/03/2026',
      decisionTable: TableData(headers: ['السنة', 'صافي الربح', 'بالحروف'], rows: [
        ['2019', '8991860', numberToArabicWords(8991860)],
      ]),
      points: extractPoints(samplePetition),
    );
    for (final p in c.points) {
      p.response = ['وهذا النعي مردود عليه ، ذلك أن الثابت بالأوراق أن الطاعن لم يقدم دليلاً.'];
    }
    final blocks = composeMemo(c, Phrases(null));
    final bytes = buildDocx(File(tplPath).readAsBytesSync(), c, blocks);
    final out = File(Platform.environment['LA_OUT'] ?? '${Directory.systemTemp.path}/memo_test.docx')
      ..writeAsBytesSync(bytes);
    final text = docxToText(out.readAsBytesSync());
    expect(text, contains('شركة النموذج التجريبي'));
    expect(text, contains('أولاً : بشأن'));
    expect(text, contains('مأمور القضايا'));
    expect(text.contains('⟦'), isFalse);
    expect(text.contains('ًا'), isFalse);
  });

  test('مرجع المذكرات: التقسيم والبحث', () {
    final dir = Platform.environment['LA_SAMPLES'];
    if (dir == null || !Directory(dir).existsSync()) {
      markTestSkipped('LA_SAMPLES غير محدد');
      return;
    }
    final idx = ReferenceIndex([]);
    final files = Directory(dir).listSync().whereType<File>().where((f) => f.path.endsWith('.docx')).toList();
    final (read, added, failed) = idx.addFiles(files);
    expect(failed, isEmpty);
    expect(read, files.length);
    expect(added, greaterThan(5));
    final hits = idx.search('تطلب الشركة تخفيض نسبة صافي ربح الاستيراد لمغالاة التقدير');
    expect(hits, isNotEmpty);
    // ignore: avoid_print
    print('أقرب مقطع: ${hits.first.section.heading}');
    final hits2 = idx.search('بطلان تقرير الخبير لعدم دعوة المصلحة لحضور جلسات الخبرة');
    // ignore: avoid_print
    print('أقرب مقطع: ${hits2.first.section.heading}');
    for (final s in idx.sections) {
      // ignore: avoid_print
      print('• ${s.file}: ${s.heading}');
    }
  });
}
