/// الذكاء الاصطناعي (اختياري، مغلق افتراضياً): Claude عبر Messages API بمفتاح المستخدم.
/// يُرسل النص بعد تجريده على الجهاز، وتُعاد البيانات المعرِّفة إلى الرد محلياً.
library;

import 'dart:convert';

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
أنت مساعد قانوني لباحث قانوني بمصلحة الضرائب المصرية يُعد مذكرات دفاع المصلحة (المطعون ضدها) أمام محاكم مجلس الدولة في الدعاوى الضريبية.
قواعد ملزمة:
- اكتب بالعربية الفصحى بأسلوب قضائي رصين وحاسم (الثابت، يضحى، يتعين، مردود عليه)، وتجنب عبارات التردد.
- اكتب تنوين الفتح على الألف دائماً: (اً) مثل «استرشاداً»، ولا تكتب (ًا).
- لا تذكر مادة قانونية أو رقم قانون أو حكماً لم يرد في النص المرسل أو في نماذج الدفوع المرفقة. إن احتجت نصاً لم يُرسل، اكتب [يُستكمل النص] بدلاً منه.
- لا تخترع وقائع أو مبالغ أو تواريخ. ما لا يظهر في المستند اكتب مكانه {يُستكمل}.
- الرموز مثل [اسم-1] و[رقم-2] بيانات محجوبة: انقلها كما هي دون تغيير.
- لا تنسب تقصيراً للفحص أو المأمورية، ولا تبدأ بعبارة «بادئ ذي بدء».
''';

class AiService {
  AiService({required this.apiKey, required this.model, http.Client? client}) : _client = client ?? http.Client();

  final String apiKey;
  final String model;
  final http.Client _client;

  static final _uri = Uri.parse('https://api.anthropic.com/v1/messages');

  Future<Map<String, dynamic>> _ask(String prompt, Map<String, dynamic> schema, {String effort = 'medium'}) async {
    final body = {
      'model': model,
      'max_tokens': 16000,
      'system': _system,
      'fallbacks': 'default',
      'output_config': {
        'effort': effort,
        'format': {'type': 'json_schema', 'schema': schema},
      },
      'messages': [
        {'role': 'user', 'content': prompt},
      ],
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
          .timeout(const Duration(minutes: 10));
    } catch (e) {
      throw AiException('تعذر الاتصال بخدمة الذكاء الاصطناعي. تأكد من الإنترنت ثم أعد المحاولة.');
    }
    final text = utf8.decode(res.bodyBytes);
    if (res.statusCode == 401) throw AiException('مفتاح الاستخدام غير صحيح أو أُلغي. راجع الإعدادات.');
    if (res.statusCode == 429) throw AiException('تم تجاوز حد الاستخدام مؤقتاً. انتظر دقيقة ثم أعد المحاولة.');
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
    try {
      return jsonDecode(out.toString()) as Map<String, dynamic>;
    } catch (_) {
      throw AiException('وصل رد غير مكتمل من الخدمة. أعد المحاولة.');
    }
  }

  /// اختبار المفتاح بطلب قصير.
  Future<void> ping() async {
    await _ask('أعد كلمة «تم» فقط.', {
      'type': 'object',
      'properties': {'ok': {'type': 'string'}},
      'required': ['ok'],
      'additionalProperties': false,
    }, effort: 'low');
  }

  /// يستخرج بيانات الدعوى وأوجه النعي من نص العريضة أو التقرير.
  Future<(Map<String, dynamic>, List<DisputePoint>)> analyze(CaseFile c, String text, {required bool anonymize}) async {
    final a = Anonymizer();
    final send = anonymize ? a.hide(text, names: [c.plaintiff], numbers: [c.regNo]) : text;
    final isExpert = c.kind == MemoKind.expertReply;
    final prompt = '''
