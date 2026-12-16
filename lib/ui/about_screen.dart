import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../about_info.dart';
import 'common.dart';
import 'theme.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PageFrame(
      title: 'عن التطبيق',
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(children: [
            const SizedBox(height: 10),
            const ScalesMark(size: 96),
            const SizedBox(height: 12),
            const GoldTitle(AboutInfo.appName, size: 44),
            const Text(AboutInfo.appTagline, style: TextStyle(color: Lux.muted, fontSize: 15)),
            const SizedBox(height: 4),
            const Text('الإصدار \u200E${AboutInfo.version}\u200E', style: TextStyle(color: Lux.faint)),
            const SizedBox(height: 26),
            const LuxCard(
              child: Text(
                'يرافق الباحث القانوني في مراحل الدعوى الضريبية: يقرأ العريضة أو تقرير الخبير، ويستخرج أوجه النعي، '
                'ويقترح الدفوع من مكتبتك ومن مذكراتك السابقة، ثم يُخرج المذكرة على قالبك المعتمد بصيغتي الوورد والـPDF. '
                'كل البيانات محفوظة على جهازك.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.9, fontSize: 15),
              ),
            ),
            const SizedBox(height: 18),
            LuxCard(
              highlight: true,
              child: Column(children: [
                const Text('إعداد وتصميم', style: TextStyle(color: Lux.muted)),
                const SizedBox(height: 4),
                const GoldTitle(AboutInfo.designer, size: 34),
                const Text(AboutInfo.designerEn, style: TextStyle(color: Lux.goldLight, letterSpacing: 1.5)),
                const SizedBox(height: 18),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FilledButton.icon(
                    onPressed: () => launchUrl(Uri.parse(AboutInfo.whatsappUrl), mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.chat_outlined),
                    label: const Text('واتساب'),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () => launchUrl(Uri.parse('tel:${AboutInfo.phone}')),
                    icon: const Icon(Icons.call_outlined),
                    label: const Text('اتصال'),
                  ),
                ]),
                const SizedBox(height: 10),
                const SelectableText(AboutInfo.phone, style: TextStyle(fontSize: 18, letterSpacing: 2, color: Lux.ivory)),
              ]),
            ),
            const SizedBox(height: 22),
            const Text(AboutInfo.copyright, style: TextStyle(color: Lux.goldLight, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            const Text('يُمنع نسخ التطبيق أو تعديله أو إعادة توزيعه دون إذن كتابي من المصمم.',
                style: TextStyle(color: Lux.faint, fontSize: 12)),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => showLicensePage(
                context: context,
                applicationName: AboutInfo.appName,
                applicationVersion: AboutInfo.version,
                applicationLegalese: AboutInfo.copyright,
              ),
              child: const Text('تراخيص المكونات مفتوحة المصدر'),
            ),
          ]),
        ),
      ),
    );
  }
}
