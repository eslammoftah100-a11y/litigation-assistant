import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../core/ai_service.dart';
import '../core/analyzer.dart';
import '../core/arabic.dart';
import '../core/doc_reader.dart';
import '../core/exporter.dart';
import '../core/memo_composer.dart';
import '../core/models.dart';
import 'common.dart';
import 'library_screen.dart';
import 'memo_preview.dart';
import 'theme.dart';

class CaseScreen extends StatefulWidget {
  const CaseScreen({super.key, required this.caseId, this.initialStep = 0});
  final String caseId;
  final int initialStep;
  @override
  State<CaseScreen> createState() => _CaseScreenState();
}

class _CaseScreenState extends State<CaseScreen> {
  late CaseFile c;
  late int step = widget.initialStep;
  Timer? _save;
  int _rev = 0; // لإعادة بناء الحقول بعد تغيير خارجي (تحليل/تطبيق دفع)

  List<String> get steps => [
        'بيانات الدعوى',
        c.kind.isJudgment ? 'الحكم' : 'المستند',
        switch (c.kind) {
          MemoKind.petitionReply => 'الأوجه والدفوع',
          MemoKind.expertReply => 'أوجه الرد',
          MemoKind.judgmentOpinion => 'أوجه التعقيب',
          MemoKind.appeal => 'أسباب الطعن',
        },
        'الوقائع والطلبات',
        'المذكرة',
        'المساعد الذكي',
      ];

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    c = app.cases.firstWhere((x) => x.id == widget.caseId);
    // ما استجد في ملف الدعوى بعد إنشاء المذكرة يكمل حقولها الفارغة
    final l = app.lawsuitOf(c);
    if (l != null) {
      if (c.sltBranch.isEmpty) c.sltBranch = l.sltBranch;
      if (c.judgmentSession.isEmpty) c.judgmentSession = l.judgmentSession;
      if (c.judgmentOperative.isEmpty) c.judgmentOperative = l.judgmentOperative;
      if (c.judgmentCircuit.isEmpty) c.judgmentCircuit = l.circuit;
      if (c.plaintiff.isEmpty) c.plaintiff = l.plaintiff;
      if (c.caseNo.isEmpty) c.caseNo = l.caseNo;
      if (c.caseYear.isEmpty) c.caseYear = l.caseYear;
    }
  }

  @override
  void dispose() {
    if (_save?.isActive ?? false) {
      _save!.cancel();
      context.read<AppState>().saveCase(c);
    }
    super.dispose();
  }

  void changed({bool rebuild = false}) {
    _save?.cancel();
    _save = Timer(const Duration(milliseconds: 600), () => context.read<AppState>().saveCase(c));
    if (rebuild) setState(() => _rev++);
  }

  void saveNow() {
    _save?.cancel();
    context.read<AppState>().saveCase(c);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 28, 0),
          decoration: const BoxDecoration(color: Lux.panel, border: Border(bottom: BorderSide(color: Lux.line))),
          child: Column(children: [
            Row(children: [
              IconButton(
                tooltip: 'رجوع',
                onPressed: () {
                  saveNow();
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.arrow_forward, color: Lux.goldLight),
              ),
              const SizedBox(width: 6),
              GoldTitle(c.displayName, size: 28),
              const SizedBox(width: 14),
              Chip2(c.kind.label),
              const Spacer(),
              if (c.plaintiff.isNotEmpty) Text(c.plaintiff, style: const TextStyle(color: Lux.muted)),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              for (var i = 0; i < steps.length; i++) Expanded(child: _StepTab(n: i + 1, label: steps[i], selected: step == i, onTap: () => setState(() => step = i))),
            ]),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(36, 26, 36, 40),
            child: KeyedSubtree(key: ValueKey('$step-$_rev'), child: _body()),
          ),
        ),
      ]),
    );
  }

  Widget _body() => switch (step) {
        0 => _InfoStep(s: this),
        1 => _DocStep(s: this),
        2 => _PointsStep(s: this),
        3 => _FactsStep(s: this),
        4 => _MemoStep(s: this),
        _ => _ChatStep(s: this),
      };

  Widget nextButton(String label) => Align(
        alignment: AlignmentDirectional.centerEnd,
        child: FilledButton.icon(
          onPressed: () => setState(() => step = (step + 1).clamp(0, steps.length - 1)),
          icon: const Icon(Icons.arrow_back),
          label: Text(label),
        ),
      );
}

class _StepTab extends StatelessWidget {
  const _StepTab({required this.n, required this.label, required this.selected, required this.onTap});
  final int n;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: selected ? Lux.gold : Colors.transparent, width: 2.5)),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: selected ? Lux.goldGradient : null,
                border: Border.all(color: selected ? Lux.gold : Lux.line),
              ),
              child: Text('$n',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: selected ? const Color(0xFF1A1408) : Lux.muted)),
            ),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(color: selected ? Lux.ivory : Lux.muted, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
          ]),
        ),
      );
}

// ───────────── ١) بيانات الدعوى ─────────────

class _InfoStep extends StatelessWidget {
  const _InfoStep({required this.s});
  final _CaseScreenState s;

  @override
  Widget build(BuildContext context) {
    final c = s.c;
    Widget f(String label, String v, void Function(String) set, {double w = 260, String? hint}) =>
        LuxField(label: label, value: v, width: w, hint: hint, onChanged: (x) {
          set(x);
          s.changed();
        });
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionLabel('بيانات الصندوق العلوي في المذكرة'),
      LuxCard(
        child: Wrap(spacing: 16, runSpacing: 16, children: [
          f('اسم الطاعن', c.plaintiff, (x) => c.plaintiff = x, w: 420),
          f('رقم الدعوى', c.caseNo, (x) => c.caseNo = x, w: 160),
          f('السنة القضائية', c.caseYear, (x) => c.caseYear = x, w: 140, hint: 'مثل 26'),
          f('المحكمة', c.court, (x) => c.court = x, w: 320),
          f('رقم التسجيل', c.regNo, (x) => c.regNo = x, w: 200),
          f('سنوات النزاع', c.years, (x) => c.years = x, w: 200, hint: '2020/2023'),
          f('نوع الضريبة (اختياري)', c.taxType, (x) => c.taxType = x, w: 220, hint: 'كسب عمل'),
        ]),
      ),
      const SizedBox(height: 22),
      const SectionLabel('قرار لجنة الطعن'),
      LuxCard(
        child: Wrap(spacing: 16, runSpacing: 16, children: [
          f('اللجنة', c.committeeName, (x) => c.committeeName = x, w: 360, hint: 'اللجنة المدمجة الخامسة'),
          f('رقم الطعن', c.appealNo, (x) => c.appealNo = x, w: 160),
          f('سنة الطعن', c.appealYear, (x) => c.appealYear = x, w: 140),
          f('تاريخ الجلسة', c.sessionDate, (x) => c.sessionDate = x, w: 180, hint: '15/02/2026'),
        ]),
      ),
      if (c.kind.isJudgment) ...[
        const SizedBox(height: 22),
        const SectionLabel('بيانات الحكم'),
        LuxCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 16, runSpacing: 16, children: [
              f('المحكمة التي أصدرت الحكم', c.judgmentCourt, (x) => c.judgmentCourt = x, w: 320, hint: 'القضاء الإداري بالبحيرة'),
              f('الدائرة', c.judgmentCircuit, (x) => c.judgmentCircuit = x, w: 260, hint: 'الدائرة الأولى'),
              f('جلسة الحكم', c.judgmentSession, (x) => c.judgmentSession = x, w: 180, hint: '15/11/2026'),
            ]),
            const SizedBox(height: 14),
            BranchField(
              value: c.sltBranch,
              onChanged: (v) {
                c.sltBranch = v;
                s.changed();
              },
            ),
            const SizedBox(height: 10),
            _Deadline(session: c.judgmentSession),
            const SizedBox(height: 14),
            LuxField(
              label: 'منطوق الحكم بنصه',
              value: c.judgmentOperative,
              lines: 3,
              onChanged: (v) {
                c.judgmentOperative = v;
                s.changed();
              },
            ),
            const SizedBox(height: 14),
            LuxField(
              label: 'أسباب الحكم (فقرة لكل سبب، يفصل بينها سطر فارغ)',
              value: parasToText(c.judgmentReasons),
              lines: 6,
              onChanged: (v) {
                c.judgmentReasons = textToParas(v);
                s.changed();
              },
            ),
          ]),
        ),
      ],
      const SizedBox(height: 22),
      Row(children: [
        const Icon(Icons.lock_outline, size: 16, color: Lux.faint),
        const SizedBox(width: 6),
        Expanded(
          child: Text('تُحفظ تلقائياً في مجلد الدعوى على جهازك: ${context.read<AppState>().storage.caseDir(c).path}',
              style: const TextStyle(color: Lux.faint, fontSize: 12)),
        ),
        s.nextButton('التالي: ${s.steps[1]}'),
      ]),
    ]);
  }
}

