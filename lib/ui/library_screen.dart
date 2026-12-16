import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../core/arabic.dart';
import '../core/models.dart';
import 'common.dart';
import 'theme.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String q = '';
  String kind = 'الكل';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final nq = normalizeAr(q);
    final list = app.library.where((d) {
      if (kind != 'الكل' && d.kind != kind) return false;
      if (nq.isEmpty) return true;
      return normalizeAr('${d.title} ${d.keywords.join(' ')} ${d.response.join(' ')}').contains(nq);
    }).toList();
    return PageFrame(
      title: 'مكتبة الدفوع',
      subtitle: 'صياغاتك المعتمدة، يقترح التطبيق منها لكل وجه نعي. تُحفظ على جهازك فقط.',
      actions: [
        FilledButton.icon(
          onPressed: () async {
            final d = await showDefenseEditor(context,
                Defense(id: 'u${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}', title: ''), isNew: true);
            if (d != null) app.saveDefense(d);
          },
          icon: const Icon(Icons.add),
          label: const Text('دفع جديد'),
        ),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SizedBox(
            width: 420,
            child: TextField(
              onChanged: (v) => setState(() => q = v),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search, color: Lux.muted), hintText: 'ابحث في العناوين والكلمات والنصوص'),
            ),
          ),
          const SizedBox(width: 16),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'الكل', label: Text('الكل')),
              ButtonSegment(value: 'شكلي', label: Text('شكلي')),
              ButtonSegment(value: 'موضوعي', label: Text('موضوعي')),
            ],
            selected: {kind},
            onSelectionChanged: (s) => setState(() => kind = s.first),
            style: ButtonStyle(
              foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? const Color(0xFF1A1408) : Lux.muted),
              backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Lux.gold : Colors.transparent),
            ),
          ),
        ]),
        const SizedBox(height: 18),
        if (app.library.isEmpty)
          const EmptyState(
            icon: Icons.menu_book_outlined,
            title: 'المكتبة فارغة',
            text: 'استورد «حزمة البداية» من الإعدادات لتبدأ بالدفوع المستخلصة من مذكراتك، أو أضف دفعاً جديداً.',
          ),
        for (final d in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: LuxCard(
              onTap: () async {
                final e = await showDefenseEditor(context, Defense.fromJson(d.toJson()));
                if (e != null) app.saveDefense(e);
              },
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(d.kind == 'شكلي' ? Icons.rule_outlined : Icons.balance_outlined, color: Lux.gold),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                    const SizedBox(height: 4),
                    Text(
                      d.response.isEmpty ? '—' : d.response.first,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Lux.muted, height: 1.6, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      Chip2(d.kind),
                      for (final s in d.stages) Chip2(MemoKind.parse(s).label, color: Lux.muted),
                      if (d.source.isNotEmpty) Chip2(d.source, color: Lux.faint),
                    ]),
                  ]),
                ),
                IconButton(
                  tooltip: 'حذف',
                  onPressed: () async {
                    if (await confirm(context, 'حذف الدفع؟', '«${d.title}» سيُحذف من المكتبة.', ok: 'حذف', danger: true)) {
                      app.deleteDefense(d);
                    }
                  },
                  icon: const Icon(Icons.delete_outline, color: Lux.faint),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

Future<Defense?> showDefenseEditor(BuildContext context, Defense d, {bool isNew = false}) {
  return showDialog<Defense>(
    context: context,
    builder: (ctx) {
      var kind = d.kind;
      final stages = {...d.stages};
      return StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(isNew ? 'دفع جديد' : 'تعديل الدفع', style: const TextStyle(fontFamily: Lux.heading, fontSize: 24)),
          content: SizedBox(
            width: 760,
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                LuxField(label: 'العنوان (بعد «بشأن»)', value: d.title, onChanged: (v) => d.title = v),
                const SizedBox(height: 12),
                Row(children: [
                  const Text('النوع:', style: TextStyle(color: Lux.muted)),
                  const SizedBox(width: 10),
                  for (final k in ['شكلي', 'موضوعي'])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text(k),
                        selected: kind == k,
                        selectedColor: Lux.gold.withValues(alpha: .25),
                        onSelected: (_) => setS(() => kind = k),
                      ),
                    ),
                  const SizedBox(width: 20),
                  const Text('يصلح لـ:', style: TextStyle(color: Lux.muted)),
                  const SizedBox(width: 10),
                  for (final m in MemoKind.values)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: FilterChip(
                        label: Text(m.label),
                        selected: stages.contains(m.name),
                        selectedColor: Lux.gold.withValues(alpha: .25),
                        onSelected: (v) => setS(() => v ? stages.add(m.name) : stages.remove(m.name)),
                      ),
                    ),
                ]),
                const SizedBox(height: 12),
                LuxField(
                  label: 'الكلمات الدالة (مفصولة بفاصلة)',
                  helper: 'يتعرف بها التطبيق على الوجه في العريضة، مثل: فروق العملة، الإقرار الضريبي',
                  value: d.keywords.join('، '),
                  onChanged: (v) => d.keywords = v.split(RegExp('[،,]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
                ),
                const SizedBox(height: 12),
                LuxField(
                  label: 'صياغة نعي الطاعن',
                  helper: 'يمكن استعمال {المبلغ} و{السنوات} وتُملأ من الوجه تلقائياً.',
                  value: d.claimTemplate,
                  lines: 2,
                  onChanged: (v) => d.claimTemplate = v,
                ),
                const SizedBox(height: 12),
                LuxField(label: 'الرد (فقرة لكل سطر فارغ)', value: parasToText(d.response), lines: 7, onChanged: (v) => d.response = textToParas(v)),
                const SizedBox(height: 12),
                LuxField(label: 'الخلاصة', value: d.conclusion, lines: 2, onChanged: (v) => d.conclusion = v),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: LuxField(label: 'المصدر', value: d.source, onChanged: (v) => d.source = v)),
                  const SizedBox(width: 12),
                  Expanded(child: LuxField(label: 'تنبيه عند الاستعمال', value: d.note, onChanged: (v) => d.note = v)),
                ]),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                if (d.title.trim().isEmpty) return;
                d.kind = kind;
                d.stages = stages.toList();
                d.response = d.response.map(fixTanween).toList();
                d.conclusion = fixTanween(d.conclusion);
                Navigator.pop(ctx, d);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      );
    },
  );
}
