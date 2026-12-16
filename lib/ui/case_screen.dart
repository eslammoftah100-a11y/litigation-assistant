import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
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

  static const steps = ['بيانات الدعوى', 'المستند', 'الأوجه والدفوع', 'الوقائع والطلبات', 'المذكرة'];

  @override
  void initState() {
    super.initState();
    c = context.read<AppState>().cases.firstWhere((x) => x.id == widget.caseId);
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
        _ => _MemoStep(s: this),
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
      const SizedBox(height: 22),
      Row(children: [
        const Icon(Icons.lock_outline, size: 16, color: Lux.faint),
        const SizedBox(width: 6),
        Expanded(
          child: Text('تُحفظ تلقائياً في مجلد الدعوى على جهازك: ${context.read<AppState>().storage.caseDir(c).path}',
              style: const TextStyle(color: Lux.faint, fontSize: 12)),
        ),
        s.nextButton('التالي: المستند'),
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
      dialogTitle: 'اختر ${c.kind == MemoKind.expertReply ? 'تقرير الخبير' : 'عريضة الدعوى'}',
      type: FileType.custom,
      allowedExtensions: ['docx', 'txt', 'pdf'],
    );
    final path = r?.path;
    if (path == null || !mounted) return;
    try {
      final text = readDocumentText(File(path));
      final app = context.read<AppState>();
      app.storage.addDocument(c, File(path));
      c.sourceText = text;
      widget.s.changed(rebuild: true);
      if (mounted) toast(context, 'قُرئ المستند (${text.split(RegExp(r'\s+')).length} كلمة) وحُفظت نسخة في مجلد الدعوى.');
    } on DocReadException catch (e) {
      if (mounted) toast(context, e.message, error: true);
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
    final what = c.kind == MemoKind.expertReply ? 'تقرير الخبير' : 'عريضة الدعوى';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionLabel('أضف $what'),
      LuxCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            FilledButton.icon(onPressed: _pick, icon: const Icon(Icons.upload_file), label: const Text('إضافة ملف Word أو نص')),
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
          const Text('ملفات PDF المصوّرة تُضاف في نسخة لاحقة؛ انسخ نصها هنا مؤقتاً.',
              style: TextStyle(color: Lux.faint, fontSize: 12)),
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
              const Text('يقرأ العناوين المرتبة وأفعال النعي والمبالغ، ويقترح لكل وجه دفعاً من مكتبتك. لا يخرج شيء من جهازك.',
                  style: TextStyle(color: Lux.muted, height: 1.6)),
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
      widget.s.nextButton('التالي: الأوجه والدفوع'),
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
      SectionLabel(c.kind == MemoKind.expertReply ? 'أوجه الرد على تقرير الخبير' : 'أوجه النعي والرد عليها',
          trailing: FilledButton.icon(
            onPressed: () {
              c.points.add(DisputePoint(title: 'وجه جديد'));
              open = c.points.length - 1;
              _rebuild();
            },
            icon: const Icon(Icons.add),
            label: const Text('إضافة وجه'),
          )),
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
                child: Text(kind == MemoKind.expertReply ? p.title : 'بشأن ${p.title}',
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
                LuxField(label: 'عنوان الوجه (بعد «بشأن»)', value: p.title, width: 520, onChanged: (v) {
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
                label: kind == MemoKind.expertReply ? 'تمهيد الوجه (اختياري)' : 'نعي الطاعن كما يُكتب في المذكرة',
                hint: 'ينعى الطاعن على قرار اللجنة …',
                value: p.claim,
                lines: 3,
                onChanged: (v) {
                  p.claim = v;
                  onChanged();
                },
              ),
              const SizedBox(height: 14),
              LuxField(
                label: 'الرد (افصل بين الفقرات بسطر فارغ)',
                hint: 'وهذا النعي مردود عليه ، ذلك أن الثابت من الأوراق …',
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
                label: 'الخلاصة (فارغة = العبارة الافتراضية)',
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
                  label: const Text('صياغة الرد بالذكاء الاصطناعي'),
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
          trailing: TextButton.icon(
            onPressed: () {
              c.facts = defaultFacts(c, ph);
              c.decisionAfterTable = defaultAfterTable(c, ph);
              widget.s.changed(rebuild: true);
            },
            icon: const Icon(Icons.auto_fix_high_outlined),
            label: const Text('الصياغة الافتتاحية المعتادة'),
          )),
      LuxCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          LuxField(
            label: 'الوقائع قبل جدول القرار (فقرة لكل سطر فارغ)',
            value: parasToText(c.facts),
            lines: 5,
            helper: isExpert ? null : 'إن تركتها فارغة تُكتب الافتتاحية المعتادة من بيانات اللجنة تلقائياً.',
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
      ] else ...[
        const SectionLabel('الناحية الشكلية'),
        LuxCard(
          child: LuxField(
            label: 'نص الناحية الشكلية',
            helper: 'فارغ = ترك الناحية الشكلية لتقدير المحكمة (الصياغة المعتادة). أدخل الدفع الشكلي هنا إن وُجد.',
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
            label: 'الطلبات (طلب في كل فقرة)',
            helper: 'فارغة = الطلبات المعتادة. لعنوان مجموعة اكتب في أوله #، مثل: # أولاً – بصفة أصلية :',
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
          MemoPreview(c: c, blocks: blocks, letterhead: app.settings.letterhead),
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