// ───────────── ٢) المستند ─────────────

class _DocStep extends StatefulWidget {
  const _DocStep({required this.s});
  final _CaseScreenState s;
  @override
  State<_DocStep> createState() => _DocStepState();
}

class _DocStepState extends State<_DocStep> {
  CaseFile get c => widget.s.c;

  Future<void> _pick() async {
    final r = await FilePicker.pickFile(
      dialogTitle: 'اختر ${c.kind.documentName}',
      type: FileType.custom,
      allowedExtensions: ['docx', 'doc', 'pdf', 'txt', 'png', 'jpg', 'jpeg'],
    );
    final path = r?.path;
    if (path == null || !mounted) return;
    final app = context.read<AppState>();
    final f = File(path);
    try {
      final isImage = RegExp(r'\.(png|jpe?g)$', caseSensitive: false).hasMatch(path);
      final text = isImage
          ? throw DocReadException('الصورة تُقرأ بالذكاء الاصطناعي فقط.', scanned: true)
          : await withBusy(context, 'يقرأ المستند…', () => readAnyDocument(f));
      app.storage.addDocument(c, f);
      c.sourceText = text;
      widget.s.changed(rebuild: true);
      if (mounted) toast(context, 'قُرئ المستند (${text.split(RegExp(r'\s+')).length} كلمة) وحُفظت نسخة في مجلد الدعوى.');
    } on DocReadException catch (e) {
      if (!mounted) return;
      if (e.scanned && app.ai != null && app.settings.allowRawFiles) {
        final ok = await confirm(context, 'قراءة الملف بالذكاء الاصطناعي؟',
            'الملف ممسوح ضوئياً. سيُرسل كما هو دون إخفاء البيانات لتفريغ نصه، ثم يُحفظ النص على جهازك.', ok: 'إرسال وقراءة');
        if (!ok || !mounted) return;
        try {
          final text = await withBusy(context, 'يفرّغ الذكاء الاصطناعي نص المستند…', () => app.ai!.transcribe(f));
          app.storage.addDocument(c, f);
          c.sourceText = text;
          widget.s.changed(rebuild: true);
          if (mounted) toast(context, 'فُرّغ نص المستند. راجعه قبل التحليل.');
        } catch (e2) {
          if (mounted) toast(context, e2.toString(), error: true);
        }
      } else {
        toast(context, e.scanned && !app.settings.allowRawFiles
            ? '${e.message}\nإرسال الملفات الممسوحة معطّل من الإعدادات.'
            : e.message, error: true);
      }
    } catch (e) {
      if (mounted) toast(context, 'تعذرت قراءة الملف: $e', error: true);
    }
  }

  Future<void> _analyzeOffline() async {
    if (c.sourceText.trim().isEmpty) return toast(context, 'أضف المستند أو الصق نصه أولاً.', error: true);
    final g = guessCaseInfo(c.sourceText);
    _fillInfo({
      'caseNo': g.caseNo, 'caseYear': g.caseYear, 'regNo': g.regNo, 'years': g.years, 'appealNo': g.appealNo,
      'appealYear': g.appealYear, 'sessionDate': g.sessionDate, 'committeeName': g.committee, 'plaintiff': g.plaintiff,
    });
    if (c.kind.isJudgment) {
      final j = guessJudgment(c.sourceText);
      if (c.judgmentCircuit.isEmpty && (j.circuit ?? '').isNotEmpty) c.judgmentCircuit = j.circuit!;
      if (c.judgmentCourt.isEmpty && (j.court ?? '').isNotEmpty) c.judgmentCourt = j.court!;
      if (c.judgmentSession.isEmpty && (j.session ?? '').isNotEmpty) c.judgmentSession = j.session!;
      if (c.judgmentOperative.isEmpty && (j.operative ?? '').isNotEmpty) c.judgmentOperative = j.operative!;
      if (c.judgmentReasons.isEmpty && j.reasons.isNotEmpty) c.judgmentReasons = j.reasons;
      widget.s.changed(rebuild: true);
      toast(context, 'استُخرجت بيانات الحكم المتاحة. أوجه التعقيب تُكتب يدوياً أو بالذكاء الاصطناعي.');
      return;
    }
    final pts = extractPoints(c.sourceText);
    await _setPoints(pts, 'التحليل الأوفلاين');
  }

