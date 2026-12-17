import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../core/agenda.dart';
import '../core/doc_reader.dart';
import '../core/exporter.dart';
import '../core/models.dart';
import 'case_screen.dart';
import 'common.dart';
import 'lawsuits_screen.dart';
import 'theme.dart';

/// ملف الدعوى: البيانات والحالة، الجلسات والمراحل، المرفقات، المذكرات.
class LawsuitScreen extends StatefulWidget {
  const LawsuitScreen({super.key, required this.lawsuitId, this.initialTab = 0});
  final String lawsuitId;
  final int initialTab;
  @override
  State<LawsuitScreen> createState() => _LawsuitScreenState();
}

class _LawsuitScreenState extends State<LawsuitScreen> {
  late Lawsuit l;
  late int tab = widget.initialTab;
  Timer? _save;
  int _rev = 0;

  static const tabs = ['البيانات والحالة', 'الجلسات والمراحل', 'المرفقات', 'المذكرات'];

  @override
  void initState() {
    super.initState();
    l = context.read<AppState>().lawsuits.firstWhere((x) => x.id == widget.lawsuitId);
  }

  @override
  void dispose() {
    if (_save?.isActive ?? false) {
      _save!.cancel();
      context.read<AppState>().saveLawsuit(l);
    }
    super.dispose();
  }

  void changed({bool rebuild = false}) {
    _save?.cancel();
    _save = Timer(const Duration(milliseconds: 600), () => context.read<AppState>().saveLawsuit(l));
    if (rebuild) setState(() => _rev++);
  }

  void saveNow() {
    _save?.cancel();
    context.read<AppState>().saveLawsuit(l);
  }

  /// يعيد بناء الصفحة بعد تغيير من حوار أو شاشة أخرى.
  void bump() {
    if (mounted) setState(() => _rev++);
  }

  Future<void> _changeStatus() async {
    var s = l.status;
    final date = TextEditingController(text: formatDmy(DateTime.now()));
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          backgroundColor: Lux.panel,
          title: const Text('تحديث حالة الدعوى'),
          content: SizedBox(
            width: 460,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<LawsuitStatus>(
                initialValue: s,
                dropdownColor: Lux.panel,
                decoration: const InputDecoration(labelText: 'الحالة الجديدة'),
                items: [for (final x in LawsuitStatus.values) DropdownMenuItem(value: x, child: Text(x.label))],
                onChanged: (v) => set(() => s = v ?? s),
              ),
              const SizedBox(height: 14),
              TextField(controller: date, decoration: const InputDecoration(labelText: 'التاريخ', hintText: 'يوم/شهر/سنة')),
              const SizedBox(height: 14),
              TextField(controller: note, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظة (اختيارية)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    l.moveTo(s, date: date.text.trim(), note: note.text.trim());
    if (s == LawsuitStatus.judged && l.judgmentSession.isEmpty) l.judgmentSession = date.text.trim();
    if (s == LawsuitStatus.supremeJudged && l.supremeJudgmentDate.isEmpty) l.supremeJudgmentDate = date.text.trim();
    saveNow();
    setState(() => _rev++);
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AppState>();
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
              GoldTitle(l.displayName, size: 28),
              const SizedBox(width: 14),
              InkWell(
                onTap: _changeStatus,
                borderRadius: BorderRadius.circular(20),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Chip2(l.status.label, color: statusColor(l.status)),
                  Icon(Icons.arrow_drop_down, color: statusColor(l.status)),
                ]),
              ),
              const Spacer(),
              if (l.plaintiff.isNotEmpty) Text(l.plaintiff, style: const TextStyle(color: Lux.muted)),
              const SizedBox(width: 10),
              IconButton(
                tooltip: 'فتح مجلد الدعوى',
                onPressed: () => openInSystem((context.read<AppState>().storage.lawsuitDir(l)..createSync(recursive: true)).path),
                icon: const Icon(Icons.folder_open, color: Lux.muted),
              ),
              IconButton(
                tooltip: 'حذف الدعوى',
                onPressed: () async {
                  final app = context.read<AppState>();
                  if (await confirm(context, 'حذف الدعوى؟',
                      'سيُحذف ملف «${l.displayName}» بكل مرفقاته ومذكراته من جهازك، ولا يمكن استرجاعه.',
                      ok: 'حذف نهائياً', danger: true)) {
                    _save?.cancel();
                    app.deleteLawsuit(l);
                    if (context.mounted) Navigator.pop(context);
                  }
                },
                icon: const Icon(Icons.delete_outline, color: Lux.faint),
              ),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => tab = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: tab == i ? Lux.gold : Colors.transparent, width: 2.5))),
                      child: Center(
                        child: Text(tabs[i],
                            style: TextStyle(
                                color: tab == i ? Lux.ivory : Lux.muted, fontWeight: tab == i ? FontWeight.w700 : FontWeight.w500)),
                      ),
                    ),
                  ),
                ),
            ]),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(36, 26, 36, 40),
            child: KeyedSubtree(
              key: ValueKey('$tab-$_rev'),
              child: switch (tab) {
                0 => _DataTab(s: this),
                1 => _TimelineTab(s: this),
                2 => _AttachmentsTab(s: this),
                _ => _MemosTab(s: this),
              },
            ),
          ),
        ),
      ]),
    );
  }
}