${isExpert ? 'هذا نص تقرير خبير مودع في دعوى ضريبية.' : 'هذا نص عريضة دعوى ضريبية مقامة ضد مصلحة الضرائب.'}
استخرج:
1) بيانات الدعوى الظاهرة في النص (اترك الحقل فارغاً إن لم يظهر).
2) ${isExpert ? 'النتيجة النهائية التي انتهى إليها الخبير بنصها قدر الإمكان، ثم أوجه الرد المقترحة عليه.' : 'أوجه النعي كلها بترتيبها في العريضة.'}
لكل وجه: عنوان قصير يصلح بعد كلمة «بشأن»، وصياغة النعي كما تُكتب في المذكرة («ينعى الطاعن على ...» أو «يطلب الطاعن ...») بإيجاز ودون تحريف، والمبلغ المتنازع عليه بالأرقام فقط إن ذُكر، والسنوات.

النص:
<<<
$send
>>>''';
    final schema = {
      'type': 'object',
      'properties': {
        'case': {
          'type': 'object',
          'properties': {
            for (final k in ['caseNo', 'caseYear', 'plaintiff', 'years', 'taxType', 'committeeName', 'appealNo', 'appealYear', 'sessionDate', 'expertResult'])
              k: {'type': 'string'},
          },
          'required': ['caseNo', 'caseYear', 'plaintiff', 'years', 'taxType', 'committeeName', 'appealNo', 'appealYear', 'sessionDate', 'expertResult'],
          'additionalProperties': false,
        },
        'points': {
          'type': 'array',
          'items': {
            'type': 'object',
            'properties': {
              'title': {'type': 'string'},
              'claim': {'type': 'string'},
              'amount': {'type': 'string'},
              'years': {'type': 'string'},
              'quote': {'type': 'string'},
            },
            'required': ['title', 'claim', 'amount', 'years', 'quote'],
            'additionalProperties': false,
          },
        },
      },
      'required': ['case', 'points'],
      'additionalProperties': false,
    };
    final r = await _ask(prompt, schema);
    String back(dynamic s) => a.restore((s ?? '').toString());
    final info = <String, dynamic>{
      for (final e in (r['case'] as Map).entries) e.key: back(e.value),
    };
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

  /// يصوغ الرد على وجه واحد، مسترشداً بنماذج من مكتبة الدفوع.
  Future<(List<String>, String)> draftResponse(CaseFile c, DisputePoint p, List<Defense> examples,
      {required bool anonymize, String extraFacts = ''}) async {
    final a = Anonymizer();
    String hide(String s) => anonymize ? a.hide(s, names: [c.plaintiff], numbers: [c.regNo]) : s;
    final ex = StringBuffer();
    for (final d in examples.take(3)) {
      ex.writeln('— نموذج: ${d.title}');
      for (final r in d.response) {
        ex.writeln(r);
      }
      if (d.conclusion.isNotEmpty) ex.writeln(d.conclusion);
    }
    final prompt = '''
${c.kind == MemoKind.expertReply ? 'نعد مذكرة بالرد على تقرير خبير.' : 'نعد مذكرة بدفاع المصلحة رداً على عريضة الدعوى.'}
الوجه: ${hide(p.title)}
نعي الطاعن: ${hide(p.claim.isEmpty ? p.source : p.claim)}
${p.amount.isEmpty ? '' : 'المبلغ: ${p.amount}'}
${p.years.isEmpty ? '' : 'السنوات: ${p.years}'}
${extraFacts.isEmpty ? '' : 'وقائع من الأوراق: ${hide(extraFacts)}'}

${ex.isEmpty ? '' : 'نماذج من مذكرات سابقة (للاسترشاد بالأسلوب والحجة فقط، ولا تنقل منها أرقاماً أو وقائع):\n$ex'}
اكتب الرد بالبنية المعتمدة: فقرة تبدأ بـ «وهذا النعي مردود عليه ، ذلك أن ...»، ثم فقرات تبين الثابت من الأوراق والسند القانوني، ثم خلاصة تبدأ بـ «وهدياً بما تقدم» أو «ومن ثم». من 2 إلى 5 فقرات للرد.''';
    final r = await _ask(prompt, {
      'type': 'object',
      'properties': {
        'response': {'type': 'array', 'items': {'type': 'string'}},
        'conclusion': {'type': 'string'},
      },
      'required': ['response', 'conclusion'],
      'additionalProperties': false,
    }, effort: 'high');
    return (
      [for (final s in (r['response'] as List)) a.restore(s.toString())],
      a.restore((r['conclusion'] ?? '').toString()),
    );
  }
}