  Future<void> _analyzeAi() async {
    final app = context.read<AppState>();
    final ai = app.ai;
    if (ai == null) return toast(context, 'فعّل الذكاء الاصطناعي وأضف المفتاح من الإعدادات أولاً.', error: true);
    if (c.sourceText.trim().isEmpty) return toast(context, 'أضف المستند أو الصق نصه أولاً.', error: true);
    try {
      final (info, pts) = await withBusy(context, 'يقرأ الذكاء الاصطناعي المستند ويستخرج الأوجه…\nقد يستغرق ذلك دقيقة أو أكثر.',
          () => ai.analyze(c, c.sourceText, anonymize: app.settings.anonymize));
      _fillInfo(info.map((k, v) => MapEntry(k, v?.toString())));
      if (c.kind == MemoKind.expertReply && c.expertResult.isEmpty) c.expertResult = info['expertResult']?.toString() ?? '';
      if (c.kind.isJudgment) {
        String v(String k) => (info[k] ?? '').toString().trim();
        if (c.judgmentCourt.isEmpty) c.judgmentCourt = v('judgmentCourt');
        if (c.judgmentCircuit.isEmpty) c.judgmentCircuit = v('judgmentCircuit');
        if (c.judgmentSession.isEmpty) c.judgmentSession = v('judgmentSession');
        if (c.judgmentOperative.isEmpty) c.judgmentOperative = v('judgmentOperative');
        if (c.judgmentReasons.isEmpty) c.judgmentReasons = List<String>.from(info['judgmentReasons'] ?? const []);
      }
      await _setPoints(pts, 'الذكاء الاصطناعي');
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
  }

  void _fillInfo(Map<String, String?> m) {
    void set(String k, String cur, void Function(String) w) {
      final v = (m[k] ?? '').trim();
      if (cur.trim().isEmpty && v.isNotEmpty) w(v);
    }

    set('caseNo', c.caseNo, (v) => c.caseNo = v);
    set('caseYear', c.caseYear, (v) => c.caseYear = v);
    set('plaintiff', c.plaintiff, (v) => c.plaintiff = v);
    set('regNo', c.regNo, (v) => c.regNo = v);
    set('years', c.years, (v) => c.years = v);
    set('taxType', c.taxType, (v) => c.taxType = v);
    set('appealNo', c.appealNo, (v) => c.appealNo = v);
    set('appealYear', c.appealYear, (v) => c.appealYear = v);
    set('sessionDate', c.sessionDate, (v) => c.sessionDate = v);
    set('committeeName', c.committeeName, (v) => c.committeeName = v);
  }

  Future<void> _setPoints(List<DisputePoint> pts, String by) async {
    if (pts.isEmpty) {
      widget.s.changed(rebuild: true);
      return toast(context, 'لم يُعثر على أوجه نعي واضحة. يمكنك إضافتها يدوياً في الخطوة التالية.', error: true);
    }
    if (c.points.isNotEmpty) {
      final ok = await confirm(context, 'استبدال الأوجه الحالية؟',
          'في الدعوى ${c.points.length} أوجه محفوظة. سيستبدلها ${pts.length} وجهاً من $by.', ok: 'استبدال');
      if (!ok) return;
    }
    final app = context.read<AppState>();
    for (final p in pts) {
      if (p.claim.isEmpty) p.claim = _claimFromSource(p.source);
      final m = matchDefenses('${p.title}\n${p.source}', app.library, c.kind, top: 1);
      if (m.isNotEmpty && m.first.score >= 2) applyDefense(p, m.first.defense);
    }
    c.points = pts;
    widget.s.changed(rebuild: true);
    if (mounted) toast(context, 'استُخرج ${pts.length} وجهاً. راجعها في «الأوجه والدفوع».');
  }

  String _claimFromSource(String src) {
    final lines = src.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (lines.length > 1) lines.removeAt(0);
    return fixTanween(lines.join(' '));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final what = c.kind.documentName;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionLabel('أضف $what'),
      LuxCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            FilledButton.icon(onPressed: _pick, icon: const Icon(Icons.upload_file), label: const Text('إضافة ملف Word أو PDF')),
            const SizedBox(width: 12),
            const Text('أو الصق النص في الخانة أدناه.', style: TextStyle(color: Lux.muted)),
            const Spacer(),
            if (c.documents.isNotEmpty)
              TextButton.icon(
                onPressed: () => openInSystem(app.storage.caseDocsDir(c).path),
                icon: const Icon(Icons.folder_open),
                label: Text('المستندات (${c.documents.length})'),
              ),
          ]),
          const SizedBox(height: 16),
          LuxField(
            label: 'نص $what',
            value: c.sourceText,
            lines: 12,
            onChanged: (v) {
              c.sourceText = v;
              widget.s.changed();
            },
          ),
          const SizedBox(height: 6),
          Text(
              app.settings.allowRawFiles
                  ? 'ملفات PDF النصية وdoc تُقرأ عبر Word على جهازك. الممسوحة ضوئياً والصور تُقرأ بالذكاء الاصطناعي بعد موافقتك.'
                  : 'ملفات PDF النصية وdoc تُقرأ عبر Word على جهازك. الممسوحة ضوئياً: الصق نصها، أو اسمح بقراءتها بالذكاء الاصطناعي من الإعدادات.',
              style: const TextStyle(color: Lux.faint, fontSize: 12)),
        ]),
      ),
      const SizedBox(height: 22),
      const SectionLabel('التحليل'),
      Row(children: [
        Expanded(
          child: LuxCard(
            highlight: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Row(children: [
                Icon(Icons.offline_bolt_outlined, color: Lux.goldLight),
                SizedBox(width: 8),
                Text('تحليل أوفلاين', style: TextStyle(fontFamily: Lux.heading, fontSize: 20)),
              ]),
              const SizedBox(height: 6),
              Text(
                  c.kind.isJudgment
                      ? 'يستخرج الدائرة والجلسة والمنطوق والأسباب من نص الحكم. لا يخرج شيء من جهازك.'
                      : 'يقرأ العناوين المرتبة وأفعال النعي والمبالغ، ويقترح لكل وجه دفعاً من مكتبتك. لا يخرج شيء من جهازك.',
                  style: const TextStyle(color: Lux.muted, height: 1.6)),
              const SizedBox(height: 14),
              FilledButton(onPressed: _analyzeOffline, child: const Text('تحليل الآن')),
            ]),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: LuxCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.auto_awesome_outlined, color: Lux.goldLight),
                const SizedBox(width: 8),
                const Text('تحليل بالذكاء الاصطناعي', style: TextStyle(fontFamily: Lux.heading, fontSize: 20)),
                const Spacer(),
                Chip2(app.ai == null ? 'غير مفعّل' : 'مفعّل', color: app.ai == null ? Lux.muted : Lux.ok),
              ]),
              const SizedBox(height: 6),
              Text(
                  app.settings.anonymize
                      ? 'أدق في فهم العرائض غير المرتبة. يُحذف اسم الطاعن والأرقام المعرِّفة قبل الإرسال ويُعاد بعده.'
                      : 'أدق في فهم العرائض غير المرتبة. تنبيه: التجريد مغلق، فسيُرسل النص كما هو.',
                  style: const TextStyle(color: Lux.muted, height: 1.6)),
              const SizedBox(height: 14),
              OutlinedButton(onPressed: app.ai == null ? null : _analyzeAi, child: const Text('تحليل بالذكاء الاصطناعي')),
            ]),
          ),
        ),
      ]),
      const SizedBox(height: 22),
      widget.s.nextButton('التالي: ${widget.s.steps[2]}'),
    ]);
  }
}

// ───────────── ٣) الأوجه والدفوع ─────────────

class _PointsStep extends StatefulWidget {
  const _PointsStep({required this.s});
  final _CaseScreenState s;
  @override
  State<_PointsStep> createState() => _PointsStepState();
}

class _PointsStepState extends State<_PointsStep> {
  CaseFile get c => widget.s.c;
  int? open = 0;

