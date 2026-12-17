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

  /// القيم المعدّلة من المستخدم (المحفوظة في ملف المكتبة).
  Map<String, dynamic> get overrides => Map.of(_m);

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

  // عناوين المذكرات (العنوان المزخرف في صدر المذكرة، والعادي في ترويسة الصفحات التالية)
  String title(MemoKind k) => _s('title_${k.name}', switch (k) {
        MemoKind.petitionReply => 'مذكـــــرة بدفــــاع',
        MemoKind.expertReply => 'مذكـــــرة بالرد على تقرير الخبير المودع في الدعوى',
        MemoKind.judgmentOpinion => 'مذكـــــرة بالرأي في الحكم الصادر في الدعوى',
        MemoKind.appeal => 'مذكـــــرة بالطعن على الحكم الصادر في الدعوى',
      });
  String plainTitle(MemoKind k) => _s('plainTitle_${k.name}', switch (k) {
        MemoKind.petitionReply => 'مذكرة بدفاع',
        MemoKind.expertReply => 'مذكرة بالرد على تقرير الخبير',
        MemoKind.judgmentOpinion => 'مذكرة بالرأي في الحكم الصادر',
        MemoKind.appeal => 'مذكرة بالطعن على الحكم الصادر',
      });

  // الرأي في الحكم والطعن
  String get judgmentDataHeading => _s('judgmentDataHeading', 'بيانات الحكم');
  String get judgmentDataLine => _s('judgmentDataLine',
      'بجلسة {جلسة الحكم} أصدرت محكمة {محكمة الحكم} – {الدائرة} - حكمها في الدعوى رقم {رقم الدعوى} لسنة {سنة الدعوى} ق ، وجرى منطوقه على النحو الآتي :-');
  String get judgmentReasonsHeading => _s('judgmentReasonsHeading', 'أسباب الحكم');
  String get judgmentReasonsIntro =>
      _s('judgmentReasonsIntro', 'وأقامت المحكمة قضاءها على سند من الأسباب الآتية :-');
  String get judgmentOpinionHeading => _s('judgmentOpinionHeading', 'رأي المركز في الحكم والتعقيب عليه');
  String get judgmentOpinionIntro => _s('judgmentOpinionIntro',
      'وحيث إن الحكم المشار إليه قد خالف القانون وأخطأ في تطبيقه وتأويله ، وذلك على النحو الآتي :-');
  List<String> get judgmentOpinionClosing => _l('judgmentOpinionClosing', const [
        'ومن جماع ما تقدم يتضح أن الحكم المشار إليه قد جاء مخالفاً للقانون ومخطئاً في تطبيقه وتأويله ، الأمر الذي يتعين معه الطعن عليه .',
      ]);
  String get judgmentOpinionRequestsHeading => _s('judgmentOpinionRequestsHeading', 'الرأي :-');
  String get judgmentOpinionRequestsIntro => _s('judgmentOpinionRequestsIntro', 'لذا نرى :-');
  List<String> get judgmentOpinionRequests => _l('judgmentOpinionRequests', const [
        'الطعن على الحكم الصادر في الدعوى المشار إليها خلال الميعاد القانوني .',
        'طلب وقف تنفيذ الحكم بصفة مستعجلة لحين الفصل في موضوع الطعن .',
      ]);

  String get appealGroundsHeading => _s('appealGroundsHeading', 'الناحية الموضوعيـة');
  String get appealFormalDefault => _s('appealFormalDefault',
      'صدر الحكم المطعون فيه بجلسة {جلسة الحكم} ، والطعن مقام في الميعاد المقرر قانوناً ومستوفٍ لأوضاعه الشكلية المقررة ، ومن ثم يكون مقبولاً شكلاً .');
  String get appealFactsLead => _s('appealFactsLead',
      'أقام المطعون ضده الدعوى رقم {رقم الدعوى} لسنة {سنة الدعوى} ق أمام محكمة {محكمة الحكم} طعناً على قرار لجنة الطعن الضريبي – {اللجنة} - في الطعن رقم ( {رقم الطعن} ) لسنة {سنة الطعن} .');
  String get appealGroundsIntro => _s('appealGroundsIntro',
      'يُنعى على الحكم المطعون فيه مخالفة القانون والخطأ في تطبيقه وتأويله ، والفساد في الاستدلال ، والقصور في التسبيب ، وذلك على النحو الآتي :-');
  String get appealGroundPrefix => _s('appealGroundPrefix', 'السبب');
  List<String> get appealClosing => _l('appealClosing', const [
        'ومن جماع ما تقدم يتضح أن الحكم المطعون فيه قد جاء مخالفاً للقانون ومخطئاً في تطبيقه وتأويله ، مما يتعين معه القضاء بإلغائه .',
      ]);
  String get appealRequestsHeading => _s('appealRequestsHeading', 'الطلبــــات');
  String get appealRequestsIntro =>
      _s('appealRequestsIntro', 'لذلك : نلتمس من هيئة قضايا الدولة – فرع {فرع الهيئة} إقامة الطعن على الحكم المشار إليه ، وطلب الحكم بالآتي :-');
  List<String> get appealRequests => _l('appealRequests', const [
        '# أولاً : بصفة مستعجلة :',
        'وقف تنفيذ الحكم المطعون فيه لحين الفصل في موضوع الطعن .',
        '# ثانياً : في الموضوع :',
        'قبول الطعن شكلاً .',
        'وفي الموضوع بإلغاء الحكم المطعون فيه ، والقضاء مجدداً برفض الدعوى وتأييد قرار لجنة الطعن .',
        'إلزام المطعون ضده المصروفات ومقابل أتعاب المحاماة عن درجتي التقاضي .',
      ]);

  // خطاب طلب الطعن (يُرفق به مذكرة الرأي في الحكم)
  String get letterTitle => _s('letterTitle', 'خطـــاب بطلب الطعن على الحكم');
  String get letterPlainTitle => _s('letterPlainTitle', 'خطاب بطلب الطعن على الحكم');
  String get letterAddressee =>
      _s('letterAddressee', 'السيد الأستاذ المستشار / رئيس هيئة قضايا الدولة – فرع {فرع الهيئة}');
  String get letterGreeting => _s('letterGreeting', 'تحية طيبة وبعد ،،،');
  String get letterBody => _s('letterBody',
      'نتشرف بأن نرسل لسيادتكم طيه مذكرة بالرأي في الحكم الصادر بجلسة {جلسة الحكم} من محكمة {محكمة الحكم} – {الدائرة} - في الدعوى رقم {رقم الدعوى} لسنة {سنة الدعوى} ق المقامة من / {الطاعن} ضد مصلحة الضرائب ، والذي جرى منطوقه على النحو الآتي :-');
  String get letterRequest => _s('letterRequest',
      'وحيث إن الحكم المشار إليه قد جاء مخالفاً للقانون ومخطئاً في تطبيقه وتأويله على النحو المبين تفصيلاً بالمذكرة المرفقة ، لذا نرجو التكرم بالنظر في إقامة الطعن عليه في الميعاد القانوني ، مع طلب وقف تنفيذه بصفة مستعجلة .');
  List<String> get letterAttachments => _l('letterAttachments', const [
        'مذكرة بالرأي في الحكم .',
        'صورة من الحكم .',
      ]);
  String get letterClosing => _s('letterClosing', 'وتفضلوا بقبول فائق الاحترام ،،،');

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
    .replaceAll('{السنوات}', c.years.isEmpty ? '{السنوات}' : c.years)
    .replaceAll('{رقم الدعوى}', c.caseNo.isEmpty ? '{رقم الدعوى}' : c.caseNo)
    .replaceAll('{سنة الدعوى}', c.caseYear.isEmpty ? '{سنة الدعوى}' : c.caseYear)
    .replaceAll('{جلسة الحكم}', c.judgmentSession.isEmpty ? '{جلسة الحكم}' : c.judgmentSession)
    .replaceAll('{محكمة الحكم}', (c.judgmentCourt.isEmpty ? c.court : c.judgmentCourt).isEmpty
        ? '{محكمة الحكم}'
        : (c.judgmentCourt.isEmpty ? c.court : c.judgmentCourt))
    .replaceAll('{الدائرة}', c.judgmentCircuit.isEmpty ? '{الدائرة}' : c.judgmentCircuit)
    .replaceAll('{فرع الهيئة}', c.sltBranch.isEmpty ? '{فرع الهيئة}' : c.sltBranch);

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
List<Block> composeMemo(CaseFile c, Phrases ph) => switch (c.kind) {
      MemoKind.petitionReply => _petition(c, ph),
      MemoKind.expertReply => _expert(c, ph),
      MemoKind.judgmentOpinion => _judgment(c, ph, appeal: false),
      MemoKind.appeal => _appeal(c, ph),
    };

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
  b.add(_p('REQ_INTRO', fillCase(ph.requestsIntro, c)));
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
  b.add(_p('REQ_INTRO', fillCase(ph.requestsIntro, c)));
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

