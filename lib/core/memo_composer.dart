/// يرتب محتوى المذكرة في كتل (فقرات بأنواع نماذج القالب، وجداول) دون أي تنسيق:
/// التنسيق كله يأتي من القالب المعتمد.
library;

import 'arabic.dart';
import 'models.dart';

/// مقطع نصي؛ emphasis = تنسيق الإبراز في القالب (مثل «وهذا النعي مردود عليه»).
class Seg {
  const Seg(this.text, {this.emphasis = false});
  final String text;
  final bool emphasis;
}

sealed class Block {}

class ParaBlock extends Block {
  ParaBlock(this.proto, this.segs);
  final String proto;
  final List<Seg> segs;
  String get text => segs.map((s) => s.text).join();
}

class TableBlock extends Block {
  TableBlock(this.data);
  final TableData data;
}

/// العبارات الثابتة. تُقرأ من ملف المكتبة على الجهاز (phrases)، وما لم يوجد فيه يأخذ هذه القيم.
class Phrases {
  Phrases(Map<String, dynamic>? m) : _m = m ?? const {};
  final Map<String, dynamic> _m;

  String _s(String k, String d) => (_m[k] is String && (_m[k] as String).trim().isNotEmpty) ? _m[k] : d;
  List<String> _l(String k, List<String> d) => _m[k] is List ? List<String>.from(_m[k]) : d;

  String get factsHeading => _s('factsHeading', 'الوقائـــــع');
  String get formalHeading => _s('formalHeading', 'الناحية الشكليـــة');
  String get substantiveHeading => _s('substantiveHeading', 'الناحية الموضوعيـة');
  String get substantiveIntro =>
      _s('substantiveIntro', 'انحصرت أوجه اعتراضات ودفوع الطاعن كما وردت بعريضة الدعوى في الآتي :-');
  String get formalDefault => _s('formalDefault',
      'صدر قرار اللجنة بجلسة {تاريخ الجلسة} ، وحيث أنه غير معلوم لدينا يقيناً تاريخ علم الطاعن بالقرار وتاريخ إيداع عريضة الدعوى ، لذا نترك أمر البت في الناحية الشكلية لهيئتكم الموقرة .');
  String get factsOpening => _s('factsOpening',
      'بجلسة {تاريخ الجلسة} أصدرت لجنة الطعن الضريبي – {اللجنة} - قرارها في الطعن رقم ( {رقم الطعن} ) لسنة {سنة الطعن} على النحو التالي :-');
  String get factsClosing =>
      _s('factsClosing', 'وحيث أن ما انتهت إليه اللجنة في قرارها لم يلقَ قبولاً لدى الطاعن فأقام دعواه الماثلة .');
  String get factsReplyLine => _s('factsReplyLine', 'وسوف نقوم بالرد على كافة ما جاء بعريضة دعواه .');
  List<String> get closing => _l('closing', const [
        'ومن جماع ما تقدم يتضح أن كافة اعتراضات الطاعن جاءت في غير محلها وبلا أي سند من القانون والواقع.',
        'الأمر الذي يضحى معه قرار اللجنة المطعون فيه قائماً على سببه المبرر له.',
      ]);
  String get requestsIntro => _s('requestsIntro', 'وبناءً عليه : نلتمس من عدالة المحكمة الحكم بالآتي :-');
  List<String> get requests => _l('requests', const [
        'رفض الدعوى وتأييد قرار لجنة الطعن .',
        'إلزام الطاعن بالمصروفات ومقابل أتعاب المحاماة .',
      ]);
  String get pointConclusion => _s('pointConclusion',
      'وهدياً بما تقدم، يكون نعي الطاعن في هذا الشأن قد جاء مفتقراً إلى سنده الصحيح من الأوراق، الأمر الذي يتعين معه الالتفات عنه ورفضه، مع تأييد قرار لجنة الطعن فيما انتهى إليه في هذا الشأن .');