// ───────────── البيانات والحالة ─────────────

class _DataTab extends StatelessWidget {
  const _DataTab({required this.s});
  final _LawsuitScreenState s;

  @override
  Widget build(BuildContext context) {
    final l = s.l;
    Widget f(String label, String v, void Function(String) set, {double w = 260, String? hint, int lines = 1}) =>
        LuxField(label: label, value: v, width: w, hint: hint, lines: lines, onChanged: (x) {
          set(x);
          s.changed();
        });
    final deadline = appealDeadline(l);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionLabel('بيانات الدعوى'),
      LuxCard(
        child: Wrap(spacing: 16, runSpacing: 16, children: [
          f('اسم الطاعن (الممول)', l.plaintiff, (x) => l.plaintiff = x, w: 420),
          f('رقم الدعوى', l.caseNo, (x) => l.caseNo = x, w: 160),
          f('السنة القضائية', l.caseYear, (x) => l.caseYear = x, w: 140, hint: 'مثل 27'),
          f('المحكمة', l.court, (x) => l.court = x, w: 320),
          f('الدائرة', l.circuit, (x) => l.circuit = x, w: 240),
          f('تاريخ إقامة الدعوى', l.filedOn, (x) => l.filedOn = x, w: 180, hint: 'يوم/شهر/سنة'),
          f('رقم التسجيل', l.regNo, (x) => l.regNo = x, w: 200),
          f('سنوات النزاع', l.years, (x) => l.years = x, w: 200, hint: '2020/2023'),
          f('نوع الضريبة', l.taxType, (x) => l.taxType = x, w: 220),
        ]),
      ),
      const SizedBox(height: 22),
      const SectionLabel('قرار لجنة الطعن'),
      LuxCard(
        child: Wrap(spacing: 16, runSpacing: 16, children: [
          f('اللجنة', l.committeeName, (x) => l.committeeName = x, w: 360),
          f('رقم الطعن', l.appealNo, (x) => l.appealNo = x, w: 160),
          f('سنة الطعن', l.appealYear, (x) => l.appealYear = x, w: 140),
          f('تاريخ جلسة القرار', l.sessionDate, (x) => l.sessionDate = x, w: 180),
        ]),
      ),
      const SizedBox(height: 22),
      const SectionLabel('الحكم'),
      LuxCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 16, runSpacing: 16, children: [
            f('جلسة الحكم', l.judgmentSession, (x) => l.judgmentSession = x, w: 180, hint: 'يوم/شهر/سنة'),
            SizedBox(
              width: 240,
              child: DropdownButtonFormField<String>(
                initialValue: ['', 'لصالح المصلحة', 'ضد المصلحة', 'لصالح المصلحة جزئياً'].contains(l.judgmentResult) ? l.judgmentResult : '',
                dropdownColor: Lux.panel,
                decoration: const InputDecoration(labelText: 'نتيجة الحكم'),
                items: const [
                  DropdownMenuItem(value: '', child: Text('—')),
                  DropdownMenuItem(value: 'لصالح المصلحة', child: Text('لصالح المصلحة')),
                  DropdownMenuItem(value: 'ضد المصلحة', child: Text('ضد المصلحة')),
                  DropdownMenuItem(value: 'لصالح المصلحة جزئياً', child: Text('لصالح المصلحة جزئياً')),
                ],
                onChanged: (v) {
                  l.judgmentResult = v ?? '';
                  s.changed();
                },
              ),
            ),
            BranchField(
              value: l.sltBranch,
              width: 400,
              onChanged: (v) {
                l.sltBranch = v;
                s.changed();
              },
            ),
          ]),
          if (deadline != null) ...[
            const SizedBox(height: 10),
            Text('آخر موعد تقديري للطعن: ${formatDmy(deadline)} — ستون يوماً من تاريخ الحكم، ويُتحقق منه قبل الاعتماد.',
                style: const TextStyle(color: Lux.goldLight, fontSize: 12.5)),
          ],
          const SizedBox(height: 14),
          f('منطوق الحكم', l.judgmentOperative, (x) => l.judgmentOperative = x, w: 1000, lines: 3),
        ]),
      ),
      const SizedBox(height: 22),
      const SectionLabel('الطعن أمام المحكمة الإدارية العليا'),
      LuxCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 16, runSpacing: 16, children: [
            f('رقم الطعن', l.supremeAppealNo, (x) => l.supremeAppealNo = x, w: 160),
            f('السنة القضائية', l.supremeAppealYear, (x) => l.supremeAppealYear = x, w: 140),
            f('تاريخ الحكم في الطعن', l.supremeJudgmentDate, (x) => l.supremeJudgmentDate = x, w: 200),
          ]),
          const SizedBox(height: 14),
          f('منطوق الحكم في الطعن', l.supremeOperative, (x) => l.supremeOperative = x, w: 1000, lines: 2),
        ]),
      ),
      const SizedBox(height: 22),
      const SectionLabel('ملاحظات'),
      LuxCard(child: f('ملاحظات على الدعوى', l.notes, (x) => l.notes = x, w: 1000, lines: 4)),
    ]);
  }
}

