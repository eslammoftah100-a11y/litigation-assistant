/// محرر العبارات الثابتة: عناوين المذكرات والصيغ الافتتاحية والخواتيم والطلبات لكل مرحلة.
/// تُحفظ المعدّلة فقط في ملف المكتبة على الجهاز، والفارغ يعود إلى الصيغة الأصلية.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../core/memo_composer.dart';
import '../core/models.dart';
import 'common.dart';
import 'theme.dart';

class _P {
  const _P(this.key, this.label, this.read, {this.list = false});
  final String key;
  final String label;
  final Object Function(Phrases) read;
  final bool list;
}

final _groups = <String, List<_P>>{
  'عناوين المذكرات': [
    for (final k in MemoKind.values) ...[
      _P('title_${k.name}', 'عنوان ${k.label} (في صدر المذكرة)', (p) => p.title(k)),
      _P('plainTitle_${k.name}', 'عنوان ${k.label} (في ترويسة الصفحات التالية)', (p) => p.plainTitle(k)),
    ],
  ],
  'الرد على عريضة الدعوى': [
    _P('factsHeading', 'عنوان الوقائع', (p) => p.factsHeading),
    _P('factsOpening', 'افتتاحية الوقائع', (p) => p.factsOpening),
    _P('factsClosing', 'ختام الوقائع', (p) => p.factsClosing),
    _P('factsReplyLine', 'سطر «وسوف نقوم بالرد»', (p) => p.factsReplyLine),
    _P('formalHeading', 'عنوان الناحية الشكلية', (p) => p.formalHeading),
    _P('formalDefault', 'الناحية الشكلية المعتادة', (p) => p.formalDefault),
    _P('substantiveHeading', 'عنوان الناحية الموضوعية', (p) => p.substantiveHeading),
    _P('substantiveIntro', 'تمهيد الناحية الموضوعية', (p) => p.substantiveIntro),
    _P('pointConclusion', 'خلاصة الوجه الافتراضية', (p) => p.pointConclusion),
    _P('closing', 'الخاتمة', (p) => p.closing, list: true),
    _P('requestsIntro', 'مقدمة الطلبات', (p) => p.requestsIntro),
    _P('requests', 'الطلبات', (p) => p.requests, list: true),
  ],
  'الرد على تقرير الخبير': [
    _P('expertResultHeading', 'عنوان نتيجة التقرير', (p) => p.expertResultHeading),
    _P('expertResultIntro', 'تمهيد النتيجة', (p) => p.expertResultIntro),
    _P('expertOpinionHeading', 'عنوان رأي المركز', (p) => p.expertOpinionHeading),
    _P('expertRequestsHeading', 'عنوان الطلبات الختامية', (p) => p.expertRequestsHeading),
    _P('expertRequests', 'الطلبات الختامية', (p) => p.expertRequests, list: true),
  ],
  'الرأي في الحكم': [
    _P('judgmentDataHeading', 'عنوان بيانات الحكم', (p) => p.judgmentDataHeading),
    _P('judgmentDataLine', 'سطر بيانات الحكم', (p) => p.judgmentDataLine),
    _P('judgmentReasonsHeading', 'عنوان أسباب الحكم', (p) => p.judgmentReasonsHeading),
    _P('judgmentReasonsIntro', 'تمهيد الأسباب', (p) => p.judgmentReasonsIntro),
    _P('judgmentOpinionHeading', 'عنوان التعقيب', (p) => p.judgmentOpinionHeading),
    _P('judgmentOpinionIntro', 'تمهيد التعقيب', (p) => p.judgmentOpinionIntro),
    _P('judgmentOpinionClosing', 'الخاتمة', (p) => p.judgmentOpinionClosing, list: true),
    _P('judgmentOpinionRequestsHeading', 'عنوان الرأي', (p) => p.judgmentOpinionRequestsHeading),
    _P('judgmentOpinionRequestsIntro', 'مقدمة الرأي', (p) => p.judgmentOpinionRequestsIntro),
    _P('judgmentOpinionRequests', 'بنود الرأي', (p) => p.judgmentOpinionRequests, list: true),
  ],
  'الطعن على الحكم': [
    _P('appealFactsLead', 'افتتاحية الوقائع', (p) => p.appealFactsLead),
    _P('appealFormalDefault', 'الناحية الشكلية المعتادة', (p) => p.appealFormalDefault),
    _P('appealGroundsHeading', 'عنوان الناحية الموضوعية', (p) => p.appealGroundsHeading),
    _P('appealGroundsIntro', 'تمهيد أسباب الطعن', (p) => p.appealGroundsIntro),
    _P('appealGroundPrefix', 'كلمة «السبب»', (p) => p.appealGroundPrefix),
    _P('appealClosing', 'الخاتمة', (p) => p.appealClosing, list: true),
    _P('appealRequestsHeading', 'عنوان الطلبات', (p) => p.appealRequestsHeading),
    _P('appealRequestsIntro', 'مقدمة الطلبات', (p) => p.appealRequestsIntro),
    _P('appealRequests', 'الطلبات', (p) => p.appealRequests, list: true),
  ],
};

