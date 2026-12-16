import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../core/arabic.dart';
import '../core/models.dart';
import 'case_screen.dart';
import 'common.dart';
import 'home_screen.dart';
import 'theme.dart';

class CasesScreen extends StatefulWidget {
  const CasesScreen({super.key});
  @override
  State<CasesScreen> createState() => _CasesScreenState();
}

class _CasesScreenState extends State<CasesScreen> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final nq = normalizeAr(q);
    final list = app.cases
        .where((c) =>
            nq.isEmpty ||
            normalizeAr('${c.caseNo} ${c.caseYear} ${c.plaintiff} ${c.court} ${c.years}').contains(nq))
        .toList();
    return PageFrame(
      title: 'الدعاوى',
      subtitle: 'كل دعوى في مجلدها على جهازك: مستنداتها ومذكراتها بإصدارات مرقمة',
      actions: [
        PopupMenuButton<MemoKind>(
          tooltip: 'دعوى جديدة',
          color: Lux.panel,
          onSelected: (k) {
            final c = app.newCase(k);
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => CaseScreen(caseId: c.id)));
          },
          itemBuilder: (_) => [for (final k in MemoKind.values) PopupMenuItem(value: k, child: Text(k.label))],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(color: Lux.gold, borderRadius: BorderRadius.circular(10)),
            child: const Row(children: [
              Icon(Icons.add, color: Color(0xFF1A1408)),
              SizedBox(width: 6),
              Text('دعوى جديدة', style: TextStyle(color: Color(0xFF1A1408), fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 420,
          child: TextField(
            onChanged: (v) => setState(() => q = v),
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search, color: Lux.muted), hintText: 'ابحث برقم الدعوى أو اسم الطاعن أو السنوات'),
          ),
        ),
        const SizedBox(height: 18),
        if (list.isEmpty)
          const EmptyState(icon: Icons.folder_off_outlined, title: 'لا توجد دعاوى', text: 'أنشئ دعوى جديدة من الزر أعلى الصفحة.')
        else
          for (final c in list)
            CaseTile(
              c: c,
              onDelete: () async {
                if (await confirm(context, 'حذف الدعوى؟',
                    'سيُحذف مجلد «${c.displayName}» من جهازك بكل مستنداته ومذكراته، ولا يمكن استرجاعه.',
                    ok: 'حذف نهائياً', danger: true)) {
                  app.deleteCase(c);
                }
              },
            ),
      ]),
    );
  }
}