  // الرد على تقرير الخبير
  String get expertResultHeading => _s('expertResultHeading', 'النتيجة النهائية لتقرير الخبير المودع في الدعوى');
  String get expertResultIntro => _s('expertResultIntro',
      'تداول نظر الدعوى أمام المحكمة، وحكمت بندب مكتب خبراء وزارة العدل لفحص وتحقيق اعتراضات الطاعن، وقد أودع الخبير تقريره في الدعوى الماثلة وانتهى فيه إلى ما يلي :-');
  String get expertOpinionHeading => _s('expertOpinionHeading', 'رأي المركز في تقرير الخبير المودع في الدعوى');
  String get expertRequestsHeading => _s('expertRequestsHeading', 'الطلبات الختامية :-');
  List<String> get expertRequests => _l('expertRequests', const [
        '# أولاً – بصفة أصلية :',
        'رفض الدعوى وتأييد قرار لجنة الطعن .',
        '# ثانياً – واحتياطياً :',
        'إعادة الدعوى إلى مكتب خبراء وزارة العدل لإعادة بحثها من قبل لجنة خبراء أخرى .',
      ]);
}

/// يملأ رموز {..} بقيم الدعوى المعروفة.
String fillCase(String s, CaseFile c) => s
    .replaceAll('{تاريخ الجلسة}', c.sessionDate.isEmpty ? '{تاريخ الجلسة}' : c.sessionDate)
    .replaceAll('{اللجنة}', c.committeeName.isEmpty ? '{اللجنة}' : c.committeeName)
    .replaceAll('{رقم الطعن}', c.appealNo.isEmpty ? '{رقم الطعن}' : c.appealNo)
    .replaceAll('{سنة الطعن}', c.appealYear.isEmpty ? '{سنة الطعن}' : c.appealYear)
    .replaceAll('{الطاعن}', c.plaintiff.isEmpty ? '{الطاعن}' : c.plaintiff)
    .replaceAll('{السنوات}', c.years.isEmpty ? '{السنوات}' : c.years);

/// يحول «**نص**» إلى مقاطع إبراز، ويبرز تلقائياً مطلع الرد المعتاد.
List<Seg> parseSegs(String raw, {bool autoLead = false}) {
  final s = fixTanween(raw);
  if (!s.contains('**') && autoLead) {
    final m = RegExp(r'^(وهذا (?:النعي|الدفع|القول|الطلب) (?:مردود عليه|غير قائم على سند صحيح)|وهو (?:نعي|دفع|قول) (?:مردود|لا يقوم على أساس سليم))')
        .firstMatch(s);
    if (m != null) return [Seg(m.group(0)!, emphasis: true), Seg(s.substring(m.end))];
  }
  final out = <Seg>[];
  final parts = s.split('**');
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].isEmpty) continue;
    out.add(Seg(parts[i], emphasis: i.isOdd));
  }
  return out.isEmpty ? [const Seg('')] : out;
}

ParaBlock _p(String proto, String text, {bool autoLead = false}) => ParaBlock(proto, parseSegs(text, autoLead: autoLead));

List<String> _paras(List<String> xs) => xs.where((x) => x.trim().isNotEmpty).toList();

/// يبني كتل المذكرة وفق نوعها.
List<Block> composeMemo(CaseFile c, Phrases ph) =>
    c.kind == MemoKind.expertReply ? _expert(c, ph) : _petition(c, ph);

List<String> defaultFacts(CaseFile c, Phrases ph) => [fillCase(ph.factsOpening, c)];

List<String> defaultAfterTable(CaseFile c, Phrases ph) => [ph.factsClosing, ph.factsReplyLine];

List<Block> _petition(CaseFile c, Phrases ph) {
  final b = <Block>[];
  b.add(_p('SECTION', ph.factsHeading));
  final facts = _paras(c.facts).isEmpty ? defaultFacts(c, ph) : _paras(c.facts);
  for (final f in facts) {
    b.add(_p('BODY', fillCase(f, c)));
  }
  if (c.decisionTable != null && c.decisionTable!.rows.isNotEmpty) b.add(TableBlock(c.decisionTable!));
  final after = _paras(c.decisionAfterTable).isEmpty ? defaultAfterTable(c, ph) : _paras(c.decisionAfterTable);
  for (final f in after) {
    b.add(_p('BODY', fillCase(f, c)));
  }

  b.add(_p('SECTION', ph.formalHeading));
  b.add(_p('BODY', fillCase(c.formalSection.trim().isEmpty ? ph.formalDefault : c.formalSection, c)));

  b.add(_p('SECTION', ph.substantiveHeading));
  b.add(_p('INTRO', ph.substantiveIntro));
  for (var i = 0; i < c.points.length; i++) {
    final p = c.points[i];
    b.add(_p('DEF_HEADING', '${ordinalAr(i + 1)} : بشأن ${p.title}'));
    if (p.claim.trim().isNotEmpty) b.add(_p('CLAIM', fillCase(p.claim, c)));
    for (final r in _paras(p.response)) {
      b.add(_p('RESPONSE', fillCase(r, c), autoLead: true));
    }
    b.add(_p('CONCLUSION', fillCase(p.conclusion.trim().isEmpty ? ph.pointConclusion : p.conclusion, c)));
    if (i < c.points.length - 1) b.add(ParaBlock('BLANK', const [Seg('')]));
  }

  final closing = _paras(c.closing).isEmpty ? ph.closing : _paras(c.closing);
  for (final s in closing) {
    b.add(_p('CLOSING', fillCase(s, c)));
  }
  b.add(_p('REQ_INTRO', ph.requestsIntro));
  final reqs = _paras(c.requests).isEmpty ? ph.requests : _paras(c.requests);
  for (final r in reqs) {
    b.add(_p('REQ', r.startsWith('#') ? r.substring(1).trim() : r));
  }
  return b;
}