  void _rebuild() {
    widget.s.changed();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionLabel(
          switch (c.kind) {
            MemoKind.petitionReply => 'أوجه النعي والرد عليها',
            MemoKind.expertReply => 'أوجه الرد على تقرير الخبير',
            MemoKind.judgmentOpinion => 'أوجه التعقيب على الحكم',
            MemoKind.appeal => 'أسباب الطعن على الحكم',
          },
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (app.ai != null && c.points.isNotEmpty) ...[
              OutlinedButton.icon(
                onPressed: () => _draftAll(app),
                icon: const Icon(Icons.auto_awesome),
                label: const Text('صياغة كل الأوجه'),
              ),
              const SizedBox(width: 10),
            ],
            FilledButton.icon(
              onPressed: () {
                c.points.add(DisputePoint(title: c.kind == MemoKind.appeal ? 'سبب جديد' : 'وجه جديد'));
                open = c.points.length - 1;
                _rebuild();
              },
              icon: const Icon(Icons.add),
              label: Text(c.kind == MemoKind.appeal ? 'إضافة سبب' : 'إضافة وجه'),
            ),
          ])),
      if (c.points.isEmpty)
        const EmptyState(
          icon: Icons.list_alt_outlined,
          title: 'لا توجد أوجه بعد',
          text: 'حلّل المستند في الخطوة السابقة، أو أضف الأوجه يدوياً.',
        ),
      for (var i = 0; i < c.points.length; i++)
        Padding(
          key: ObjectKey(c.points[i]),
          padding: const EdgeInsets.only(bottom: 14),
          child: _PointCard(
            index: i,
            p: c.points[i],
            kind: c.kind,
            expanded: open == i,
            onToggle: () => setState(() => open = open == i ? null : i),
            onChanged: () => widget.s.changed(),
            onMove: (d) {
              final j = i + d;
              if (j < 0 || j >= c.points.length) return;
              final x = c.points.removeAt(i);
              c.points.insert(j, x);
              open = j;
              _rebuild();
            },
            onDelete: () async {
              if (await confirm(context, 'حذف الوجه؟', 'سيُحذف «${c.points[i].title}» من هذه الدعوى.', ok: 'حذف', danger: true)) {
                c.points.removeAt(i);
                open = null;
                _rebuild();
              }
            },
            onApply: (d) {
              applyDefense(c.points[i], d);
              _rebuild();
              toast(context, 'طُبّق الدفع «${d.title}». راجع النص وطابق المبالغ بالمستندات.');
            },
            onAi: app.ai == null
                ? null
                : () async {
                    final p = c.points[i];
                    final ex = matchDefenses('${p.title}\n${p.claim}\n${p.source}', app.library, c.kind).map((m) => m.defense).toList();
                    try {
                      final (resp, concl) = await withBusy(context, 'يصوغ الذكاء الاصطناعي الرد على «${p.title}»…',
                          () => app.ai!.draftResponse(c, p, ex, anonymize: app.settings.anonymize));
                      p.response = resp.map(fixTanween).toList();
                      if (concl.trim().isNotEmpty) p.conclusion = fixTanween(concl);
                      _rebuild();
                    } catch (e) {
                      if (context.mounted) toast(context, e.toString(), error: true);
                    }
                  },
            onSaveToLibrary: () => _saveToLibrary(c.points[i]),
            onRefresh: _rebuild,
          ),
        ),
      const SizedBox(height: 10),
      widget.s.nextButton('التالي: الوقائع والطلبات'),
    ]);
  }

  Future<void> _draftAll(AppState app) async {
    final empty = [for (final p in c.points) if (!p.response.any((r) => r.trim().isNotEmpty)) p];
    var targets = empty;
    if (empty.isEmpty) {
      final ok = await confirm(context, 'إعادة صياغة كل الأوجه؟',
          'كل الأوجه لها ردود. ستُستبدل الردود الحالية بصياغة جديدة (${c.points.length} طلبات).', ok: 'إعادة الصياغة');
      if (!ok) return;
      targets = List.of(c.points);
    }
    var done = 0;
    for (final p in targets) {
      if (!mounted) return;
      final ex = matchDefenses('${p.title}\n${p.claim}\n${p.source}', app.library, c.kind).map((m) => m.defense).toList();
      try {
        final (resp, concl) = await withBusy(context, 'يصوغ الذكاء الاصطناعي ${done + 1} من ${targets.length}: «${p.title}»…',
            () => app.ai!.draftResponse(c, p, ex, anonymize: app.settings.anonymize));
        p.response = resp.map(fixTanween).toList();
        if (concl.trim().isNotEmpty) p.conclusion = fixTanween(concl);
        done++;
        _rebuild();
      } catch (e) {
        if (mounted) toast(context, 'توقفت الصياغة عند «${p.title}»: $e', error: true);
        return;
      }
    }
    if (mounted) toast(context, 'صيغ $done ${done == 1 ? 'وجه' : 'أوجه'}. راجع كل رد وطابقه بالأوراق.');
  }

  Future<void> _saveToLibrary(DisputePoint p) async {
    final d = Defense(
      id: 'u${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}',
      title: p.title,
      stages: [c.kind.name],
      keywords: p.title.split(RegExp(r'\s+')).where((w) => w.length > 3).take(4).toList(),
      claimTemplate: p.claim.replaceAll(p.amount.isEmpty ? '\u0000' : p.amount, '{المبلغ}'),
      response: List.of(p.response),
      conclusion: p.conclusion,
      source: c.caseNo.isEmpty ? 'من دعوى' : 'من الدعوى ${c.caseNo}/${c.caseYear}',
    );
    final saved = await showDefenseEditor(context, d, isNew: true);
    if (saved != null && mounted) {
      context.read<AppState>().saveDefense(saved);
      toast(context, 'أُضيف «${saved.title}» إلى مكتبة الدفوع.');
    }
  }
}