Future<void> showPhrasesEditor(BuildContext context) async {
  final app = context.read<AppState>();
  final current = app.phrases.overrides;
  final defaults = Phrases(null);
  final values = <String, String>{};
  for (final g in _groups.values) {
    for (final e in g) {
      final v = current[e.key];
      values[e.key] = v == null ? '' : (v is List ? parasToText(List<String>.from(v)) : v.toString());
    }
  }
  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Lux.panel,
      insetPadding: const EdgeInsets.all(40),
      child: SizedBox(
        width: 980,
        child: DefaultTabController(
          length: _groups.length,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 6),
              child: Row(children: [
                const GoldTitle('العبارات الثابتة', size: 26),
                const Spacer(),
                Text('الخانة الفارغة = الصيغة الأصلية (تظهر رمادية). {الرموز} تُملأ من بيانات الدعوى.',
                    style: const TextStyle(color: Lux.faint, fontSize: 12.5)),
              ]),
            ),
            TabBar(
              isScrollable: true,
              labelColor: Lux.goldLight,
              unselectedLabelColor: Lux.muted,
              indicatorColor: Lux.gold,
              tabs: [for (final g in _groups.keys) Tab(text: g)],
            ),
            Expanded(
              child: TabBarView(children: [
                for (final g in _groups.values)
                  ListView(padding: const EdgeInsets.all(24), children: [
                    for (final e in g)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: LuxField(
                          label: e.list ? '${e.label} (فقرة لكل بند، يفصل بينها سطر فارغ؛ # لعنوان مجموعة)' : e.label,
                          value: values[e.key] ?? '',
                          hint: e.list
                              ? parasToText(List<String>.from(e.read(defaults) as List))
                              : e.read(defaults).toString(),
                          lines: e.list ? 4 : 2,
                          onChanged: (v) => values[e.key] = v,
                        ),
                      ),
                  ]),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 18),
              child: Row(children: [
                TextButton.icon(
                  onPressed: () async {
                    if (await confirm(ctx, 'إرجاع كل العبارات؟', 'تعود كل العبارات إلى صيغتها الأصلية.', ok: 'إرجاع')) {
                      values.updateAll((k, v) => '');
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    }
                  },
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('إرجاع الأصل'),
                ),
                const Spacer(),
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                const SizedBox(width: 8),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
              ]),
            ),
          ]),
        ),
      ),
    ),
  );
  if (saved != true) return;
  final out = <String, dynamic>{};
  // نحتفظ بأي مفاتيح أخرى موجودة في الملف لم يعرضها المحرر
  for (final e in current.entries) {
    out[e.key] = e.value;
  }
  for (final g in _groups.values) {
    for (final e in g) {
      final v = (values[e.key] ?? '').trim();
      if (v.isEmpty) {
        out.remove(e.key);
      } else {
        out[e.key] = e.list ? textToParas(v) : v;
      }
    }
  }
  app.savePhrases(out);
  if (context.mounted) toast(context, 'حُفظت العبارات.');
}