// ───────────── الجلسات والمراحل ─────────────

class _TimelineTab extends StatelessWidget {
  const _TimelineTab({required this.s});
  final _LawsuitScreenState s;

  Future<void> _editSession(BuildContext context, SessionEntry? e) async {
    final l = s.l;
    final date = TextEditingController(text: e?.date ?? '');
    final dec = TextEditingController(text: e?.decision ?? '');
    final note = TextEditingController(text: e?.note ?? '');
    var next = e == null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          backgroundColor: Lux.panel,
          title: Text(e == null ? 'إضافة جلسة' : 'تعديل الجلسة'),
          content: SizedBox(
            width: 480,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: date, decoration: const InputDecoration(labelText: 'تاريخ الجلسة', hintText: 'يوم/شهر/سنة')),
              const SizedBox(height: 12),
              TextField(
                  controller: dec,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'قرار الجلسة', hintText: 'للاطلاع والمذكرات / الإحالة للخبراء / حجز للحكم …')),
              const SizedBox(height: 12),
              TextField(controller: note, decoration: const InputDecoration(labelText: 'ملاحظة')),
              if (e == null)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: next,
                  onChanged: (v) => set(() => next = v ?? false),
                  title: const Text('اجعلها الجلسة القادمة'),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok != true || date.text.trim().isEmpty) return;
    if (e == null) {
      l.sessions.add(SessionEntry(date: date.text.trim(), decision: dec.text.trim(), note: note.text.trim()));
      if (next) l.nextSession = date.text.trim();
      if (l.status == LawsuitStatus.filed) l.moveTo(LawsuitStatus.inSessions, date: date.text.trim());
    } else {
      e
        ..date = date.text.trim()
        ..decision = dec.text.trim()
        ..note = note.text.trim();
    }
    l.sessions.sort((a, b) => (parseDmy(a.date) ?? DateTime(1900)).compareTo(parseDmy(b.date) ?? DateTime(1900)));
    s.saveNow();
    s.bump();
  }

  @override
  Widget build(BuildContext context) {
    final l = s.l;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionLabel('الجلسات',
          trailing: FilledButton.icon(
              onPressed: () => _editSession(context, null), icon: const Icon(Icons.add), label: const Text('إضافة جلسة'))),
      LuxCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            LuxField(
              label: 'الجلسة القادمة',
              value: l.nextSession,
              width: 220,
              hint: 'يوم/شهر/سنة',
              onChanged: (v) {
                l.nextSession = v;
                s.changed();
              },
            ),
            const SizedBox(width: 16),
            if (parseDmy(l.nextSession) != null)
              Text(() {
                final d = parseDmy(l.nextSession)!;
                final n = DateTime.now();
                final left = d.difference(DateTime(n.year, n.month, n.day)).inDays;
                return left < 0 ? 'مضى موعدها منذ ${-left} يوماً؛ سجّل قرارها وحدّث الجلسة القادمة.' : 'باقٍ $left يوماً';
              }(), style: const TextStyle(color: Lux.goldLight)),
          ]),
          const SizedBox(height: 16),
          if (l.sessions.isEmpty)
            const Text('لا جلسات مسجلة بعد.', style: TextStyle(color: Lux.faint))
          else
            Table(
              columnWidths: const {0: FixedColumnWidth(140), 1: FlexColumnWidth(3), 2: FlexColumnWidth(2), 3: FixedColumnWidth(96)},
              border: const TableBorder(horizontalInside: BorderSide(color: Lux.line)),
              children: [
                const TableRow(children: [
                  Padding(padding: EdgeInsets.all(8), child: Text('التاريخ', style: TextStyle(color: Lux.goldLight))),
                  Padding(padding: EdgeInsets.all(8), child: Text('القرار', style: TextStyle(color: Lux.goldLight))),
                  Padding(padding: EdgeInsets.all(8), child: Text('ملاحظة', style: TextStyle(color: Lux.goldLight))),
                  SizedBox(),
                ]),
                for (final e in l.sessions.reversed)
                  TableRow(children: [
                    Padding(padding: const EdgeInsets.all(8), child: Text('\u200E${e.date}\u200E')),
                    Padding(padding: const EdgeInsets.all(8), child: Text(e.decision)),
                    Padding(padding: const EdgeInsets.all(8), child: Text(e.note, style: const TextStyle(color: Lux.muted))),
                    Row(children: [
                      IconButton(
                          tooltip: 'تعديل',
                          onPressed: () => _editSession(context, e),
                          icon: const Icon(Icons.edit_outlined, size: 18, color: Lux.muted)),
                      IconButton(
                        tooltip: 'حذف',
                        onPressed: () async {
                          if (await confirm(context, 'حذف الجلسة؟', 'تُحذف جلسة ${e.date} من السجل.', ok: 'حذف', danger: true)) {
                            l.sessions.remove(e);
                            s.saveNow();
                            s.bump();
                          }
                        },
                        icon: const Icon(Icons.delete_outline, size: 18, color: Lux.faint),
                      ),
                    ]),
                  ]),
              ],
            ),
        ]),
      ),
      const SizedBox(height: 22),
      SectionLabel('مراحل الدعوى',
          trailing: OutlinedButton.icon(onPressed: s._changeStatus, icon: const Icon(Icons.flag_outlined), label: const Text('تحديث الحالة'))),
      LuxCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final st in LawsuitStatus.values)
            _StageRow(
              status: st,
              reached: st == l.status || l.events.any((e) => e.status == st),
              current: st == l.status,
              event: l.events.lastWhere((e) => e.status == st, orElse: () => TimelineEvent(status: st, date: '', note: '', at: DateTime(1))),
            ),
        ]),
      ),
    ]);
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow({required this.status, required this.reached, required this.current, required this.event});
  final LawsuitStatus status;
  final bool reached, current;
  final TimelineEvent event;

  @override
  Widget build(BuildContext context) {
    final has = event.at.year > 1;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 30,
          child: Column(children: [
            Container(
              width: 16,
              height: 16,
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: reached ? Lux.goldGradient : null,
                border: Border.all(color: reached ? Lux.gold : Lux.line, width: 2),
              ),
            ),
            if (status != LawsuitStatus.values.last)
              Expanded(child: Container(width: 2, color: reached ? Lux.goldDeep : Lux.line)),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(status.label,
                  style: TextStyle(
                      color: current ? Lux.goldLight : (reached ? Lux.ivory : Lux.faint),
                      fontWeight: current ? FontWeight.w800 : FontWeight.w500)),
              if (has && (event.date.isNotEmpty || event.note.isNotEmpty))
                Text([if (event.date.isNotEmpty) '\u200E${event.date}\u200E', if (event.note.isNotEmpty) event.note].join(' — '),
                    style: const TextStyle(color: Lux.muted, fontSize: 12.5)),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ───────────── المرفقات ─────────────

class _AttachmentsTab extends StatelessWidget {
  const _AttachmentsTab({required this.s});
  final _LawsuitScreenState s;

  Future<AttachmentCategory?> _pickCategory(BuildContext context, {AttachmentCategory? initial}) async {
    var cat = initial ?? AttachmentCategory.petition;
    return showDialog<AttachmentCategory>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          backgroundColor: Lux.panel,
          title: const Text('تصنيف المرفق'),
          content: SizedBox(
            width: 420,
            child: Wrap(spacing: 10, runSpacing: 10, children: [
              for (final c in AttachmentCategory.values)
                ChoiceChip(
                  label: Text(c.label),
                  selected: cat == c,
                  selectedColor: Lux.goldDeep,
                  onSelected: (_) => set(() => cat = c),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, cat), child: const Text('حفظ')),
          ],
        ),
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final app = context.read<AppState>();
    final files = await FilePicker.pickFiles(dialogTitle: 'اختر المرفقات');
    if (files.isEmpty || !context.mounted) return;
    final cat = await _pickCategory(context);
    if (cat == null) return;
    for (final f in files) {
      if (f.path == null) continue;
      final name = app.storage.addAttachment(s.l, File(f.path!));
      s.l.attachments.add(Attachment(file: name, category: cat));
    }
    _advanceStatus(s.l, cat);
    s.saveNow();
    s.bump();
    if (context.mounted) toast(context, 'أُضيف ${files.length} مرفق تحت «${cat.label}».');
  }

  /// يقدّم حالة الدعوى تلقائياً حسب ما يُرفق (إن كانت متأخرة عنه).
  void _advanceStatus(Lawsuit l, AttachmentCategory cat) {
    final to = switch (cat) {
      AttachmentCategory.expertReport => LawsuitStatus.expertReportFiled,
      AttachmentCategory.judgment => LawsuitStatus.judged,
      AttachmentCategory.opinion => LawsuitStatus.opinionPrepared,
      AttachmentCategory.appealLetter || AttachmentCategory.appealMemo => LawsuitStatus.appealRequested,
      AttachmentCategory.supremeJudgment => LawsuitStatus.supremeJudged,
      _ => null,
    };
    if (to != null && to.index > l.status.index) l.moveTo(to, date: formatDmy(DateTime.now()), note: 'أُرفق ${cat.label}');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final l = s.l;
    // المذكرات المُخرجة من مذكرات الدعوى تظهر تلقائياً بتصنيفها
    final generated = <(AttachmentCategory, File)>[];
    for (final c in app.memosOf(l)) {
      final d = app.storage.caseMemosDir(c);
      if (!d.existsSync()) continue;
      for (final f in d.listSync().whereType<File>().where((f) => f.path.endsWith('.docx') || f.path.endsWith('.pdf'))) {
        final isLetter = p.basename(f.path).startsWith('خطاب');
        generated.add((isLetter ? AttachmentCategory.appealLetter : AttachmentCategory.forMemo(c.kind), f));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionLabel('مرفقات الدعوى',
          trailing: FilledButton.icon(onPressed: () => _add(context), icon: const Icon(Icons.attach_file), label: const Text('إضافة مرفقات'))),
      if (l.attachments.isEmpty && generated.isEmpty)
        const EmptyState(
            icon: Icons.attach_file,
            title: 'لا مرفقات بعد',
            text: 'أضف العريضة وتقرير الخبير والأحكام ومذكراتك، وصنّف كلاً منها. تُحفظ نسخة في مجلد الدعوى على جهازك.'),
      for (final cat in AttachmentCategory.values) ...[
        if (l.attachments.any((a) => a.category == cat) || generated.any((g) => g.$1 == cat)) ...[
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            child: Text(cat.label, style: const TextStyle(color: Lux.goldLight, fontWeight: FontWeight.w700, fontSize: 15)),
          ),
          LuxCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(children: [
              for (final a in l.attachments.where((a) => a.category == cat))
                ListTile(
                  leading: Icon(_icon(a.file), color: Lux.gold),
                  title: Text(a.file),
                  subtitle: Text('أُضيف ${intl.DateFormat('d/M/yyyy').format(a.addedAt)}', style: const TextStyle(color: Lux.faint)),
                  onTap: () => openInSystem(app.storage.attachmentFile(l, a).path),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'تغيير التصنيف',
                      onPressed: () async {
                        final c = await _pickCategory(context, initial: a.category);
                        if (c == null) return;
                        a.category = c;
                        s.saveNow();
                        s.bump();
                      },
                      icon: const Icon(Icons.label_outline, color: Lux.muted),
                    ),
                    IconButton(
                      tooltip: 'حذف',
                      onPressed: () async {
                        if (await confirm(context, 'حذف المرفق؟', 'يُحذف «${a.file}» من مجلد الدعوى.', ok: 'حذف', danger: true)) {
                          final f = app.storage.attachmentFile(l, a);
                          if (f.existsSync()) f.deleteSync();
                          l.attachments.remove(a);
                          s.saveNow();
                          s.bump();
                        }
                      },
                      icon: const Icon(Icons.delete_outline, color: Lux.faint),
                    ),
                  ]),
                ),
              for (final g in generated.where((g) => g.$1 == cat))
                ListTile(
                  leading: Icon(_icon(g.$2.path), color: Lux.goldLight),
                  title: Text(p.basename(g.$2.path)),
                  subtitle: const Text('مُخرجة من مذكرات الدعوى', style: TextStyle(color: Lux.faint)),
                  onTap: () => openInSystem(g.$2.path),
                ),
            ]),
          ),
          const SizedBox(height: 14),
        ],
      ],
    ]);
  }

  static IconData _icon(String f) {
    final e = f.toLowerCase();
    if (e.endsWith('.pdf')) return Icons.picture_as_pdf_outlined;
    if (e.endsWith('.docx') || e.endsWith('.doc')) return Icons.description_outlined;
    if (e.endsWith('.png') || e.endsWith('.jpg') || e.endsWith('.jpeg')) return Icons.image_outlined;
    return Icons.insert_drive_file_outlined;
  }
}

