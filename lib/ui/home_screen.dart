import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../core/models.dart';
import 'case_screen.dart';
import 'lawsuit_screen.dart';
import 'lawsuits_screen.dart';
import '../core/agenda.dart';
import 'common.dart';
import 'theme.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onNavigate});
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final hour = DateTime.now().hour;
    final greet = hour < 12 ? 'صباح الخير' : 'مساء الخير';
    final who = app.settings.letterhead.sigName1.replaceFirst(RegExp(r'^\s*(أ|د|م)\s*/\s*'), '').trim().split(RegExp(r'\s+')).first;
    final noTemplates = !app.storage.hasTemplate(MemoKind.petitionReply);
    final items = agenda(app.lawsuits);
    final today = DateTime.now();
    return PageFrame(
      title: who.isEmpty ? greet : '$greet، أستاذ $who',
      subtitle: 'مكتبك القانوني: ملفات الدعاوى ومكتبة الدفوع والمذكرات في مكان واحد على جهازك',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (noTemplates)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: LuxCard(
              highlight: true,
              child: Row(children: [
                const Icon(Icons.inventory_2_outlined, color: Lux.goldLight, size: 30),
                const SizedBox(width: 16),
                const Expanded(
                  child: Text(
                    'ابدأ باستيراد «حزمة البداية»: فيها قالب مذكرتك المعتمد ومكتبة الدفوع الأولى. بدونها لا يمكن إنشاء ملف Word.',
                    style: TextStyle(height: 1.7),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(onPressed: () => onNavigate(4), child: const Text('فتح الإعدادات')),
              ]),
            ),
          ),
        Row(children: [
          Expanded(child: _Stat(label: 'الدعاوى', value: app.lawsuits.length, icon: Icons.folder_copy_outlined)),
          const SizedBox(width: 16),
          Expanded(child: _Stat(label: 'مواعيد خلال 30 يوماً', value: items.length, icon: Icons.event_outlined)),
          const SizedBox(width: 16),
          Expanded(child: _Stat(label: 'دفوع في المكتبة', value: app.library.length, icon: Icons.menu_book_outlined)),
          const SizedBox(width: 16),
          Expanded(child: _Stat(label: 'مذكرات أُنجزت', value: app.memosCount(), icon: Icons.description_outlined)),
        ]),
        if (items.isNotEmpty) ...[
          const SizedBox(height: 26),
          const SectionLabel('مواعيد قريبة'),
          LuxCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(children: [
              for (final it in items.take(8))
                ListTile(
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => LawsuitScreen(lawsuitId: it.lawsuit.id, initialTab: it.kind == AgendaKind.session ? 1 : 0))),
                  leading: Icon(it.kind == AgendaKind.session ? Icons.event : Icons.hourglass_bottom,
                      color: it.daysLeft(today) <= 7 ? Lux.danger : Lux.goldLight),
                  title: Text('${it.label} — ${it.lawsuit.displayName}'),
                  subtitle: Text(it.lawsuit.plaintiff, style: const TextStyle(color: Lux.muted)),
                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('\u200E${formatDmy(it.date)}\u200E', style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                        it.daysLeft(today) < 0
                            ? 'مضى منذ ${-it.daysLeft(today)} يوماً'
                            : (it.daysLeft(today) == 0 ? 'اليوم' : 'بعد ${it.daysLeft(today)} يوماً'),
                        style: TextStyle(color: it.daysLeft(today) <= 7 ? Lux.danger : Lux.muted, fontSize: 12)),
                  ]),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 26),
        const SectionLabel('ابدأ عملاً جديداً'),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 1.45,
          children: [
            for (final k in MemoKind.values)
              _Action(
                icon: switch (k) {
                  MemoKind.petitionReply => Icons.gavel_outlined,
                  MemoKind.expertReply => Icons.fact_check_outlined,
                  MemoKind.judgmentOpinion => Icons.balance_outlined,
                  MemoKind.appeal => Icons.account_balance_outlined,
                },
                title: k.label,
                text: switch (k) {
                  MemoKind.petitionReply => 'أضف العريضة، فتُستخرج أوجه النعي وتُقترح الدفوع، ثم تُخرج مذكرة الدفاع على قالبك.',
                  MemoKind.expertReply => 'أضف تقرير الخبير، ورد على نتيجته بالدفوع المناسبة في مذكرة على قالبك.',
                  MemoKind.judgmentOpinion => 'أضف الحكم، فتُستخرج الدائرة والجلسة والمنطوق والأسباب، ثم التعقيب والانتهاء إلى الطعن.',
                  MemoKind.appeal => 'مذكرة بالطعن على الحكم: وقائع، ناحية شكلية، أسباب الطعن، والطلبات.',
                },
                onTap: () {
                  final c = app.newCase(k);
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => CaseScreen(caseId: c.id)));
                },
              ),
          ],
        ),
        const SizedBox(height: 26),
        SectionLabel('آخر الدعاوى',
            trailing: TextButton(onPressed: () => onNavigate(1), child: const Text('كل الدعاوى'))),
        if (app.lawsuits.isEmpty)
          const LuxCard(child: Text('لا توجد دعاوى بعد. ابدأ من «ابدأ عملاً جديداً».', style: TextStyle(color: Lux.muted)))
        else
          for (final l in app.lawsuits.take(5)) LawsuitTile(l: l),
      ]),
    );
  }
}

