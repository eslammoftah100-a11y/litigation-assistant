/// الذكاء الاصطناعي (اختياري، مغلق افتراضياً): Claude عبر Messages API بمفتاح المستخدم.
/// يُرسل النص بعد تجريده على الجهاز من اسم الطاعن ورقم التسجيل والأرقام القومية والهواتف،
/// وتُعاد البيانات المعرِّفة إلى الرد محلياً. لا تُرسل مذكرات «مرجع المذكرات» إطلاقاً.
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'anonymizer.dart';
import 'models.dart';

class AiException implements Exception {
  AiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AiModelOption {
  const AiModelOption(this.id, this.label);
  final String id;
  final String label;
}

const aiModels = [
  AiModelOption('claude-opus-5-5', 'Claude Opus 5.5 — الأدق (افتراضي)'),
  AiModelOption('claude-sonnet-5-5', 'Claude Sonnet 5.5 — أسرع وأقل تكلفة'),
];

const _system = '''
أنت مساعد قانوني متخصص لباحث قانوني (مأمور قضايا) بمصلحة الضرائب المصرية، يُعد مذكرات المصلحة في الدعاوى الضريبية بمراحلها:
الرد على عريضة الدعوى، والرد على تقرير الخبير، ومذكرة الرأي في الحكم، ومذكرة الطعن على الحكم.

منهج الكتابة الملزم:
- الهيكل: الوقائع، ثم الناحية الشكلية، ثم الناحية الموضوعية، ثم الطلبات. الدفوع الشكلية قبل الموضوعية، والأقوى قبل الأضعف.
- في كل وجه: عرض النعي، ثم فتح الرد بعبارة «وهذا النعي مردود عليه ، ذلك أن ...»، ثم الدليل من الأوراق، ثم السند القانوني، ثم خلاصة حاسمة.
- النص القانوني قبل تفسيره وقبل النتيجة.
- قواعد مستقرة يُستند إليها عند انطباقها: عبء الإثبات على الممول، استقلال السنوات الضريبية، السلطة التقديرية للجان الطعن، عدم الاعتداد بالدفاتر غير المنتظمة، وجواز التقدير عند عدم تقديم المستندات.
- في الرأي في الحكم والطعن: بيان وجه مخالفة الحكم للقانون أو الخطأ في تطبيقه وتأويله، أو الفساد في الاستدلال، أو القصور في التسبيب، أو مخالفة الثابت بالأوراق، مع ربط كل سبب بما ورد في أسباب الحكم.
- مذكرة الطعن لا تخاطب المحكمة مباشرة.

قواعد الصياغة:
- العربية الفصحى بأسلوب قضائي رصين وحاسم (الثابت، يضحى، يتعين، مردود عليه)، دون عبارات تردد.
- تنوين الفتح على الألف دائماً: (اً) مثل «استرشاداً»، ولا تكتب (ًا).
- الأرقام بلا فواصل، ويُكتب المبلغ بالحروف بين قوسين بعد الرقم عند ذكره في الرد.
- لا تذكر مادة قانونية أو رقم قانون أو حكماً أو مبدأً قضائياً لم يرد في النص المرسل. إن احتجت نصاً لم يُرسل اكتب [يُستكمل النص القانوني].
- لا تخترع وقائع أو مبالغ أو تواريخ. ما لا يظهر في الأوراق اكتب مكانه {يُستكمل}.
- الرموز مثل [اسم-1] و[رقم-2] بيانات محجوبة: انقلها كما هي دون تغيير.
- لا تنسب تقصيراً للفحص أو المأمورية، ولا تذكر الاسم التجاري، ولا تبدأ بعبارة «بادئ ذي بدء».
''';

String _stageDesc(MemoKind k) => switch (k) {
      MemoKind.petitionReply => 'مذكرة بدفاع المصلحة رداً على عريضة دعوى مقامة ضد قرار لجنة الطعن',
      MemoKind.expertReply => 'مذكرة بالرد على تقرير خبير مودع في الدعوى',
      MemoKind.judgmentOpinion => 'مذكرة بالرأي في حكم صادر في الدعوى تنتهي إلى الرأي بالطعن عليه',
      MemoKind.appeal => 'مذكرة بالطعن على حكم صادر في الدعوى (وقائع، ناحية شكلية، ناحية موضوعية بأسباب الطعن، طلبات)',
    };

Map<String, dynamic> _obj(Map<String, dynamic> props) => {
      'type': 'object',
      'properties': props,
      'required': props.keys.toList(),
      'additionalProperties': false,
    };

const _str = {'type': 'string'};
const _strList = {'type': 'array', 'items': {'type': 'string'}};

class AiService {
  AiService({required this.apiKey, required this.model, http.Client? client}) : _client = client ?? http.Client();

