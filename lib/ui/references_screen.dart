import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../core/models.dart';
import '../core/references.dart';
import 'common.dart';
import 'library_screen.dart';
import 'theme.dart';

class ReferencesScreen extends StatefulWidget {
  const ReferencesScreen({super.key});
  @override
  State<ReferencesScreen> createState() => _ReferencesScreenState();
}

class _ReferencesScreenState extends State<ReferencesScreen> {
  String q = '';
  int? open;

  Future<void> _importFolder() async {
    final dir = await FilePicker.getDirectoryPath(dialogTitle: 'اختر مجلد مذكرات الدفاع');
    if (dir == null || !mounted) return;
    final files = Directory(dir)
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.docx'))
        .toList();
    await _add(files);
  }

  Future<void> _importFiles() async {
    final r = await FilePicker.pickFiles(
      dialogTitle: 'اختر مذكرات Word',
      type: FileType.custom,
      allowedExtensions: ['docx'],
    );
    if (r.isEmpty || !mounted) return;
    await _add([for (final f in r) if (f.path != null) File(f.path!)]);
  }

  Future<void> _add(List<File> files) async {
    if (files.isEmpty) return toast(context, 'لا توجد ملفات Word (docx) في الاختيار.', error: true);
    final app = context.read<AppState>();
    final (read, added, failed) =
        await withBusy(context, 'يقرأ ${files.length} مذكرة ويفهرس دفوعها…', () async => app.addReferenceFiles(files));
    if (!mounted) return;
    toast(context,
        'فُهرست $read مذكرة و$added دفعاً.${failed.isEmpty ? '' : ' تعذرت قراءة ${failed.length}: ${failed.take(3).join('، ')}'}',
        error: failed.isNotEmpty);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final idx = app.refs;
    final List<RefSection> shown = q.trim().isEmpty
        ? idx.sections.take(60).toList()
        : idx.search(q, top: 30).map((h) => h.section).toList();
    final files = <String, int>{};
    for (final s in idx.sections) {
      files[s.file] = (files[s.file] ?? 0) + 1;
    }
    return PageFrame(
      title: 'مرجع المذكرات',
      subtitle: 'مذكراتك السابقة مقسمة إلى دفوع تحت عناوينها، يُسترشد بها عند كل وجه نعي. تبقى على جهازك.',
      actions: [
        OutlinedButton.icon(onPressed: _importFiles, icon: const Icon(Icons.note_add_outlined), label: const Text('إضافة ملفات')),
        FilledButton.icon(onPressed: _importFolder, icon: const Icon(Icons.drive_folder_upload_outlined), label: const Text('إضافة مجلد مذكرات')),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (idx.sections.isEmpty)
          const EmptyState(
            icon: Icons.history_edu_outlined,
            title: 'لم تُضف مذكرات بعد',
            text: 'اختر مجلد مذكراتك (مثل D:\\مذكرات الدفاع)، فيقرأ التطبيق كل ملفات Word فيه،\nويحفظ كل دفع تحت عنوانه «أولاً : بشأن …» مرجعاً قابلاً للبحث.',
          )
        else ...[
          Row(children: [
            SizedBox(
              width: 460,
              child: TextField(
                onChanged: (v) => setState(() {
                  q = v;
                  open = null;
                }),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search, color: Lux.muted), hintText: 'ابحث بالمعنى: فروق العملة، بطلان تقرير الخبير، التقدير الجزافي…'),
              ),
            ),
            const SizedBox(width: 16),
            Chip2('${files.length} مذكرة'),
            const SizedBox(width: 8),
            Chip2('${idx.sections.length} دفعاً', color: Lux.muted),
          ]),
          const SizedBox(height: 18),
          for (var i = 0; i < shown.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: LuxCard(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    const Icon(Icons.history_edu_outlined, color: Lux.gold),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(shown[i].heading, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(shown[i].file, style: const TextStyle(color: Lux.faint, fontSize: 12)),
                      ]),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final d = await showDefenseEditor(
                          context,
                          Defense(
                            id: 'r${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}',
                            title: shown[i].heading.replaceFirst(RegExp(r'^[^:：]*[:：]\s*(بشأن)?\s*'), ''),
                            response: shown[i].paragraphs,
                            source: shown[i].file,
                            note: 'منقول من مذكرة سابقة: طابق الوقائع والمبالغ قبل الاستعمال، واحذف أسماء الممولين.',
                          ),
                          isNew: true,
                        );
                        if (d != null && context.mounted) {
                          context.read<AppState>().saveDefense(d);
                          toast(context, 'أُضيف إلى مكتبة الدفوع.');
                        }
                      },
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: const Text('تحويل إلى دفع'),
                    ),
                    IconButton(
                      onPressed: () => setState(() => open = open == i ? null : i),
                      icon: Icon(open == i ? Icons.expand_less : Icons.expand_more, color: Lux.muted),
                    ),
                  ]),
                  if (open == i)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(36, 8, 8, 8),
                      child: SelectableText(shown[i].body, style: const TextStyle(color: Lux.muted, height: 1.9)),
                    ),
                ]),
              ),
            ),
          const SizedBox(height: 16),
          const SectionLabel('الملفات المفهرسة'),
          LuxCard(
            child: Column(children: [
              for (final e in files.entries)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.description_outlined, color: Lux.muted),
                  title: Text(e.key),
                  subtitle: Text('${e.value} دفعاً', style: const TextStyle(color: Lux.faint)),
                  trailing: IconButton(
                    tooltip: 'إزالة من المرجع',
                    onPressed: () => app.removeReferenceFile(e.key),
                    icon: const Icon(Icons.remove_circle_outline, color: Lux.faint),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          const Text(
            'لا تُرسل مقاطع المذكرات السابقة إلى الذكاء الاصطناعي، لأنها تحوي بيانات ممولين آخرين. حوّل ما تريد إلى دفع في المكتبة بعد حذف الأسماء ليستعمله.',
            style: TextStyle(color: Lux.faint, fontSize: 12, height: 1.6),
          ),
        ],
      ]),
    );
  }
}
