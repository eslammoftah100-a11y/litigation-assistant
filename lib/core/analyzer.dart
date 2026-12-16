/// تحليل أوفلاين لنص العريضة أو التقرير: بيانات الدعوى، أوجه النعي، ومطابقتها بمكتبة الدفوع.
/// يعتمد على قواعد ثابتة، ونتيجته اقتراح يراجعه المستخدم دائماً.
library;

import 'arabic.dart';
import 'models.dart';

class CaseInfoGuess {
  String? caseNo, caseYear, regNo, years, appealNo, appealYear, sessionDate, committee, plaintiff;

  bool get isEmpty =>
      [caseNo, caseYear, regNo, years, appealNo, appealYear, sessionDate, committee, plaintiff]
          .every((e) => e == null || e.isEmpty);
}

final _num = r'([0-9٠-٩]+)';

CaseInfoGuess guessCaseInfo(String raw) {
  final t = toWesternDigits(raw);
  final g = CaseInfoGuess();

  final caseRe = RegExp(r'(?:الدعوى|دعوى)\s*(?:رقم)?\s*\(?\s*' + _num + r'\s*\)?\s*لسنة\s*' + _num + r'\s*(?:ق|قضائية)');
  final m1 = caseRe.firstMatch(t);
  if (m1 != null) {
    g.caseNo = m1.group(1);
    g.caseYear = m1.group(2);
  }

  final appealRe = RegExp(r'الطع[ـ]*ن\s*(?:رقم)?\s*\(?\s*' + _num + r'\s*\)?\s*لسنة\s*' + _num);
  final m2 = appealRe.firstMatch(t);
  if (m2 != null) {
    g.appealNo = m2.group(1);
    g.appealYear = m2.group(2);
  }

  final sessionRe = RegExp(r'بجلسة\s*(?:يوم\s*\S+\s*)?(?:الموافق\s*)?(\d{1,2}\s*/\s*\d{1,2}\s*/\s*\d{4})');
  final m3 = sessionRe.firstMatch(t);
  if (m3 != null) g.sessionDate = m3.group(1)!.replaceAll(' ', '');

  final regRe = RegExp(r'(?:رقم\s*التسجيل|التسجيل\s*الضريبي|رقم\s*الملف)\s*[:：\-]?\s*(\d[\d\s]{5,12}\d)');
  final m4 = regRe.firstMatch(t);
  if (m4 != null) g.regNo = m4.group(1)!.replaceAll(' ', '');

  final yearsRe = RegExp(r'(?:سنوات|السنوات|عن\s*الفترة|سنتي)\s*(?:النزاع\s*)?(?:من\s*)?((?:19|20)\d{2})\s*(?:/|-|–|حتى|إلى|الى|و)\s*((?:19|20)\d{2})');
  final m5 = yearsRe.firstMatch(t);
  if (m5 != null) g.years = '${m5.group(1)}/${m5.group(2)}';

  final committeeRe = RegExp(r'(اللجنة\s+(?:المدمجة\s+)?(?:الداخلية\s+)?(?:رقم\s*\d+|[\u0621-\u064A]+(?:\s+[\u0621-\u064A]+)?))');
  final m6 = committeeRe.firstMatch(t);
  if (m6 != null) g.committee = m6.group(1)!.trim();

  final plaintiffRe = RegExp(r'(?:المقامة|المرفوعة|المقدمة)\s+من\s*(?:/|السيد\s*/|السادة\s*/|:)?\s*([^\n،,(]{4,60})');
  final m7 = plaintiffRe.firstMatch(t);
  if (m7 != null) g.plaintiff = m7.group(1)!.trim();

  return g;
}

/// كلمات النعي التي تفتتح بها العرائض أوجه الطعن.
const _claimVerbs = [
  'ينعى', 'تنعى', 'ينعي', 'تنعي', 'يطلب', 'تطلب', 'يدفع', 'تدفع', 'يتمسك', 'تتمسك',
  'يعترض', 'تعترض', 'يطالب', 'تطالب', 'يدعي', 'تدعي', 'يزعم', 'تزعم',
  'وجه الطعن', 'السبب', 'أخطأت', 'خالف القرار', 'خالفت اللجنة',
];

final _ordinalStart = RegExp(
  r'^\s*(?:(?:أولا|اولا|ثانيا|ثالثا|رابعا|خامسا|سادسا|سابعا|ثامنا|تاسعا|عاشرا)[ًا]*|(?:الوجه|السبب)\s+\S+|[0-9٠-٩]+\s*[-.)/]|[\-–•▪●]\s)',
);

bool _isHeading(String line) {
  final l = line.trim();
  if (l.isEmpty || l.length > 220) return false;
  return _ordinalStart.hasMatch(l.replaceAll(RegExp('[ًٌٍَُِّْـ]'), ''));
}

bool _hasClaimVerb(String s) => _claimVerbs.any((v) => s.contains(v));

final _amountRe = RegExp(r'([0-9٠-٩][0-9٠-٩,٬.]{2,})\s*(?:ج(?:نيه|نيها|نيهاً|\.م)?|جنيه)');
final _yearsRe = RegExp(r'(?:19|20)\d{2}(?:\s*[/\-–]\s*(?:19|20)\d{2})?');