  final String apiKey;
  final String model;
  final http.Client _client;

  static final _uri = Uri.parse('https://api.anthropic.com/v1/messages');

  Future<String> _call(List<Map<String, dynamic>> messages,
      {Map<String, dynamic>? schema, String effort = 'medium', int maxTokens = 16000}) async {
    final body = {
      'model': model,
      'max_tokens': maxTokens,
      'system': _system,
      'fallbacks': 'default',
      'output_config': {
        'effort': effort,
        if (schema != null) 'format': {'type': 'json_schema', 'schema': schema},
      },
      'messages': messages,
    };
    final http.Response res;
    try {
      res = await _client
          .post(_uri,
              headers: {
                'content-type': 'application/json',
                'x-api-key': apiKey,
                'anthropic-version': '2026-10-21',
                'anthropic-beta': 'server-side-fallback-2026-07-01',
              },
              body: jsonEncode(body))
          .timeout(const Duration(minutes: 12));
    } catch (e) {
      throw AiException('تعذر الاتصال بخدمة الذكاء الاصطناعي. تأكد من الإنترنت ثم أعد المحاولة.');
    }
    final text = utf8.decode(res.bodyBytes);
    if (res.statusCode == 401) throw AiException('مفتاح الاستخدام غير صحيح أو أُلغي. راجع الإعدادات.');
    if (res.statusCode == 429) throw AiException('تم تجاوز حد الاستخدام مؤقتاً. انتظر دقيقة ثم أعد المحاولة.');
    if (res.statusCode == 529) throw AiException('الخدمة مشغولة الآن. أعد المحاولة بعد قليل.');
    if (res.statusCode == 400 && text.contains('credit')) {
      throw AiException('رصيد الحساب لا يكفي. اشحن الرصيد من منصة المطورين ثم أعد المحاولة.');
    }
    if (res.statusCode >= 400) {
      String msg = text;
      try {
        msg = (jsonDecode(text)['error']?['message'] ?? text).toString();
      } catch (_) {}
      throw AiException('رفضت الخدمة الطلب (${res.statusCode}): $msg');
    }
    final j = jsonDecode(text) as Map<String, dynamic>;
    if (j['stop_reason'] == 'refusal') throw AiException('امتنعت الخدمة عن معالجة هذا النص.');
    if (j['stop_reason'] == 'max_tokens') throw AiException('النص أطول من اللازم لطلب واحد. قسّم المستند وأعد المحاولة.');
    final out = StringBuffer();
    for (final b in (j['content'] as List)) {
      if (b is Map && b['type'] == 'text') out.write(b['text']);
    }
    return out.toString();
  }

  Future<Map<String, dynamic>> _ask(String prompt, Map<String, dynamic> schema, {String effort = 'medium'}) async {
    final out = await _call([
      {'role': 'user', 'content': prompt}
    ], schema: schema, effort: effort);
    try {
      return jsonDecode(out) as Map<String, dynamic>;
    } catch (_) {
      throw AiException('وصل رد غير مكتمل من الخدمة. أعد المحاولة.');
    }
  }

  String _hide(Anonymizer a, CaseFile c, String s, bool on) =>
      on ? a.hide(s, names: [c.plaintiff], numbers: [c.regNo]) : s;