class CaseTile extends StatelessWidget {
  const CaseTile({super.key, required this.c, this.onDelete});
  final CaseFile c;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: LuxCard(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CaseScreen(caseId: c.id))),
          child: Row(children: [
            const Icon(Icons.folder_outlined, color: Lux.gold),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.displayName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                Text(c.plaintiff.isEmpty ? 'لم يُحدد الطاعن بعد' : c.plaintiff,
                    style: const TextStyle(color: Lux.muted, fontSize: 13)),
              ]),
            ),
            Chip2(c.kind.label),
            const SizedBox(width: 12),
            Chip2('${c.points.length} أوجه', color: Lux.muted),
            const SizedBox(width: 12),
            Text(intl.DateFormat('d/M/yyyy').format(c.updatedAt), style: const TextStyle(color: Lux.faint, fontSize: 12)),
            if (onDelete != null) ...[
              const SizedBox(width: 6),
              IconButton(tooltip: 'حذف الدعوى', onPressed: onDelete, icon: const Icon(Icons.delete_outline, color: Lux.faint)),
            ],
          ]),
        ),
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.icon});
  final String label;
  final int value;
  final IconData icon;
  @override
  Widget build(BuildContext context) => LuxCard(
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Lux.goldDeep)),
            child: Icon(icon, color: Lux.goldLight),
          ),
          const SizedBox(width: 16),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GoldTitle('$value', size: 30),
            Text(label, style: const TextStyle(color: Lux.muted)),
          ]),
        ]),
      );
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.title, required this.text, this.onTap});
  final IconData icon;
  final String title;
  final String text;
  final VoidCallback? onTap;
  final bool soon = false;
  @override
  Widget build(BuildContext context) => LuxCard(
        onTap: onTap,
        highlight: !soon,
        child: SizedBox(
          height: 160,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, color: soon ? Lux.faint : Lux.goldLight, size: 28),
              const Spacer(),
              if (soon) const Chip2('قريباً', color: Lux.muted) else const Icon(Icons.arrow_back, color: Lux.gold, size: 20),
            ]),
            const SizedBox(height: 12),
            Text(title, style: TextStyle(fontFamily: Lux.heading, fontSize: 21, color: soon ? Lux.muted : Lux.ivory)),
            const SizedBox(height: 4),
            Text(text, style: const TextStyle(color: Lux.muted, fontSize: 13, height: 1.6)),
          ]),
        ),
      );
}