void _addRequests(List<Block> b, List<String> reqs) {
  for (final r in reqs) {
    if (r.startsWith('#')) {
      b.add(_p('REQ_GROUP', r.substring(1).trim()));
    } else {
      b.add(_p('REQ', r));
    }
  }
}

/// الرأي في الحكم والطعن عليه: هيكل الرد على تقرير الخبير مع بيانات الحكم ومنطوقه وأسبابه ثم التعقيب.
List<Block> _judgment(CaseFile c, Phrases ph, {bool appeal = false}) {
  final b = <Block>[];
  b.add(_p('SECTION', ph.factsHeading));
  for (final f in _paras(c.facts)) {
    b.add(_p('BODY', fillCase(f, c)));
  }
  if (c.decisionTable != null && c.decisionTable!.rows.isNotEmpty) b.add(TableBlock(c.decisionTable!));
  for (final f in _paras(c.decisionAfterTable)) {
    b.add(_p('BODY', fillCase(f, c)));
  }

  b.add(_p('SUBSECTION', ph.judgmentDataHeading));
  b.add(_p('BODY', fillCase(ph.judgmentDataLine, c)));
  if (c.judgmentOperative.trim().isNotEmpty) b.add(_p('QUOTE', '" ${c.judgmentOperative.trim()} "'));
  final reasons = _paras(c.judgmentReasons);
  if (reasons.isNotEmpty) {
    b.add(_p('SUBSECTION', ph.judgmentReasonsHeading));
    b.add(_p('BODY', ph.judgmentReasonsIntro));
    for (final r in reasons) {
      b.add(_p('BULLET', fillCase(r, c)));
    }
  }

  b.add(_p('SUBSECTION', appeal ? ph.appealGroundsHeading : ph.judgmentOpinionHeading));
  b.add(_p('BODY', appeal ? ph.appealGroundsIntro : ph.judgmentOpinionIntro));
  for (var i = 0; i < c.points.length; i++) {
    final p = c.points[i];
    final head = appeal
        ? '${ph.appealGroundPrefix} ${_ordinalFem(i + 1)} : ${p.title}'
        : '${ordinalAr(i + 1)} : ${p.title}';
    b.add(_p('DEF_HEADING', head));
    if (p.claim.trim().isNotEmpty) b.add(_p('RESPONSE', fillCase(p.claim, c)));
    for (final r in _paras(p.response)) {
      b.add(_p('RESPONSE', fillCase(r, c), autoLead: true));
    }
    if (p.conclusion.trim().isNotEmpty) b.add(_p('RESPONSE', fillCase(p.conclusion, c)));
  }

  final closing = _paras(c.closing).isEmpty ? (appeal ? ph.appealClosing : ph.judgmentOpinionClosing) : _paras(c.closing);
  for (final s in closing) {
    b.add(_p('CLOSING', fillCase(s, c)));
  }
  b.add(_p('REQ_SECTION', appeal ? ph.appealRequestsHeading : ph.judgmentOpinionRequestsHeading));
  b.add(_p('REQ_INTRO', fillCase(appeal ? ph.appealRequestsIntro : ph.judgmentOpinionRequestsIntro, c)));
  _addRequests(b, _paras(c.requests).isEmpty ? (appeal ? ph.appealRequests : ph.judgmentOpinionRequests) : _paras(c.requests));
  return b;
}