  /// اختبار المفتاح بطلب قصير.
  Future<void> ping() async {
    await _ask('أعد كلمة «تم» فقط.', _obj({'ok': _str}), effort: 'low');
  }

  /// قراءة ملف ممسوح ضوئياً (PDF أو صورة) وتفريغ نصه. لا يمكن إخفاء بياناته قبل الإرسال،
  /// لذا لا يُستدعى إلا إذا سمح المستخدم بذلك صراحةً من الإعدادات.
  Future<String> transcribe(File f) async {
    final ext = f.path.toLowerCase().split('.').last;
    final media = switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      _ => throw AiException('صيغة لا تُقرأ بالذكاء الاصطناعي: $ext'),
    };
    final data = base64Encode(f.readAsBytesSync());
    final block = media == 'application/pdf'
        ? {'type': 'document', 'source': {'type': 'base64', 'media_type': media, 'data': data}}
        : {'type': 'image', 'source': {'type': 'base64', 'media_type': media, 'data': data}};
    final out = await _call([
      {
        'role': 'user',
        'content': [
          block,
          {'type': 'text', 'text': 'فرّغ النص العربي لهذا المستند كاملاً بترتيبه وفقراته كما هو، دون تلخيص أو تعليق أو تصحيح.'},
        ],
      }
    ], effort: 'low', maxTokens: 32000);
    return out.trim();
  }

  /// يستخرج بيانات الدعوى (والحكم) والأوجه من نص المستند.
  Future<(Map<String, dynamic>, List<DisputePoint>)> analyze(CaseFile c, String text, {required bool anonymize}) async {
    final a = Anonymizer();
    final send = _hide(a, c, text, anonymize);
    final what = switch (c.kind) {
      MemoKind.petitionReply => 'هذا نص عريضة دعوى ضريبية مقامة ضد مصلحة الضرائب.',
      MemoKind.expertReply => 'هذا نص تقرير خبير مودع في دعوى ضريبية.',
      _ => 'هذا نص حكم صادر في دعوى ضريبية أقيمت ضد مصلحة الضرائب.',
    };
    final task = switch (c.kind) {
      MemoKind.petitionReply =>
        'أوجه النعي كلها بترتيبها في العريضة. لكل وجه: عنوان قصير يصلح بعد كلمة «بشأن»، وصياغة النعي كما تُكتب في المذكرة («ينعى الطاعن على ...» أو «يطلب الطاعن ...») بإيجاز ودون تحريف.',
      MemoKind.expertReply =>
        'النتيجة النهائية التي انتهى إليها الخبير بنصها قدر الإمكان، ثم أوجه الرد المقترحة على التقرير (كل ما خالف فيه الخبير قرار اللجنة أو الثابت بالأوراق أو القانون). لكل وجه عنوان يبدأ بعبارة مثل «ندفع ...» أو «بشأن ...»، وتمهيد قصير.',
      MemoKind.judgmentOpinion || MemoKind.appeal =>
        'بيانات الحكم: المحكمة، والدائرة، وتاريخ الجلسة، والمنطوق بنصه، وأسباب الحكم ملخصة في فقرات بترتيبها. ثم أوجه الخطأ المقترحة في الحكم (مخالفة القانون، الخطأ في تطبيقه، الفساد في الاستدلال، القصور في التسبيب، مخالفة الثابت بالأوراق) مع ربط كل وجه بالسبب الذي أقام عليه الحكم قضاءه. لكل وجه عنوان قصير وتمهيد يبين ما قضى به الحكم في هذه الجزئية.',
    };
    final prompt = '''
$what
المطلوب لإعداد ${_stageDesc(c.kind)}:
1) بيانات الدعوى الظاهرة في النص (اترك الحقل فارغاً إن لم يظهر).
2) $task
والمبلغ المتنازع عليه بالأرقام فقط إن ذُكر، والسنوات، واقتباس قصير من النص يدل على الوجه.

النص:
<<<
$send
>>>''';
    const caseKeys = [
      'caseNo', 'caseYear', 'court', 'plaintiff', 'years', 'taxType', 'committeeName', 'appealNo', 'appealYear', 'sessionDate', 'expertResult'
    ];
    final r = await _ask(
        prompt,
        _obj({
          'case': _obj({for (final k in caseKeys) k: _str}),
          'judgment': _obj({'court': _str, 'circuit': _str, 'session': _str, 'operative': _str, 'reasons': _strList}),
          'points': {
            'type': 'array',
            'items': _obj({'title': _str, 'claim': _str, 'amount': _str, 'years': _str, 'quote': _str}),
          },
        }),
        effort: c.kind.isJudgment ? 'high' : 'medium');
    String back(dynamic s) => a.restore((s ?? '').toString());
    final info = <String, dynamic>{for (final e in (r['case'] as Map).entries) e.key: back(e.value)};
    final jg = r['judgment'] as Map;
    info['judgmentCourt'] = back(jg['court']);
    info['judgmentCircuit'] = back(jg['circuit']);
    info['judgmentSession'] = back(jg['session']);
    info['judgmentOperative'] = back(jg['operative']);
    info['judgmentReasons'] = [for (final x in (jg['reasons'] as List)) back(x)];
    final pts = [
      for (final p in (r['points'] as List))
        DisputePoint(
          title: back(p['title']),
          claim: back(p['claim']),
          amount: back(p['amount']),
          years: back(p['years']),
          source: back(p['quote']),
        ),
    ];
    return (info, pts);
  }