// ───────────── المذكرات ─────────────

class _MemosTab extends StatelessWidget {
  const _MemosTab({required this.s});
  final _LawsuitScreenState s;

  Future<void> _create(BuildContext context, MemoKind k) async {
    final app = context.read<AppState>();
    s.saveNow();
    final c = app.newMemoFor(s.l, k);
    // يُقرأ مستند المرحلة من المرفقات إن وُجد (آخر مرفق من تصنيفه)
    final src = s.l.attachments.where((a) => a.category == AttachmentCategory.sourceFor(k)).toList();
    if (src.isNotEmpty) {
      final f = app.storage.attachmentFile(s.l, src.last);
      try {
        final text = await withBusy(context, 'يقرأ «${src.last.file}» من المرفقات…', () => readAnyDocument(f));
        c.sourceText = text;
        app.storage.addDocument(c, f);
        app.saveCase(c);
      } catch (_) {
        // يُضاف المستند يدوياً من خطوة المستند
      }
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CaseScreen(caseId: c.id, initialStep: 1)));
    s.bump();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final memos = app.memosOf(s.l);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionLabel('مذكرة جديدة في هذه الدعوى'),
      Wrap(spacing: 14, runSpacing: 14, children: [
        for (final k in MemoKind.values)
          SizedBox(
            width: 270,
            child: LuxCard(
              highlight: true,
              onTap: () => _create(context, k),
              child: Row(children: [
                Icon(
                    switch (k) {
                      MemoKind.petitionReply => Icons.gavel_outlined,
                      MemoKind.expertReply => Icons.fact_check_outlined,
                      MemoKind.judgmentOpinion => Icons.balance_outlined,
                      MemoKind.appeal => Icons.account_balance_outlined,
                    },
                    color: Lux.goldLight),
                const SizedBox(width: 12),
                Expanded(child: Text(k.label, style: const TextStyle(fontFamily: Lux.heading, fontSize: 18))),
                const Icon(Icons.add, color: Lux.gold),
              ]),
            ),
          ),
      ]),
      const SizedBox(height: 8),
      const Text('تُملأ المذكرة ببيانات الدعوى، ويُقرأ مستندها من المرفقات إن وُجد (العريضة، تقرير الخبير، أو الحكم).',
          style: TextStyle(color: Lux.faint, fontSize: 12.5)),
      const SizedBox(height: 22),
      SectionLabel('مذكرات الدعوى (${memos.length})'),
      if (memos.isEmpty)
        const LuxCard(child: Text('لا مذكرات بعد.', style: TextStyle(color: Lux.muted)))
      else
        for (final c in memos)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LuxCard(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CaseScreen(caseId: c.id)));
                s.bump();
              },
              child: Row(children: [
                const Icon(Icons.description_outlined, color: Lux.gold),
                const SizedBox(width: 14),
                Expanded(child: Text(c.kind.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                Chip2('${c.points.length} ${c.kind == MemoKind.appeal ? 'أسباب' : 'أوجه'}', color: Lux.muted),
                const SizedBox(width: 12),
                Text(intl.DateFormat('d/M/yyyy').format(c.updatedAt), style: const TextStyle(color: Lux.faint, fontSize: 12)),
                IconButton(
                  tooltip: 'حذف المذكرة',
                  onPressed: () async {
                    if (await confirm(context, 'حذف المذكرة؟', 'تُحذف «${c.kind.label}» بملفاتها المُخرجة من جهازك.',
                        ok: 'حذف', danger: true)) {
                      app.deleteCase(c);
                    }
                  },
                  icon: const Icon(Icons.delete_outline, color: Lux.faint),
                ),
              ]),
            ),
          ),
    ]);
  }
}