class _PointCard extends StatelessWidget {
  const _PointCard({
    required this.index,
    required this.p,
    required this.kind,
    required this.expanded,
    required this.onToggle,
    required this.onChanged,
    required this.onMove,
    required this.onDelete,
    required this.onApply,
    required this.onAi,
    required this.onSaveToLibrary,
    required this.onRefresh,
  });
  final VoidCallback onRefresh;
  final int index;
  final DisputePoint p;
  final MemoKind kind;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onChanged;
  final void Function(int) onMove;
  final VoidCallback onDelete;
  final void Function(Defense) onApply;
  final VoidCallback? onAi;
  final VoidCallback onSaveToLibrary;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final matches = expanded ? matchDefenses('${p.title}\n${p.claim}\n${p.source}', app.library, kind, top: 4) : <DefenseMatch>[];
    final hasResponse = p.response.any((r) => r.trim().isNotEmpty);
    return LuxCard(
      highlight: expanded,
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(children: [
              GoldTitle(ordinalAr(index + 1), size: 20),
              const SizedBox(width: 14),
              Expanded(
                child: Text(kind == MemoKind.petitionReply ? 'بشأن ${p.title}' : p.title,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              ),
              if (p.amount.isNotEmpty) ...[Chip2('${p.amount} ج', color: Lux.muted), const SizedBox(width: 8)],
              Chip2(hasResponse ? 'تم الرد' : 'بلا رد', color: hasResponse ? Lux.ok : Lux.danger),
              const SizedBox(width: 8),
              IconButton(tooltip: 'لأعلى', onPressed: () => onMove(-1), icon: const Icon(Icons.keyboard_arrow_up, color: Lux.muted)),
              IconButton(tooltip: 'لأسفل', onPressed: () => onMove(1), icon: const Icon(Icons.keyboard_arrow_down, color: Lux.muted)),
              IconButton(tooltip: 'حذف', onPressed: onDelete, icon: const Icon(Icons.delete_outline, color: Lux.faint)),
              Icon(expanded ? Icons.expand_less : Icons.expand_more, color: Lux.gold),
            ]),
          ),
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Divider(),
              const SizedBox(height: 8),
              Wrap(spacing: 14, runSpacing: 14, children: [
                LuxField(
                    label: switch (kind) {
                      MemoKind.petitionReply => 'عنوان الوجه (بعد «بشأن»)',
                      MemoKind.appeal => 'عنوان السبب',
                      _ => 'عنوان الوجه',
                    },
                    value: p.title,
                    width: 520,
                    onChanged: (v) {
                  p.title = v;
                  onChanged();
                }),
                LuxField(label: 'المبلغ المتنازع عليه', value: p.amount, width: 200, onChanged: (v) {
                  p.amount = v;
                  onChanged();
                }),
                LuxField(label: 'السنوات', value: p.years, width: 180, onChanged: (v) {
                  p.years = v;
                  onChanged();
                }),
              ]),
              if (p.source.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF15181D),
                    borderRadius: BorderRadius.circular(10),
                    border: const BorderDirectional(start: BorderSide(color: Lux.goldDeep, width: 3)),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('من المستند', style: TextStyle(color: Lux.gold, fontSize: 12, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    SelectableText(p.source, style: const TextStyle(color: Lux.muted, height: 1.7, fontSize: 13.5)),
                  ]),
                ),
              ],
              const SizedBox(height: 14),
              Text('دفوع مقترحة من مكتبتك', style: const TextStyle(color: Lux.goldLight, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              if (matches.isEmpty)
                const Text('لا يوجد دفع مطابق في المكتبة. اكتب الرد، أو استعن بالذكاء الاصطناعي إن كان مفعّلاً.',
                    style: TextStyle(color: Lux.faint, fontSize: 13))
              else
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final m in matches)
                    ActionChip(
                      backgroundColor: Lux.cardHi,
                      side: BorderSide(color: p.defenseIds.contains(m.defense.id) ? Lux.gold : Lux.line),
                      avatar: Icon(p.defenseIds.contains(m.defense.id) ? Icons.check_circle : Icons.add_circle_outline,
                          size: 18, color: Lux.gold),
                      label: Text(m.defense.title, style: const TextStyle(color: Lux.ivory)),
                      tooltip: m.defense.note.isEmpty ? 'كلمات مطابقة: ${m.hits.join('، ')}' : m.defense.note,
                      onPressed: () => onApply(m.defense),
                    ),
                ]),
              _RefsPanel(p: p, onInsert: (paras) {
                p.response = [...p.response, ...paras];
                onRefresh();
              }),
              const SizedBox(height: 16),
              LuxField(
                label: switch (kind) {
                  MemoKind.petitionReply => 'نعي الطاعن كما يُكتب في المذكرة',
                  MemoKind.expertReply => 'تمهيد الوجه (اختياري)',
                  _ => 'ما قضى به الحكم في هذه الجزئية (اختياري)',
                },
                hint: kind == MemoKind.petitionReply ? 'ينعى الطاعن على قرار اللجنة …' : null,
                value: p.claim,
                lines: 3,
                onChanged: (v) {
                  p.claim = v;
                  onChanged();
                },
              ),
              const SizedBox(height: 14),
              LuxField(
                label: kind.isJudgment ? 'التعقيب وبيان وجه المخالفة (افصل بين الفقرات بسطر فارغ)' : 'الرد (افصل بين الفقرات بسطر فارغ)',
                hint: kind.isJudgment ? 'أقام الحكم قضاءه على … في حين أن الثابت من الأوراق …' : 'وهذا النعي مردود عليه ، ذلك أن الثابت من الأوراق …',
                helper: 'لإبراز عبارة ضعها بين نجمتين: **هكذا**. و«وهذا النعي مردود عليه» تُبرز تلقائياً.',
                value: parasToText(p.response),
                lines: 8,
                onChanged: (v) {
                  p.response = textToParas(v);
                  onChanged();
                },
              ),
              const SizedBox(height: 14),
              LuxField(
                label: kind == MemoKind.petitionReply ? 'الخلاصة (فارغة = العبارة الافتراضية)' : 'الخلاصة (اختيارية)',
                value: p.conclusion,
                lines: 2,
                onChanged: (v) {
                  p.conclusion = v;
                  onChanged();
                },
              ),
              const SizedBox(height: 14),
              Row(children: [
                OutlinedButton.icon(
                  onPressed: onAi,
                  icon: const Icon(Icons.auto_awesome_outlined),
                  label: Text(kind.isJudgment ? 'صياغة التعقيب بالذكاء الاصطناعي' : 'صياغة الرد بالذكاء الاصطناعي'),
                ),
                const SizedBox(width: 10),
                TextButton.icon(onPressed: onSaveToLibrary, icon: const Icon(Icons.bookmark_add_outlined), label: const Text('حفظ كدفع في المكتبة')),
              ]),
            ]),
          ),
      ]),
    );
  }
}

// ───────────── ٤) الوقائع والطلبات ─────────────

class _FactsStep extends StatefulWidget {
  const _FactsStep({required this.s});
  final _CaseScreenState s;
  @override
  State<_FactsStep> createState() => _FactsStepState();
}