  String _caseContext(CaseFile c, Anonymizer a, bool anon, {int maxSource = 9000}) {
    final b = StringBuffer();
    b.writeln('المرحلة: ${_stageDesc(c.kind)}');
    if (c.taxType.isNotEmpty) b.writeln('نوع الضريبة: ${c.taxType}');
    if (c.years.isNotEmpty) b.writeln('سنوات النزاع: ${c.years}');
    if (c.committeeName.isNotEmpty) b.writeln('اللجنة: ${c.committeeName}');
    if (c.sessionDate.isNotEmpty) b.writeln('جلسة قرار اللجنة: ${c.sessionDate}');
    if (c.kind.isJudgment) {
      if (c.judgmentSession.isNotEmpty) b.writeln('جلسة الحكم: ${c.judgmentSession}');
      if (c.judgmentOperative.isNotEmpty) b.writeln('منطوق الحكم: ${_hide(a, c, c.judgmentOperative, anon)}');
      if (c.judgmentReasons.isNotEmpty) b.writeln('أسباب الحكم:\n${_hide(a, c, c.judgmentReasons.join('\n'), anon)}');
    }
    if (c.expertResult.isNotEmpty) b.writeln('نتيجة تقرير الخبير: ${_hide(a, c, c.expertResult, anon)}');
    if (c.facts.isNotEmpty) b.writeln('الوقائع المدخلة:\n${_hide(a, c, c.facts.join('\n'), anon)}');
    if (c.sourceText.trim().isNotEmpty) {
      final src = c.sourceText.length > maxSource ? '${c.sourceText.substring(0, maxSource)}\n[…]' : c.sourceText;
      b.writeln('نص المستند (${c.kind.documentName}):\n<<<\n${_hide(a, c, src, anon)}\n>>>');
    }
    return b.toString();
  }