/// مذكرة بالطعن على الحكم: الوقائع، الناحية الشكلية، الناحية الموضوعية (أسباب الطعن)، الطلبات.
List<Block> _appeal(CaseFile c, Phrases ph) {
  final b = <Block>[];
  b.add(_p('SECTION', ph.factsHeading));
  final facts = _paras(c.facts).isEmpty ? [ph.appealFactsLead] : _paras(c.facts);
  for (final f in facts) {
    b.add(_p('BODY', fillCase(f, c)));
  }
  if (c.decisionTable != null && c.decisionTable!.rows.isNotEmpty) b.add(TableBlock(c.decisionTable!));
  for (final f in _paras(c.decisionAfterTable)) {
    b.add(_p('BODY', fillCase(f, c)));
  }
  b.add(_p('BODY', fillCase(ph.judgmentDataLine, c)));
  if (c.judgmentOperative.trim().isNotEmpty) b.add(_p('QUOTE', '" ${c.judgmentOperative.trim()} "'));
  final reasons = _paras(c.judgmentReasons);
  if (reasons.isNotEmpty) {
    b.add(_p('BODY', ph.judgmentReasonsIntro));
    for (final r in reasons) {
      b.add(_p('BULLET', fillCase(r, c)));
    }
  }

  b.add(_p('SECTION', ph.formalHeading));
  b.add(_p('BODY', fillCase(c.formalSection.trim().isEmpty ? ph.appealFormalDefault : c.formalSection, c)));

  b.add(_p('SECTION', ph.appealGroundsHeading));
  b.add(_p('BODY', ph.appealGroundsIntro));
  for (var i = 0; i < c.points.length; i++) {
    final p = c.points[i];
    b.add(_p('DEF_HEADING', '${ph.appealGroundPrefix} ${_ordinalFem(i + 1)} : ${p.title}'));
    if (p.claim.trim().isNotEmpty) b.add(_p('RESPONSE', fillCase(p.claim, c)));
    for (final r in _paras(p.response)) {
      b.add(_p('RESPONSE', fillCase(r, c), autoLead: true));
    }
    if (p.conclusion.trim().isNotEmpty) b.add(_p('RESPONSE', fillCase(p.conclusion, c)));
  }

  for (final s in _paras(c.closing).isEmpty ? ph.appealClosing : _paras(c.closing)) {
    b.add(_p('CLOSING', fillCase(s, c)));
  }
  b.add(_p('REQ_SECTION', ph.appealRequestsHeading));
  b.add(_p('REQ_INTRO', fillCase(ph.appealRequestsIntro, c)));
  _addRequests(b, _paras(c.requests).isEmpty ? ph.appealRequests : _paras(c.requests));
  return b;
}