class _FactsStepState extends State<_FactsStep> {
  CaseFile get c => widget.s.c;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final ph = app.phrases;
    final isExpert = c.kind == MemoKind.expertReply;
    final table = c.decisionTable;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionLabel('الوقائع',
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (app.ai != null)
              OutlinedButton.icon(
                onPressed: () async {
                  if (c.facts.isNotEmpty &&
                      !await confirm(context, 'استبدال الوقائع؟', 'ستُستبدل فقرات الوقائع الحالية بصياغة جديدة من المستند.',
                          ok: 'استبدال')) {
                    return;
                  }
                  if (!context.mounted) return;
                  try {
                    final f = await withBusy(context, 'يصوغ الذكاء الاصطناعي الوقائع من المستند…',
                        () => app.ai!.draftFacts(c, anonymize: app.settings.anonymize));
                    c.facts = f.map(fixTanween).toList();
                    widget.s.changed(rebuild: true);
                  } catch (e) {
                    if (context.mounted) toast(context, e.toString(), error: true);
                  }
                },
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('صياغة الوقائع بالذكاء الاصطناعي'),
              ),
            if (c.kind == MemoKind.petitionReply) ...[
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () {
                  c.facts = defaultFacts(c, ph);
                  c.decisionAfterTable = defaultAfterTable(c, ph);
                  widget.s.changed(rebuild: true);
                },
                icon: const Icon(Icons.auto_fix_high_outlined),
                label: const Text('الصياغة الافتتاحية المعتادة'),
              ),
            ],
          ])),
      LuxCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          LuxField(
            label: 'الوقائع قبل جدول القرار (فقرة لكل سطر فارغ)',
            value: parasToText(c.facts),
            lines: 5,
            helper: switch (c.kind) {
              MemoKind.petitionReply => 'إن تركتها فارغة تُكتب الافتتاحية المعتادة من بيانات اللجنة تلقائياً.',
              MemoKind.appeal => 'إن تركتها فارغة تُكتب فقرة افتتاحية عن إقامة الدعوى، ثم بيانات الحكم ومنطوقه تلقائياً.',
              _ => 'بيانات الحكم ومنطوقه وأسبابه تُكتب بعد الوقائع تلقائياً من خطوة «بيانات الدعوى».',
            },
            onChanged: (v) {
              c.facts = textToParas(v);
              widget.s.changed();
            },
          ),
          const SizedBox(height: 16),
          Row(children: [
            const Text('جدول القرار', style: TextStyle(color: Lux.goldLight, fontWeight: FontWeight.w700)),
            const SizedBox(width: 10),
            const Text('(يُكتب المبلغ بالحروف تلقائياً)', style: TextStyle(color: Lux.faint, fontSize: 12)),
            const Spacer(),
            if (table == null)
              TextButton.icon(
                onPressed: () {
                  c.decisionTable = TableData(headers: ['السنة', 'صافي الربح', 'بالحروف'], rows: [['', '', '']]);
                  widget.s.changed(rebuild: true);
                },
                icon: const Icon(Icons.table_chart_outlined),
                label: const Text('إضافة جدول'),
              )
            else ...[
              TextButton.icon(
                onPressed: () {
                  table.rows.add(List.filled(table.headers.length, ''));
                  widget.s.changed(rebuild: true);
                },
                icon: const Icon(Icons.add),
                label: const Text('صف'),
              ),
              TextButton.icon(
                onPressed: () {
                  c.decisionTable = null;
                  widget.s.changed(rebuild: true);
                },
                icon: const Icon(Icons.delete_outline),
                label: const Text('حذف الجدول'),
              ),
            ],
          ]),
          if (table != null) ...[
            const SizedBox(height: 10),
            Row(children: [
              for (var k = 0; k < table.headers.length; k++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 10),
                    child: LuxField(label: 'عنوان العمود ${k + 1}', value: table.headers[k], onChanged: (v) {
                      table.headers[k] = v;
                      widget.s.changed();
                    }),
                  ),
                ),
            ]),
            for (var r = 0; r < table.rows.length; r++)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(children: [
                  for (var k = 0; k < table.headers.length; k++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 10),
                        child: LuxField(
                          label: table.headers[k],
                          value: k < table.rows[r].length ? table.rows[r][k] : '',
                          onChanged: (v) {
                            while (table.rows[r].length < table.headers.length) {
                              table.rows[r].add('');
                            }
                            table.rows[r][k] = v;
                            // تفقيط آلي: العمود الثاني رقم والأخير بالحروف
                            if (k == 1 && table.headers.length >= 3) {
                              final n = parseAmount(v);
                              table.rows[r][table.headers.length - 1] = n == null ? '' : '${numberToArabicWords(n)} جنيهاً';
                            }
                            widget.s.changed(rebuild: k == 1);
                          },
                        ),
                      ),
                    ),
                  IconButton(
                    onPressed: () {
                      table.rows.removeAt(r);
                      widget.s.changed(rebuild: true);
                    },
                    icon: const Icon(Icons.close, color: Lux.faint),
                  ),
                ]),
              ),
          ],
          const SizedBox(height: 16),
          LuxField(
            label: 'الوقائع بعد الجدول',
            value: parasToText(c.decisionAfterTable),
            lines: 3,
            onChanged: (v) {
              c.decisionAfterTable = textToParas(v);
              widget.s.changed();
            },
          ),
        ]),
      ),
      const SizedBox(height: 22),
      if (isExpert) ...[
        const SectionLabel('النتيجة النهائية لتقرير الخبير'),
        LuxCard(
          child: LuxField(
            label: 'نص النتيجة كما وردت بالتقرير',
            value: c.expertResult,
            lines: 4,
            onChanged: (v) {
              c.expertResult = v;
              widget.s.changed();
            },
          ),
        ),
      ] else if (c.kind != MemoKind.judgmentOpinion) ...[
        const SectionLabel('الناحية الشكلية'),
        LuxCard(
          child: LuxField(
            label: 'نص الناحية الشكلية',
            helper: c.kind == MemoKind.appeal
                ? 'فارغ = «صدر الحكم المطعون فيه بجلسة … والطعن مقام في الميعاد …». عدّله إن احتاج.'
                : 'فارغ = ترك الناحية الشكلية لتقدير المحكمة (الصياغة المعتادة). أدخل الدفع الشكلي هنا إن وُجد.',
            value: c.formalSection,
            lines: 3,
            onChanged: (v) {
              c.formalSection = v;
              widget.s.changed();
            },
          ),
        ),
      ],
      const SizedBox(height: 22),
      const SectionLabel('الخاتمة والطلبات'),
      LuxCard(
        child: Column(children: [
          LuxField(
            label: 'فقرات الخاتمة',
            helper: 'فارغة = خاتمة «ومن جماع ما تقدم …» المعتادة.',
            value: parasToText(c.closing),
            lines: 3,
            onChanged: (v) {
              c.closing = textToParas(v);
              widget.s.changed();
            },
          ),
          const SizedBox(height: 14),
          LuxField(
            label: c.kind == MemoKind.judgmentOpinion ? 'الرأي (بند في كل فقرة)' : 'الطلبات (طلب في كل فقرة)',
            helper: c.kind == MemoKind.judgmentOpinion
                ? 'فارغ = الرأي بالطعن على الحكم وطلب وقف تنفيذه. لعنوان مجموعة اكتب في أوله #.'
                : 'فارغة = الطلبات المعتادة. لعنوان مجموعة اكتب في أوله #، مثل: # أولاً – بصفة أصلية :',
            value: parasToText(c.requests),
            lines: 3,
            onChanged: (v) {
              c.requests = textToParas(v);
              widget.s.changed();
            },
          ),
        ]),
      ),
      const SizedBox(height: 22),
      widget.s.nextButton('التالي: المذكرة'),
    ]);
  }
}

// ───────────── ٥) المذكرة ─────────────

class _MemoStep extends StatefulWidget {
  const _MemoStep({required this.s});
  final _CaseScreenState s;
  @override
  State<_MemoStep> createState() => _MemoStepState();
}

class _MemoStepState extends State<_MemoStep> {
  CaseFile get c => widget.s.c;
  ExportResult? last;
  List<AiReviewItem>? review;

  Future<void> _review(AppState app, List<Block> blocks) async {
    final text = blocks.whereType<ParaBlock>().map((b) => b.text).join('\n');
    try {
      final r = await withBusy(context, 'يراجع الذكاء الاصطناعي المذكرة مراجعة قانونية…',
          () => app.ai!.reviewMemo(c, text, anonymize: app.settings.anonymize));
      setState(() => review = r);
      if (mounted && r.isEmpty) toast(context, 'لا ملاحظات من المراجعة.');
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
  }

  Future<void> _letter(AppState app, bool pdf) async {
    widget.s.saveNow();
    if (c.sltBranch.trim().isEmpty) {
      toast(context, 'حدّد فرع هيئة قضايا الدولة في «بيانات الدعوى» أولاً.', error: true);
      return;
    }
    try {
      final r = await withBusy(context, 'يُنشئ خطاب طلب الطعن…', () => exportLetter(app.storage, c, app.settings, app.phrases, pdf: pdf));
      setState(() => last = r);
      if (mounted) toast(context, r.pdfError ?? 'حُفظ الخطاب: ${r.docx.uri.pathSegments.last}', error: r.pdfError != null);
      app.refresh();
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
  }

  Future<void> _makeAppeal(AppState app) async {
    final ok = await confirm(context, 'إنشاء مذكرة الطعن؟',
        'تُنشأ مذكرة طعن جديدة بنفس بيانات الدعوى والحكم وأوجه التعقيب (أسباباً للطعن)، وتبقى مذكرة الرأي كما هي.',
        ok: 'إنشاء');
    if (!ok || !mounted) return;
    widget.s.saveNow();
    final n = app.newCaseFrom(c, MemoKind.appeal);
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => CaseScreen(caseId: n.id)));
  }