  /// يصوغ الرد (أو التعقيب أو سبب الطعن) على وجه واحد، مسترشداً بنماذج من مكتبة الدفوع.
  Future<(List<String>, String)> draftResponse(CaseFile c, DisputePoint p, List<Defense> examples,
      {required bool anonymize, String extraFacts = ''}) async {
    final a = Anonymizer();
    String hide(String s) => _hide(a, c, s, anonymize);
    final ex = StringBuffer();
    for (final d in examples.take(3)) {
      ex.writeln('— نموذج: ${d.title}');
      for (final r in d.response) {
        ex.writeln(r);
      }
      if (d.conclusion.isNotEmpty) ex.writeln(d.conclusion);
    }
    final shape = switch (c.kind) {
      MemoKind.petitionReply =>
        'اكتب الرد بالبنية المعتمدة: فقرة تبدأ بـ «وهذا النعي مردود عليه ، ذلك أن ...»، ثم فقرات تبين الثابت من الأوراق والسند القانوني. والخلاصة فقرة تبدأ بـ «وهدياً بما تقدم».',
      MemoKind.expertReply =>
        'اكتب الرد على ما انتهى إليه الخبير في هذا الوجه: بيان ما خالف فيه الخبير الثابت بالأوراق أو قرار اللجنة أو القانون، ثم الأثر. والخلاصة فقرة تبدأ بـ «وبذلك يضحى» أو «ومن ثم».',
      MemoKind.judgmentOpinion =>
        'اكتب التعقيب على ما قضى به الحكم في هذه الجزئية: ما أقام عليه الحكم قضاءه، ثم وجه مخالفته للقانون أو خطئه في تطبيقه أو فساده في الاستدلال أو قصوره، مع الدليل من الأوراق. والخلاصة فقرة تبين أن الحكم جدير بالطعن عليه في هذا الشق.',
      MemoKind.appeal =>
        'اكتب سبب الطعن: ما أقام عليه الحكم المطعون فيه قضاءه، ثم وجه النعي عليه (مخالفة القانون أو الخطأ في تطبيقه أو الفساد في الاستدلال أو القصور في التسبيب أو مخالفة الثابت بالأوراق) مع الدليل والسند. والخلاصة فقرة تنتهي إلى أن الحكم جدير بالإلغاء في هذا الشق. لا تخاطب المحكمة مباشرة.',
    };
    final prompt = '''
${_caseContext(c, a, anonymize, maxSource: 6000)}

الوجه: ${hide(p.title)}
${c.kind == MemoKind.petitionReply ? 'نعي الطاعن' : 'التمهيد'}: ${hide(p.claim.isEmpty ? p.source : p.claim)}
${p.amount.isEmpty ? '' : 'المبلغ: ${p.amount}'}
${p.years.isEmpty ? '' : 'السنوات: ${p.years}'}
${p.response.isEmpty ? '' : 'مسودة حالية لتحسينها:\n${hide(p.response.join('\n'))}'}
${extraFacts.isEmpty ? '' : 'وقائع إضافية من الأوراق: ${hide(extraFacts)}'}

${ex.isEmpty ? '' : 'نماذج من مكتبة الدفوع (للاسترشاد بالأسلوب والحجة فقط، ولا تنقل منها أرقاماً أو وقائع):\n$ex'}
$shape
من 2 إلى 5 فقرات.''';
    final r = await _ask(prompt, _obj({'response': _strList, 'conclusion': _str}), effort: 'high');
    return (
      [for (final s in (r['response'] as List)) a.restore(s.toString())],
      a.restore((r['conclusion'] ?? '').toString()),
    );
  }

  /// يصوغ فقرات الوقائع من المستند.
  Future<List<String>> draftFacts(CaseFile c, {required bool anonymize}) async {
    final a = Anonymizer();
    final how = switch (c.kind) {
      MemoKind.petitionReply => 'وقائع النزاع منذ الفحص حتى قرار لجنة الطعن وإقامة الدعوى',
      MemoKind.expertReply => 'وقائع الدعوى منذ الفحص حتى قرار اللجنة وإقامة الدعوى وندب الخبير',
      MemoKind.judgmentOpinion || MemoKind.appeal => 'وقائع النزاع منذ قرار اللجنة حتى إقامة الدعوى وصدور الحكم',
    };
    final r = await _ask('''
${_caseContext(c, a, anonymize, maxSource: 12000)}

اكتب فقرات «الوقائع» لهذه المذكرة: $how، بإيجاز وبأسلوب المذكرات القضائية، ومن الأوراق وحدها.
لا تكتب عنوان «الوقائع». من 2 إلى 6 فقرات.''', _obj({'facts': _strList}), effort: 'high');
    return [for (final s in (r['facts'] as List)) a.restore(s.toString())];
  }