/// خطاب طلب الطعن: مختصر، ويُحال فيه إلى مذكرة الرأي المرفقة.
List<Block> composeLetter(CaseFile c, Phrases ph) {
  final b = <Block>[];
  b.add(_p('SUBSECTION', fillCase(ph.letterAddressee, c)));
  b.add(_p('BODY', ph.letterGreeting));
  b.add(_p('BODY', fillCase(ph.letterBody, c)));
  if (c.judgmentOperative.trim().isNotEmpty) b.add(_p('QUOTE', '" ${c.judgmentOperative.trim()} "'));
  b.add(_p('BODY', fillCase(ph.letterRequest, c)));
  b.add(_p('REQ_GROUP', 'المرفقات :'));
  for (final a in ph.letterAttachments) {
    b.add(_p('BULLET', fillCase(a, c)));
  }
  b.add(_p('CLOSING', ph.letterClosing));
  return b;
}

/// «الأول، الثاني …» لأسباب الطعن.
String _ordinalFem(int n) {
  const w = ['الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس', 'السابع', 'الثامن', 'التاسع', 'العاشر',
    'الحادي عشر', 'الثاني عشر', 'الثالث عشر', 'الرابع عشر', 'الخامس عشر'];
  return n >= 1 && n <= w.length ? w[n - 1] : '$n';
}

/// فحص آلي قبل الإخراج: رموز ناقصة، وتنوين خاطئ، ونقاط بلا رد.
List<String> checkMemo(CaseFile c, List<Block> blocks) {
  final issues = <String>[];
  final all = blocks.whereType<ParaBlock>().map((p) => p.text).join('\n');
  final missing = RegExp(r'\{[^}]{1,20}\}').allMatches(all).map((m) => m.group(0)!).toSet();
  if (missing.isNotEmpty) issues.add('بيانات ناقصة في النص: ${missing.join('، ')}');
  if (all.contains('ًا')) issues.add('يوجد تنوين فتح قبل الألف (ًا)؛ يُصحَّح تلقائياً إلى (اً).');
  final unit = c.kind == MemoKind.appeal ? 'السبب' : 'الوجه';
  for (var i = 0; i < c.points.length; i++) {
    if (_paras(c.points[i].response).isEmpty) issues.add('$unit ${ordinalAr(i + 1)} بلا ${c.kind.isJudgment ? 'تعقيب' : 'رد'}.');
  }
  if (c.points.isEmpty) issues.add(c.kind == MemoKind.appeal ? 'لم تُضف أسباب الطعن بعد.' : 'لم تُضف أوجه بعد.');
  if (c.kind.isJudgment && c.judgmentOperative.trim().isEmpty) issues.add('منطوق الحكم غير مدخل.');
  if (c.kind.isJudgment && c.judgmentSession.trim().isEmpty) issues.add('تاريخ جلسة الحكم غير مدخل.');
  if (c.kind == MemoKind.appeal && c.sltBranch.trim().isEmpty) issues.add('فرع هيئة قضايا الدولة غير محدد.');
  for (final f in [c.caseNo, c.caseYear, c.plaintiff]) {
    if (f.trim().isEmpty) {
      issues.add('بيانات الدعوى الأساسية ناقصة (الرقم أو السنة أو اسم الطاعن).');
      break;
    }
  }
  return issues;
}