  Future<void> _export(bool pdf) async {
    final app = context.read<AppState>();
    widget.s.saveNow();
    try {
      final r = await withBusy(context, pdf ? 'يُنشئ ملف Word ثم يحوله إلى PDF…' : 'يُنشئ ملف Word…',
          () => exportMemo(app.storage, c, app.settings, app.phrases, pdf: pdf));
      setState(() => last = r);
      if (!mounted) return;
      if (r.pdfError != null) {
        toast(context, r.pdfError!, error: true);
      } else {
        toast(context, 'حُفظت المذكرة: ${r.docx.uri.pathSegments.last}');
      }
      app.refresh();
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final blocks = composeMemo(c, app.phrases);
    final issues = checkMemo(c, blocks);
    final hasTpl = app.storage.hasTemplate(c.kind);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        flex: 3,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionLabel('معاينة النص'),
          MemoPreview(c: c, blocks: blocks, letterhead: app.settings.letterhead, title: app.phrases.title(c.kind)),
        ]),
      ),
      const SizedBox(width: 24),
      SizedBox(
        width: 340,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SectionLabel('الإخراج'),
          LuxCard(
            highlight: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!hasTpl)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('القالب غير موجود. استورد حزمة البداية من الإعدادات.', style: TextStyle(color: Lux.danger)),
                ),
              FilledButton.icon(
                onPressed: hasTpl ? () => _export(false) : null,
                icon: const Icon(Icons.description_outlined),
                label: const Text('إنشاء ملف Word'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: hasTpl ? () => _export(true) : null,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('وورد + PDF'),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => openInSystem((app.storage.caseMemosDir(c)..createSync(recursive: true)).path),
                icon: const Icon(Icons.folder_open),
                label: const Text('فتح مجلد المذكرات'),
              ),
              if (last != null) ...[
                const Divider(),
                _FileRow(file: last!.docx, icon: Icons.description_outlined),
                if (last!.pdf != null) _FileRow(file: last!.pdf!, icon: Icons.picture_as_pdf_outlined),
              ],
              const SizedBox(height: 6),
              const Text('كل نسخة تُحفظ بإصدار جديد (v1، v2 …) ولا تُمحى النسخ السابقة.',
                  style: TextStyle(color: Lux.faint, fontSize: 12, height: 1.6)),
              if (hasTpl && c.kind.fallback != null && !app.storage.hasOwnTemplate(c.kind))
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('تُخرج على قالب الرد على تقرير الخبير بعنوان هذه المرحلة، لحين استيراد قالب خاص بها.',
                      style: TextStyle(color: Lux.faint, fontSize: 12, height: 1.6)),
                ),
            ]),
          ),
          if (c.kind.isJudgment) ...[
            const SizedBox(height: 12),
            LuxCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('خطاب طلب الطعن', style: TextStyle(fontFamily: Lux.heading, fontSize: 19)),
                const SizedBox(height: 4),
                Text(
                    'خطاب مختصر إلى هيئة قضايا الدولة – فرع ${c.sltBranch.isEmpty ? '…' : c.sltBranch}، يُرفق به مذكرة الرأي في الحكم.',
                    style: const TextStyle(color: Lux.muted, fontSize: 12.5, height: 1.6)),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: hasTpl ? () => _letter(app, false) : null,
                      icon: const Icon(Icons.mail_outline),
                      label: const Text('إنشاء الخطاب'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'الخطاب وورد + PDF',
                    onPressed: hasTpl ? () => _letter(app, true) : null,
                    icon: const Icon(Icons.picture_as_pdf_outlined, color: Lux.goldLight),
                  ),
                ]),
              ]),
            ),
          ],
          if (c.kind == MemoKind.judgmentOpinion) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _makeAppeal(app),
              icon: const Icon(Icons.gavel),
              label: const Text('إنشاء مذكرة الطعن من هذا الملف'),
            ),
          ],
          const SizedBox(height: 18),
          SectionLabel('مراجعة قانونية بالذكاء الاصطناعي',
              trailing: app.ai == null
                  ? null
                  : IconButton(
                      tooltip: 'مراجعة',
                      onPressed: () => _review(app, blocks),
                      icon: const Icon(Icons.fact_check_outlined, color: Lux.goldLight))),
          LuxCard(
            child: app.ai == null
                ? const Text('فعّل الذكاء الاصطناعي من الإعدادات لمراجعة المذكرة قبل التوقيع.',
                    style: TextStyle(color: Lux.faint, height: 1.6))
                : review == null
                    ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        const Text('يراجع الهيكل، وترتيب الدفوع، واتساق الأرقام والتواريخ، والمواد غير الموثقة، والصياغة.',
                            style: TextStyle(color: Lux.muted, height: 1.6, fontSize: 13)),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => _review(app, blocks),
                          icon: const Icon(Icons.fact_check_outlined),
                          label: const Text('راجع المذكرة'),
                        ),
                      ])
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (review!.isEmpty) const Text('لا ملاحظات.', style: TextStyle(color: Lux.ok)),
                        for (final r in review!)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Chip2(r.level, color: r.major ? Lux.danger : Lux.goldLight),
                                const SizedBox(width: 8),
                                Expanded(child: Text(r.where, style: const TextStyle(color: Lux.muted, fontSize: 12.5))),
                              ]),
                              const SizedBox(height: 4),
                              SelectableText(r.issue, style: const TextStyle(height: 1.6, fontSize: 13.5)),
                              if (r.fix.trim().isNotEmpty)
                                SelectableText('المقترح: ${r.fix}',
                                    style: const TextStyle(height: 1.6, fontSize: 13, color: Lux.goldLight)),
                            ]),
                          ),
                      ]),
          ),
          const SizedBox(height: 18),
          const SectionLabel('فحص قبل الإخراج'),
          LuxCard(
            child: issues.isEmpty
                ? const Row(children: [
                    Icon(Icons.verified_outlined, color: Lux.ok),
                    SizedBox(width: 8),
                    Expanded(child: Text('لا ملاحظات. راجع المبالغ والتواريخ بالمستندات قبل التوقيع.', style: TextStyle(height: 1.6))),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final i in issues)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Icon(Icons.error_outline, color: Lux.danger, size: 18),
                          const SizedBox(width: 8),
                          Expanded(child: Text(i, style: const TextStyle(height: 1.6, fontSize: 13.5))),
                        ]),
                      ),
                  ]),
          ),
        ]),
      ),
    ]);
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.file, required this.icon});
  final File file;
  final IconData icon;
  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        leading: Icon(icon, color: Lux.gold),
        title: Text(file.uri.pathSegments.last, style: const TextStyle(fontSize: 13)),
        trailing: const Icon(Icons.open_in_new, size: 18, color: Lux.muted),
        onTap: () => openInSystem(file.path),
      );
}

/// مقاطع من مذكراتك السابقة الأقرب إلى الوجه.
class _RefsPanel extends StatefulWidget {
  const _RefsPanel({required this.p, required this.onInsert});
  final DisputePoint p;
  final void Function(List<String>) onInsert;
  @override
  State<_RefsPanel> createState() => _RefsPanelState();
}