String _cleanTitle(String heading) {
  var t = heading.trim().replaceAll(RegExp('[ـ]'), '');
  t = t.replaceFirst(
      RegExp(r'^\s*(?:(?:أولا|اولا|ثانيا|ثالثا|رابعا|خامسا|سادسا|سابعا|ثامنا|تاسعا|عاشرا)[ًا]*|(?:الوجه|السبب)\s+\S+|[0-9٠-٩]+\s*[-.)/]|[\-–•▪●])\s*[:：\-–)]*\s*'),
      '');
  t = t.replaceFirst(RegExp(r'^(?:بشأن|عن|في شأن|فيما يخص)\s*'), '');
  t = t.replaceAll(RegExp(r'[:：\-–]+\s*$'), '').trim();
  final words = t.split(RegExp(r'\s+'));
  if (words.length > 16) t = '${words.take(16).join(' ')} …';
  return t;
}

/// يستخرج أوجه النعي من نص العريضة. كل وجه يحفظ مقتطفه في source ليراجعه المستخدم.
List<DisputePoint> extractPoints(String raw) {
  final lines = raw.split('\n').map((l) => l.trimRight()).toList();
  final segments = <List<String>>[];

  // ١) إن كانت العريضة مقسمة بعناوين مرتبة (أولاً/ثانياً أو 1- 2-)، نأخذ كل عنوان وما تحته
  final headingIdx = <int>[];
  for (var i = 0; i < lines.length; i++) {
    if (_isHeading(lines[i])) headingIdx.add(i);
  }
  if (headingIdx.length >= 2) {
    for (var k = 0; k < headingIdx.length; k++) {
      final start = headingIdx[k];
      final end = k + 1 < headingIdx.length ? headingIdx[k + 1] : lines.length;
      final seg = lines.sublist(start, end).where((l) => l.trim().isNotEmpty).toList();
      if (seg.isEmpty) continue;
      final joined = seg.join(' ');
      // عناوين لا تحمل نعياً ولا مبالغ (مثل «الوقائع») لا تصلح وجهاً
      if (!_hasClaimVerb(joined) && !_amountRe.hasMatch(toWesternDigits(joined)) && seg.length < 2) continue;
      segments.add(seg);
    }
  }

  // ٢) وإلا: كل فقرة فيها فعل نعي وجهٌ مستقل
  if (segments.isEmpty) {
    for (final l in lines) {
      if (l.trim().length > 25 && _hasClaimVerb(l)) segments.add([l]);
    }
  }

  final points = <DisputePoint>[];
  for (final seg in segments) {
    final text = seg.join('\n');
    final western = toWesternDigits(text);
    final amount = _amountRe.firstMatch(western)?.group(1)?.replaceAll(RegExp('[,٬]'), '') ?? '';
    final years = _yearsRe.allMatches(western).map((m) => m.group(0)!).toSet().take(3).join('، ');
    final title = seg.length > 1 || _isHeading(seg.first) ? _cleanTitle(seg.first) : _summarize(seg.first);
    points.add(DisputePoint(
      title: title.isEmpty ? _summarize(text) : title,
      amount: amount,
      years: years,
      source: text,
    ));
  }
  return points;
}

String _summarize(String s) {
  final words = s.trim().split(RegExp(r'\s+'));
  return words.length <= 12 ? s.trim() : '${words.take(12).join(' ')} …';
}

class DefenseMatch {
  DefenseMatch(this.defense, this.score, this.hits);
  final Defense defense;
  final double score;
  final List<String> hits;
}

/// يرتب دفوع المكتبة حسب ملاءمتها للوجه (بالكلمات الدالة والعنوان).
List<DefenseMatch> matchDefenses(String pointText, List<Defense> library, MemoKind kind, {int top = 3}) {
  final text = normalizeAr(pointText);
  final out = <DefenseMatch>[];
  for (final d in library) {
    if (d.stages.isNotEmpty && !d.stages.contains(kind.name)) continue;
    var score = 0.0;
    final hits = <String>[];
    for (final k in d.keywords) {
      final nk = normalizeAr(k);
      if (nk.length < 3) continue;
      if (text.contains(nk)) {
        score += 1 + nk.split(' ').length * 0.5;
        hits.add(k);
      }
    }
    for (final w in normalizeAr(d.title).split(' ')) {
      if (w.length >= 4 && text.contains(w)) score += 0.25;
    }
    if (score >= 1) out.add(DefenseMatch(d, score, hits));
  }
  out.sort((a, b) => b.score.compareTo(a.score));
  return out.take(top).toList();
}

/// يطبق دفعاً من المكتبة على الوجه: صياغة النعي والرد والخلاصة، مع تعويض {المبلغ} و{السنوات}.
void applyDefense(DisputePoint p, Defense d) {
  String fill(String s) => fixTanween(s
      .replaceAll('{المبلغ}', p.amount.isEmpty ? '{المبلغ}' : _amountText(p.amount))
      .replaceAll('{السنوات}', p.years.isEmpty ? '{السنوات}' : p.years));
  if (d.claimTemplate.isNotEmpty) p.claim = fill(d.claimTemplate);
  p.response = [for (final r in d.response) fill(r)];
  if (d.conclusion.isNotEmpty) p.conclusion = fill(d.conclusion);
  if (!p.defenseIds.contains(d.id)) p.defenseIds.add(d.id);
}

String _amountText(String amount) {
  final n = parseAmount(amount);
  return n == null ? amount : amountWithWords(n);
}

/// مواضع ما زال يحتاج إكمالاً في نص المذكرة (مثل {المبلغ}).
List<String> missingPlaceholders(CaseFile c) {
  final re = RegExp(r'\{[^}]{1,20}\}');
  final found = <String>{};
  for (final p in c.points) {
    for (final s in [p.claim, p.conclusion, ...p.response]) {
      for (final m in re.allMatches(s)) {
        found.add('${p.title}: ${m.group(0)}');
      }
    }
  }
  return found.toList();
}
