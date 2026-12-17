import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../core/ai_service.dart';
import '../core/exporter.dart';
import '../core/models.dart';
import 'common.dart';
import 'phrases_editor.dart';
import 'theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _key = TextEditingController();
  int _rev = 0;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _importPack() async {
    final r = await FilePicker.pickFile(dialogTitle: 'اختر حزمة البداية (zip)', type: FileType.custom, allowedExtensions: ['zip']);
    final path = r?.path;
    if (path == null || !mounted) return;
    try {
      final (t, d) = context.read<AppState>().importPack(File(path));
      toast(context, 'استُورد $t قالب و$d دفعاً جديداً.');
    } catch (e) {
      toast(context, 'تعذر استيراد الحزمة: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.settings;
    final lh = s.letterhead;
    Widget f(String label, String v, void Function(String) set, {double w = 300}) => LuxField(
          key: ValueKey('$label-$_rev'),
          label: label,
          value: v,
          width: w,
          onChanged: (x) {
            set(x);
            app.saveSettings();
          },
        );

    return PageFrame(
      title: 'الإعدادات',
      subtitle: 'كل ما يخص الترويسة والتوقيعات والحفظ والذكاء الاصطناعي',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SectionLabel('مكان الحفظ'),
        LuxCard(
          child: Row(children: [
            const Icon(Icons.folder_special_outlined, color: Lux.gold),
            const SizedBox(width: 12),
            Expanded(child: SelectableText(app.storage.root.path, style: const TextStyle(fontWeight: FontWeight.w600))),
            TextButton.icon(onPressed: () => openInSystem(app.storage.root.path), icon: const Icon(Icons.folder_open), label: const Text('فتح')),
            const SizedBox(width: 6),
            OutlinedButton(
              onPressed: () async {
                final dir = await FilePicker.getDirectoryPath(dialogTitle: 'اختر مكاناً جديداً للمجلد الرئيسي');
                if (dir == null || !context.mounted) return;
                final ok = await confirm(context, 'تغيير مكان الحفظ؟',
                    'سيستعمل التطبيق المجلد الجديد من الآن. لا تُنقل البيانات الحالية تلقائياً؛ انقل مجلد «مساعد الدعاوى» بنفسك إن أردت الاحتفاظ بها.');
                if (ok) await app.relocate(dir.endsWith('مساعد الدعاوى') ? dir : '$dir${Platform.pathSeparator}مساعد الدعاوى');
              },
              child: const Text('تغيير'),
            ),
          ]),
        ),
        const SizedBox(height: 22),
        const SectionLabel('حزمة البداية: القوالب ومكتبة الدفوع'),
        LuxCard(
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final k in MemoKind.values)
                  Row(children: [
                    Icon(app.storage.hasTemplate(k) ? Icons.check_circle : Icons.cancel_outlined,
                        size: 18, color: app.storage.hasTemplate(k) ? Lux.ok : Lux.danger),
                    const SizedBox(width: 8),
                    Text('قالب ${k.label}'),
                  ]),
                const SizedBox(height: 4),
                Text('دفوع في المكتبة: ${app.library.length}', style: const TextStyle(color: Lux.muted)),
              ]),
            ),
            FilledButton.icon(onPressed: _importPack, icon: const Icon(Icons.inventory_2_outlined), label: const Text('استيراد حزمة')),
          ]),
        ),
        const SizedBox(height: 22),
        SectionLabel('الترويسة والتوقيعات',
            trailing: TextButton.icon(
              onPressed: () async {
                if (await confirm(context, 'استعادة القيم الأصلية؟', 'تعود الترويسة والتوقيعات إلى بيانات القالب الأصلية.')) {
                  s.letterhead = Letterhead();
                  app.saveSettings();
                  setState(() => _rev++);
                }
              },
              icon: const Icon(Icons.restart_alt),
              label: const Text('القيم الأصلية'),
            )),
        LuxCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('أسطر الترويسة (الصفحة الأولى)', style: TextStyle(color: Lux.goldLight, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(spacing: 14, runSpacing: 14, children: [
              f('السطر الأول', lh.org1, (x) => lh.org1 = x),
              f('السطر الثاني', lh.org2, (x) => lh.org2 = x),
              f('السطر الثالث', lh.org3, (x) => lh.org3 = x, w: 380),
              f('السطر الرابع', lh.org4, (x) => lh.org4 = x),
            ]),
            const SizedBox(height: 16),
            const Text('جهة الدفاع في المذكرة', style: TextStyle(color: Lux.goldLight, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(spacing: 14, runSpacing: 14, children: [
              f('الجهة (المطعون ضده)', lh.center, (x) => lh.center = x, w: 380),
              f('المحكمة الافتراضية للدعاوى الجديدة', lh.defaultCourt, (x) => lh.defaultCourt = x, w: 320),
            ]),
            const SizedBox(height: 16),
            const Text('التوقيعات الختامية', style: TextStyle(color: Lux.goldLight, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            for (final (t, n, st, sn) in [
              (lh.sigTitle1, lh.sigName1, (String x) => lh.sigTitle1 = x, (String x) => lh.sigName1 = x),
              (lh.sigTitle2, lh.sigName2, (String x) => lh.sigTitle2 = x, (String x) => lh.sigName2 = x),
              (lh.sigTitle3, lh.sigName3, (String x) => lh.sigTitle3 = x, (String x) => lh.sigName3 = x),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [f('الوظيفة', t, st, w: 260), const SizedBox(width: 14), f('الاسم', n, sn, w: 320)]),
              ),
            const SizedBox(height: 4),
            const Text('تذييل الصفحات', style: TextStyle(color: Lux.goldLight, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Row(children: [
              f('الوظيفة', lh.footTitle, (x) => lh.footTitle = x, w: 260),
              const SizedBox(width: 14),
              f('الاسم', lh.footName, (x) => lh.footName = x, w: 320),
            ]),
            const SizedBox(height: 16),
            const Text('شعار الترويسة', style: TextStyle(color: Lux.goldLight, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Row(children: [
              if (lh.logoPath.isNotEmpty && File(lh.logoPath).existsSync())
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.all(4),
                  child: Image.file(File(lh.logoPath), fit: BoxFit.contain),
                )
              else
                const Text('شعار القالب الأصلي', style: TextStyle(color: Lux.muted)),
              const SizedBox(width: 14),
              OutlinedButton.icon(
                onPressed: () async {
                  final r = await FilePicker.pickFile(dialogTitle: 'اختر صورة الشعار', type: FileType.image);
                  final path = r?.path;
                  if (path == null) return;
                  final dest = File('${app.storage.settings.path}${Platform.pathSeparator}logo${path.substring(path.lastIndexOf('.'))}');
                  File(path).copySync(dest.path);
                  lh.logoPath = dest.path;
                  app.saveSettings();
                },
                icon: const Icon(Icons.image_outlined),
                label: const Text('تغيير الشعار'),
              ),
              if (lh.logoPath.isNotEmpty) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () {
                    lh.logoPath = '';
                    app.saveSettings();
                  },
                  child: const Text('الشعار الأصلي'),
                ),
              ],
            ]),
          ]),
        ),
        const SizedBox(height: 22),
        SectionLabel('العبارات الثابتة في المذكرات',
            trailing: FilledButton.icon(
              onPressed: () => showPhrasesEditor(context),
              icon: const Icon(Icons.edit_note),
              label: const Text('تعديل العبارات'),
            )),
        LuxCard(
          child: Text(
            'عناوين المذكرات، والصيغ الافتتاحية، والناحية الشكلية، والخاتمة، والطلبات لكل مرحلة. '
            'المعدّل منها: ${app.phrases.overrides.length}. أي خانة تتركها فارغة تعود إلى الصيغة الأصلية.',
            style: const TextStyle(color: Lux.muted, height: 1.7),
          ),
        ),
        const SizedBox(height: 22),
        const SectionLabel('الذكاء الاصطناعي (اختياري)'),
        LuxCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: s.aiEnabled,
              onChanged: (v) {
                s.aiEnabled = v;
                app.saveSettings();
              },
              title: const Text('تفعيل الذكاء الاصطناعي'),
              subtitle: const Text(
                'عند التفعيل يُرسل نص المستند إلى خدمة Claude لتحليله وصياغة الردود. يظل التطبيق يعمل كاملاً بدونه.',
                style: TextStyle(color: Lux.muted, height: 1.6),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: s.anonymize,
              onChanged: (v) {
                s.anonymize = v;
                app.saveSettings();
              },
              title: const Text('تجريد البيانات قبل الإرسال'),
              subtitle: const Text(
                'يحذف اسم الطاعن ورقم التسجيل والرقم القومي والهواتف من النص قبل إرساله، ويعيدها إلى الرد على جهازك. الوقائع والمبالغ تُرسل كما هي.',
                style: TextStyle(color: Lux.muted, height: 1.6),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: s.allowRawFiles,
              onChanged: (v) {
                s.allowRawFiles = v;
                app.saveSettings();
              },
              title: const Text('قراءة الملفات الممسوحة ضوئياً بالذكاء الاصطناعي'),
              subtitle: const Text(
                'الملف الممسوح يُرسل كما هو لتفريغ نصه، فلا يمكن إخفاء بياناته قبل الإرسال. معطّل افتراضياً، ويُسأل عنه قبل كل ملف.',
                style: TextStyle(color: Lux.muted, height: 1.6),
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              SizedBox(
                width: 330,
                child: DropdownButtonFormField<String>(
                  initialValue: aiModels.any((m) => m.id == s.aiModel) ? s.aiModel : aiModels.first.id,
                  dropdownColor: Lux.panel,
                  decoration: const InputDecoration(labelText: 'النموذج'),
                  items: [for (final m in aiModels) DropdownMenuItem(value: m.id, child: Text(m.label))],
                  onChanged: (v) {
                    s.aiModel = v ?? aiModels.first.id;
                    app.saveSettings();
                  },
                ),
              ),
              const SizedBox(width: 14),
              SizedBox(
                width: 360,
                child: TextField(
                  controller: _key,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: app.hasApiKey ? 'المفتاح محفوظ في خزنة ويندوز (أدخل مفتاحاً جديداً للتغيير)' : 'مفتاح الاستخدام (API key)',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                onPressed: () async {
                  if (_key.text.trim().isEmpty) return;
                  await app.setApiKey(_key.text);
                  _key.clear();
                  if (context.mounted) toast(context, 'حُفظ المفتاح في خزنة ويندوز.');
                },
                child: const Text('حفظ المفتاح'),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: !app.hasApiKey
                    ? null
                    : () async {
                        try {
                          await withBusy(context, 'يختبر الاتصال…', () => app.aiForTest()!.ping());
                          if (context.mounted) toast(context, 'الاتصال يعمل والمفتاح صحيح.');
                        } catch (e) {
                          if (context.mounted) toast(context, e.toString(), error: true);
                        }
                      },
                child: const Text('اختبار'),
              ),
              if (app.hasApiKey)
                IconButton(
                  tooltip: 'حذف المفتاح',
                  onPressed: () => app.setApiKey(null),
                  icon: const Icon(Icons.key_off_outlined, color: Lux.faint),
                ),
            ]),
            const SizedBox(height: 10),
            const Text(
              'تحصل على المفتاح من منصة مطوري Anthropic بعد شحن رصيد مسبق، والتكلفة بحسب حجم كل مستند. أنصح بموافقة جهة العمل قبل التفعيل.',
              style: TextStyle(color: Lux.faint, fontSize: 12.5, height: 1.6),
            ),
          ]),
        ),
      ]),
    );
  }
}