class _RefsPanelState extends State<_RefsPanel> {
  int? open;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.refs.sections.isEmpty) return const SizedBox.shrink();
    final hits = app.refs.search('${widget.p.title} ${widget.p.title} ${widget.p.claim} ${widget.p.source}', top: 3);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('من مذكراتك السابقة', style: TextStyle(color: Lux.goldLight, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (hits.isEmpty)
          const Text('لا يوجد مقطع قريب في مرجع المذكرات.', style: TextStyle(color: Lux.faint, fontSize: 13))
        else
          for (var i = 0; i < hits.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: const Color(0xFF15181D), borderRadius: BorderRadius.circular(10), border: Border.all(color: Lux.line)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.history_edu_outlined, color: Lux.gold),
                  title: Text(hits[i].section.heading, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: Text(hits[i].section.file, style: const TextStyle(color: Lux.faint, fontSize: 11.5)),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    TextButton(
                      onPressed: () {
                        widget.onInsert(hits[i].section.paragraphs);
                        toast(context, 'أُدرج المقطع في الرد. عدّل الوقائع والمبالغ لتطابق هذه الدعوى.');
                      },
                      child: const Text('إدراج في الرد'),
                    ),
                    IconButton(
                      onPressed: () => setState(() => open = open == i ? null : i),
                      icon: Icon(open == i ? Icons.expand_less : Icons.expand_more, color: Lux.muted),
                    ),
                  ]),
                ),
                if (open == i)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: SelectableText(hits[i].section.body, style: const TextStyle(color: Lux.muted, height: 1.8, fontSize: 13.5)),
                  ),
              ]),
            ),
      ]),
    );
  }
}

// ───── ميعاد الطعن ─────

/// يحسب آخر موعد تقديري للطعن: ستون يوماً من تاريخ جلسة الحكم (للتحقق دائماً).
class _Deadline extends StatelessWidget {
  const _Deadline({required this.session});
  final String session;

  static DateTime? parse(String s) {
    final m = RegExp(r'(\d{1,2})\s*/\s*(\d{1,2})\s*/\s*(\d{4})').firstMatch(toWesternDigits(s));
    if (m == null) return null;
    final d = int.parse(m.group(1)!), mo = int.parse(m.group(2)!), y = int.parse(m.group(3)!);
    if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
    return DateTime(y, mo, d);
  }

  @override
  Widget build(BuildContext context) {
    final d = parse(session);
    if (d == null) {
      return const Text('أدخل تاريخ جلسة الحكم (يوم/شهر/سنة) ليظهر آخر موعد تقديري للطعن.',
          style: TextStyle(color: Lux.faint, fontSize: 12.5));
    }
    final last = d.add(const Duration(days: 60));
    final today = DateTime.now();
    final left = DateTime(last.year, last.month, last.day).difference(DateTime(today.year, today.month, today.day)).inDays;
    String two(int x) => x.toString().padLeft(2, '0');
    final color = left < 0 ? Lux.danger : (left <= 10 ? Lux.goldLight : Lux.ok);
    return Row(children: [
      Icon(Icons.event_outlined, size: 18, color: color),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          'آخر موعد تقديري للطعن: ${two(last.day)}/${two(last.month)}/${last.year} '
          '(${left < 0 ? 'انقضى منذ ${-left} يوماً' : 'باقٍ $left يوماً'}) — ستون يوماً من تاريخ الحكم، ويُتحقق منه قبل الاعتماد.',
          style: TextStyle(color: color, fontSize: 12.5, height: 1.6),
        ),
      ),
    ]);
  }
}

// ───────────── ٦) المساعد الذكي ─────────────

class _ChatStep extends StatefulWidget {
  const _ChatStep({required this.s});
  final _CaseScreenState s;
  @override
  State<_ChatStep> createState() => _ChatStepState();
}

class _ChatStepState extends State<_ChatStep> {
  CaseFile get c => widget.s.c;
  final _ctrl = TextEditingController();
  bool _busy = false;

  static const _suggestions = [
    'ما أقوى دفع شكلي يمكن إثارته في هذه الدعوى؟',
    'رتّب الأوجه من الأقوى إلى الأضعف مع السبب.',
    'ما المستندات التي أحتاج إرفاقها لدعم الرد؟',
    'اقترح صياغة أقوى للخاتمة.',
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send(AppState app, String q) async {
    q = q.trim();
    if (q.isEmpty || _busy) return;
    final history = List.of(c.chat);
    setState(() {
      c.chat.add(ChatMsg(fromUser: true, text: q));
      _busy = true;
      _ctrl.clear();
    });
    widget.s.changed();
    try {
      final a = await app.ai!.chat(c, history, q, anonymize: app.settings.anonymize);
      if (!mounted) return;
      setState(() => c.chat.add(ChatMsg(fromUser: false, text: fixTanween(a))));
      widget.s.changed();
    } catch (e) {
      if (mounted) toast(context, e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.ai == null) {
      return const EmptyState(
        icon: Icons.auto_awesome_outlined,
        title: 'المساعد الذكي غير مفعّل',
        text: 'فعّل الذكاء الاصطناعي وأضف مفتاحك من الإعدادات، ثم اسأله عن الدعوى: الدفوع الأقوى، الثغرات، الصياغة، والمستندات اللازمة.',
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionLabel('اسأل عن هذه الدعوى',
          trailing: c.chat.isEmpty
              ? null
              : TextButton.icon(
                  onPressed: () async {
                    if (await confirm(context, 'مسح المحادثة؟', 'تُحذف محادثة هذه الدعوى من جهازك.', ok: 'مسح', danger: true)) {
                      setState(() => c.chat.clear());
                      widget.s.changed();
                    }
                  },
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: const Text('مسح المحادثة'),
                )),
      Text(
          app.settings.anonymize
              ? 'يطّلع المساعد على بيانات الدعوى ونص المستند بعد إخفاء اسم الطاعن والأرقام المعرِّفة. تُحفظ المحادثة على جهازك.'
              : 'تنبيه: إخفاء البيانات مغلق من الإعدادات. تُحفظ المحادثة على جهازك.',
          style: const TextStyle(color: Lux.faint, fontSize: 12.5)),
      const SizedBox(height: 14),
      if (c.chat.isEmpty)
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final q in _suggestions)
            ActionChip(
              backgroundColor: Lux.cardHi,
              side: const BorderSide(color: Lux.line),
              avatar: const Icon(Icons.lightbulb_outline, size: 18, color: Lux.gold),
              label: Text(q, style: const TextStyle(color: Lux.ivory)),
              onPressed: () => _send(app, q),
            ),
        ]),
      for (final m in c.chat)
        Align(
          alignment: m.fromUser ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 820),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: m.fromUser ? const Color(0xFF2A2416) : Lux.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: m.fromUser ? Lux.goldDeep : Lux.line),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.fromUser ? 'أنت' : 'المساعد',
                  style: TextStyle(color: m.fromUser ? Lux.goldLight : Lux.gold, fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              SelectableText(m.text, style: const TextStyle(height: 1.8, fontSize: 14.5)),
            ]),
          ),
        ),
      if (_busy)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Lux.gold)),
            SizedBox(width: 10),
            Text('يفكر المساعد…', style: TextStyle(color: Lux.muted)),
          ]),
        ),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.enter, control: true): () => _send(app, _ctrl.text),
            },
            child: TextField(
              controller: _ctrl,
              minLines: 1,
              maxLines: 5,
              textInputAction: TextInputAction.newline,
              decoration: const InputDecoration(hintText: 'اكتب سؤالك… (Ctrl+Enter للإرسال)'),
            ),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton.icon(
          onPressed: _busy ? null : () => _send(app, _ctrl.text),
          icon: const Icon(Icons.send),
          label: const Text('إرسال'),
        ),
      ]),
    ]);
  }
}
