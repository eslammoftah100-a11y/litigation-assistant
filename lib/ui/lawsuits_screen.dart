import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../core/arabic.dart';
import '../core/models.dart';
import 'common.dart';
import 'lawsuit_screen.dart';
import 'theme.dart';

/// قائمة ملفات الدعاوى بحالاتها.
class LawsuitsScreen extends StatefulWidget {
  const LawsuitsScreen({super.key});
  @override
  State<LawsuitsScreen> createState() => _LawsuitsScreenState();
}

class _LawsuitsScreenState extends State<LawsuitsScreen> {
  String q = '';
  LawsuitStatus? filter;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final nq = normalizeAr(q);
    final list = app.lawsuits
        .where((l) => filter == null || l.status == filter)
        .where((l) =>
            nq.isEmpty ||
            normalizeAr('${l.caseNo} ${l.caseYear} ${l.plaintiff} ${l.court} ${l.years} ${l.regNo} ${l.supremeAppealNo}')
                .contains(nq))
        .toList();
    return PageFrame(
      title: 'الدعاوى',
      subtitle: 'كل دعوى بمراحلها وجلساتها ومرفقاتها ومذكراتها، في مجلدها على جهازك',
      actions: [
        FilledButton.icon(
          onPressed: () {
            final l = app.newLawsuit();
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => LawsuitScreen(lawsuitId: l.id)));
          },
          icon: const Icon(Icons.add),
          label: const Text('دعوى جديدة'),
        ),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SizedBox(
            width: 420,
            child: TextField(
              onChanged: (v) => setState(() => q = v),
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search, color: Lux.muted), hintText: 'ابحث برقم الدعوى أو اسم الطاعن أو رقم الطعن'),
            ),
          ),
          const SizedBox(width: 16),
          SizedBox(
            width: 300,
            child: DropdownButtonFormField<LawsuitStatus?>(
              initialValue: filter,
              dropdownColor: Lux.panel,
              decoration: const InputDecoration(labelText: 'الحالة'),
              items: [
                const DropdownMenuItem(value: null, child: Text('كل الحالات')),
                for (final s in LawsuitStatus.values) DropdownMenuItem(value: s, child: Text(s.label)),
              ],
              onChanged: (v) => setState(() => filter = v),
            ),
          ),
        ]),
        const SizedBox(height: 18),
        if (list.isEmpty)
          const EmptyState(
              icon: Icons.folder_off_outlined, title: 'لا توجد دعاوى', text: 'أنشئ دعوى جديدة من الزر أعلى الصفحة.')
        else
          for (final l in list) LawsuitTile(l: l),
      ]),
    );
  }
}

Color statusColor(LawsuitStatus s) => switch (s) {
      LawsuitStatus.filed || LawsuitStatus.inSessions => Lux.muted,
      LawsuitStatus.referredToExperts || LawsuitStatus.expertReportFiled => const Color(0xFF7FA7C9),
      LawsuitStatus.reservedForJudgment => Lux.goldLight,
      LawsuitStatus.judged || LawsuitStatus.opinionPrepared || LawsuitStatus.appealRequested => Lux.danger,
      LawsuitStatus.appealFiled => const Color(0xFFB59AD6),
      LawsuitStatus.supremeJudged || LawsuitStatus.closed => Lux.ok,
    };

class LawsuitTile extends StatelessWidget {
  const LawsuitTile({super.key, required this.l});
  final Lawsuit l;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final memos = app.memosOf(l).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: LuxCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LawsuitScreen(lawsuitId: l.id))),
        child: Row(children: [
          const Icon(Icons.folder_copy_outlined, color: Lux.gold),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.displayName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              Text(l.plaintiff.isEmpty ? 'لم يُحدد الطاعن بعد' : l.plaintiff,
                  style: const TextStyle(color: Lux.muted, fontSize: 13)),
            ]),
          ),
          if (l.nextSession.isNotEmpty) ...[
            Chip2('الجلسة القادمة \u200E${l.nextSession}\u200E', color: Lux.goldLight),
            const SizedBox(width: 10),
          ],
          Chip2(l.status.label, color: statusColor(l.status)),
          const SizedBox(width: 10),
          Chip2('$memos مذكرات · ${l.attachments.length} مرفقات', color: Lux.muted),
          const SizedBox(width: 12),
          Text(intl.DateFormat('d/M/yyyy').format(l.updatedAt), style: const TextStyle(color: Lux.faint, fontSize: 12)),
        ]),
      ),
    );
  }
}