  /// مراجعة قانونية للمذكرة قبل إخراجها.
  Future<List<AiReviewItem>> reviewMemo(CaseFile c, String memoText, {required bool anonymize}) async {
    final a = Anonymizer();
    final r = await _ask('''
راجع هذه ${_stageDesc(c.kind)} مراجعة المستشار القانوني قبل التوقيع:
- سلامة الهيكل وترتيب الدفوع (الشكلي قبل الموضوعي، الأقوى قبل الأضعف).
- اتساق الأرقام والتواريخ والسنوات داخل المذكرة ومع المستند.
- كل نعي أو سبب له رد كاف، ولا توجد حجة ضعيفة أو متناقضة.
- أي مادة أو حكم مذكور دون سند في الأوراق (نبّه عليه للتحقق، ولا تفترض صحته).
- الصياغة: التنوين (اً)، العبارات الركيكة، التكرار.

${_caseContext(c, a, anonymize, maxSource: 6000)}

نص المذكرة:
<<<
${_hide(a, c, memoText, anonymize)}
>>>

أعد الملاحظات مرتبة من الأهم. level: «جوهري» أو «تحسين». where: موضع الملاحظة باختصار. fix: الصياغة المقترحة أو الإجراء.''',
        _obj({
          'items': {
            'type': 'array',
            'items': _obj({'level': _str, 'where': _str, 'issue': _str, 'fix': _str}),
          },
          'summary': _str,
        }),
        effort: 'high');
    return [
      for (final i in (r['items'] as List))
        AiReviewItem(
          level: a.restore(i['level'].toString()),
          where: a.restore(i['where'].toString()),
          issue: a.restore(i['issue'].toString()),
          fix: a.restore(i['fix'].toString()),
        ),
    ];
  }

  /// محادثة حرة حول ملف الدعوى.
  Future<String> chat(CaseFile c, List<ChatMsg> history, String question, {required bool anonymize}) async {
    final a = Anonymizer();
    final ctx = _caseContext(c, a, anonymize);
    final pts = c.points.isEmpty
        ? ''
        : 'الأوجه الحالية في المذكرة:\n${[for (var i = 0; i < c.points.length; i++) '${i + 1}) ${c.points[i].title}'].join('\n')}';
    final msgs = <Map<String, dynamic>>[
      {
        'role': 'user',
        'content':
            'ملف الدعوى التي نعمل عليها:\n$ctx\n${_hide(a, c, pts, anonymize)}\n\nسأسألك عنها؛ أجب بإيجاز ودقة، وقل صراحةً ما لا يظهر في الأوراق.',
      },
      {'role': 'assistant', 'content': 'تم الاطلاع على الملف. تفضل بسؤالك.'},
    ];
    for (final m in history.length > 16 ? history.sublist(history.length - 16) : history) {
      msgs.add({'role': m.fromUser ? 'user' : 'assistant', 'content': _hide(a, c, m.text, anonymize)});
    }
    msgs.add({'role': 'user', 'content': _hide(a, c, question, anonymize)});
    // الحوار يجب أن يتناوب: ندمج أي رسالتين متتاليتين من نفس الطرف
    final merged = <Map<String, dynamic>>[];
    for (final m in msgs) {
      if (merged.isNotEmpty && merged.last['role'] == m['role']) {
        merged.last['content'] = '${merged.last['content']}\n\n${m['content']}';
      } else {
        merged.add(Map.of(m));
      }
    }
    final out = await _call(merged, effort: 'medium', maxTokens: 8000);
    return a.restore(out.trim());
  }
}

class AiReviewItem {
  AiReviewItem({required this.level, required this.where, required this.issue, required this.fix});
  final String level, where, issue, fix;
  bool get major => level.contains('جوهري');
}