List<Block> _expert(CaseFile c, Phrases ph) {
  final b = <Block>[];
  b.add(_p('SECTION', ph.factsHeading));
  for (final f in _paras(c.facts)) {
    b.add(_p('BODY', fillCase(f, c)));
  }
  if (c.decisionTable != null && c.decisionTable!.rows.isNotEmpty) b.add(TableBlock(c.decisionTable!));
  for (final f in _paras(c.decisionAfterTable)) {
    b.add(_p('BODY', fillCase(f, c)));
  }

  b.add(_p('SUBSECTION', ph.expertResultHeading));
  b.add(_p('BODY', ph.expertResultIntro));
  if (c.expertResult.trim().isNotEmpty) b.add(_p('QUOTE', '" ${c.expertResult.trim()} "'));

  b.add(_p('SUBSECTION', ph.expertOpinionHeading));
  for (var i = 0; i < c.points.length; i++) {
    final p = c.points[i];
    b.add(_p('DEF_HEADING', '${ordinalAr(i + 1)} : ${p.title}'));
    if (p.claim.trim().isNotEmpty) b.add(_p('RESPONSE', fillCase(p.claim, c)));
    for (final r in _paras(p.response)) {
      b.add(_p('RESPONSE', fillCase(r, c), autoLead: true));
    }
    if (p.conclusion.trim().isNotEmpty) b.add(_p('RESPONSE', fillCase(p.conclusion, c)));
  }

  for (final s in _paras(c.closing)) {
    b.add(_p('CLOSING', fillCase(s, c)));
  }
  b.add(_p('REQ_SECTION', ph.expertRequestsHeading));
  b.add(_p('REQ_INTRO', ph.requestsIntro));
  final reqs = _paras(c.requests).isEmpty ? ph.expertRequests : _paras(c.requests);
  for (final r in reqs) {
    if (r.startsWith('#')) {
      b.add(_p('REQ_GROUP', r.substring(1).trim()));
    } else {
      b.add(_p('REQ', r));
    }
  }
  return b;
}

/// فحص آلي قبل الإخراج: رموز ناقصة، وتنوين خاطئ، ونقاط بلا رد.
List<String> checkMemo(CaseFile c, List<Block> blocks) {
  final issues = <String>[];
  final all = blocks.whereType<ParaBlock>().map((p) => p.text).join('\n');
  final missing = RegExp(r'\{[^}]{1,20}\}').allMatches(all).map((m) => m.group(0)!).toSet();
  if (missing.isNotEmpty) issues.add('بيانات ناقصة في النص: ${missing.join('، ')}');
  if (all.contains('ًا')) issues.add('يوجد تنوين فتح قبل الألف (ًا)؛ يُصحَّح تلقائياً إلى (اً).');
  for (var i = 0; i < c.points.length; i++) {
    if (_paras(c.points[i].response).isEmpty) issues.add('الوجه ${ordinalAr(i + 1)} بلا رد.');
  }
  if (c.points.isEmpty) issues.add('لم تُضف أوجه نعي بعد.');
  for (final f in [c.caseNo, c.caseYear, c.plaintiff]) {
    if (f.trim().isEmpty) {
      issues.add('بيانات الدعوى الأساسية ناقصة (الرقم أو السنة أو اسم الطاعن).');
      break;
    }
  }
  return issues;
}
