import 'dart:io';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litigation_assistant/core/agenda.dart';
import 'package:litigation_assistant/core/analyzer.dart';
import 'package:litigation_assistant/core/anonymizer.dart';
import 'package:litigation_assistant/core/arabic.dart';
import 'package:litigation_assistant/core/doc_reader.dart';
import 'package:litigation_assistant/core/docx_writer.dart';
import 'package:litigation_assistant/core/memo_composer.dart';
import 'package:litigation_assistant/core/models.dart';
import 'package:litigation_assistant/core/references.dart';
import 'package:litigation_assistant/core/storage.dart';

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

  test('استخراج بيانات الحكم أوفلاين', () {
    final g = guessJudgment(sampleJudgment);
    expect(g.circuit, contains('الدائرة الأولى'));
    expect(g.session, '15/11/2026');
    expect(g.operative, contains('بإلغاء القرار المطعون فيه'));
    expect(g.reasons.length, greaterThanOrEqualTo(2));
  });

  for (final kind in [MemoKind.judgmentOpinion, MemoKind.appeal]) {
    test('بناء ${kind.label} على قالب تقرير الخبير', () {
      final tplPath = Platform.environment['LA_TEMPLATE_EXPERT'];
      if (tplPath == null || !File(tplPath).existsSync()) {
        markTestSkipped('LA_TEMPLATE_EXPERT غير محدد');
        return;
      }
      final g = guessJudgment(sampleJudgment);
      final c = CaseFile(
        id: 't${kind.index}',
        kind: kind,
        caseNo: '1111',
        caseYear: '27',
        plaintiff: 'شركة النموذج التجريبي للتجارة',
        regNo: '000000000',
        years: '2019',
        committeeName: 'اللجنة المدمجة الثالثة',
        appealNo: '1234',
        appealYear: '2025',
        judgmentCourt: g.court ?? '',
        judgmentCircuit: g.circuit ?? '',
        judgmentSession: g.session ?? '',
        judgmentOperative: g.operative ?? '',
        judgmentReasons: g.reasons,
        sltBranch: 'دمنهور ثان',
        points: [
          DisputePoint(
            title: 'مخالفة الحكم للثابت بالأوراق بشأن الإيرادات التقديرية',
            response: ['أقام الحكم قضاءه على انتظام الدفاتر، في حين أن الثابت من تقرير الفحص أن الشركة لم تقدم مستندات التكاليف.'],
          ),
        ],
      );
      final blocks = composeMemo(c, Phrases(null));
      final bytes = buildDocx(File(tplPath).readAsBytesSync(), c, blocks);
      final out = File('${Platform.environment['LA_OUT_DIR'] ?? Directory.systemTemp.path}/memo_${kind.name}.docx')
        ..writeAsBytesSync(bytes);
      final text = docxToText(out.readAsBytesSync());
      final xml = utf8.decode(ZipDecoder().decodeBytes(bytes).findFile('word/document.xml')!.content as List<int>);
      expect(xml, contains(Phrases(null).title(kind)));
      expect(text, contains('بإلغاء القرار المطعون فيه'));
      expect(text.contains('⟦'), isFalse);
      expect(text.contains('{'), isFalse, reason: 'رموز ناقصة: $text');
      if (kind == MemoKind.appeal) {
        expect(text, contains('السبب الأول'));
        expect(text, contains('الناحية الشكلي'));
        expect(text.contains('عدالة المحكمة'), isFalse);
      } else {
        expect(text, contains('الطعن على الحكم'));
        final letter = buildDocx(File(tplPath).readAsBytesSync(), c, composeLetter(c, Phrases(null)),
            extraTokens: {'⟦MEMO_TITLE⟧': Phrases(null).letterTitle, '⟦MEMO_TITLE_PLAIN⟧': Phrases(null).letterPlainTitle});
        File('${Platform.environment['LA_OUT_DIR'] ?? Directory.systemTemp.path}/letter.docx').writeAsBytesSync(letter);
        expect(docxToText(letter).contains('⟦'), isFalse);
      }
    });
  }

  test('حفظ المكتبة يحتفظ بالعبارات المعدلة', () {
    final dir = Directory.systemTemp.createTempSync('la_lib_');
    final st = Storage(dir)..ensure();
    st.saveLibrary([], phrases: {'factsHeading': 'الوقائع المعدلة'});
    st.saveLibrary([Defense(id: 'x', title: 'دفع')]);
    final j = jsonDecode(st.libraryJson.readAsStringSync());
    expect(j['phrases']['factsHeading'], 'الوقائع المعدلة');
    expect((j['defenses'] as List).length, 1);
  });

  test('المواعيد القريبة وميعاد الطعن', () {
    final now = DateTime(2026, 12, 17);
    final a = Lawsuit(id: 'a', nextSession: '22/12/2026', status: LawsuitStatus.inSessions);
    final b = Lawsuit(id: 'b', judgmentSession: '15/11/2026', status: LawsuitStatus.judged);
    final c = Lawsuit(id: 'c', nextSession: '01/06/2027', status: LawsuitStatus.inSessions);
    final d = Lawsuit(id: 'd', judgmentSession: '15/11/2026', status: LawsuitStatus.appealFiled);
    final items = agenda([a, b, c, d], now: now);
    expect(items.map((i) => i.lawsuit.id).toList(), ['a', 'b']);
    expect(formatDmy(appealDeadline(b)!), '14/01/2027');
    expect(items.first.daysLeft(now), 5);
  });

  test('خطاب طلب الطعن وفرع الهيئة', () {
    final c = CaseFile(
      id: 'x',
      kind: MemoKind.judgmentOpinion,
      caseNo: '1111',
      caseYear: '27',
      plaintiff: 'شركة النموذج',
      court: 'القضاء الإداري بالبحيرة',
      judgmentCircuit: 'الدائرة الأولى',
      judgmentSession: '15/11/2026',
      judgmentOperative: 'حكمت المحكمة بإلغاء القرار',
      sltBranch: 'دمنهور ثان',
    );
    final text = composeLetter(c, Phrases(null)).whereType<ParaBlock>().map((b) => b.text).join('\n');
    expect(text, contains('هيئة قضايا الدولة – فرع دمنهور ثان'));
    expect(text, contains('مذكرة بالرأي في الحكم'));
    expect(text.contains('{'), isFalse, reason: text);
    c.kind = MemoKind.appeal;
    final appeal = composeMemo(c, Phrases(null)).whereType<ParaBlock>().map((b) => b.text).join('\n');
    expect(appeal, contains('هيئة قضايا الدولة – فرع دمنهور ثان'));
  });

  test('ملف الدعوى: الحفظ والقراءة والحالة', () {
    final dir = Directory.systemTemp.createTempSync('la_ls_');
    final st = Storage(dir)..ensure();
    final l = Lawsuit(id: 'q1', caseNo: '5', caseYear: '27');
    l.moveTo(LawsuitStatus.judged, date: '15/11/2026');
    l.attachments.add(Attachment(file: 'الحكم.pdf', category: AttachmentCategory.judgment));
    l.sessions.add(SessionEntry(date: '01/10/2026', decision: 'حجز للحكم'));
    st.saveLawsuit(l);
    final back = st.listLawsuits().single;
    expect(back.status, LawsuitStatus.judged);
    expect(back.events.single.date, '15/11/2026');
    expect(back.attachments.single.category, AttachmentCategory.judgment);
    expect(back.sessions.single.decision, 'حجز للحكم');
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

const sampleJudgment = '''
باسم الشعب
مجلس الدولة
محكمة القضاء الإداري بالبحيرة
الدائرة الأولى ضرائب
بالجلسة العلنية المنعقدة يوم الأحد الموافق 15/11/2026
في الدعوى رقم 1111 لسنة 27 ق
المقامة من / شركة النموذج التجريبي للتجارة

المحكمة
بعد الاطلاع على الأوراق وسماع الإيضاحات وبعد المداولة.

وحيث إن المدعي يطلب الحكم بإلغاء قرار لجنة الطعن فيما تضمنه من إضافة إيرادات تقديرية عن سنة 2019 وما يترتب على ذلك من آثار.

وحيث إن الثابت من تقرير الخبير المودع أن الشركة قدمت دفاتر منتظمة تؤيد إقرارها وأن الإيرادات المضافة لا سند لها من الأوراق.

فلهذه الأسباب
حكمت المحكمة بقبول الدعوى شكلاً، وفي الموضوع بإلغاء القرار المطعون فيه فيما تضمنه من إضافة الإيرادات التقديرية، وألزمت جهة الإدارة المصروفات.
سكرتير المحكمة
''';

