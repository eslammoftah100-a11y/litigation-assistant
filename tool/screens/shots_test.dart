// لقطات شاشة للمراجعة (تُشغَّل محلياً فقط):
// LA_PACK=<حزمة.zip> LA_SHOTS=<مجلد> flutter test tool/screens/shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litigation_assistant/app_state.dart';
import 'package:litigation_assistant/core/analyzer.dart';
import 'package:litigation_assistant/core/models.dart';
import 'package:litigation_assistant/main.dart';
import 'package:litigation_assistant/ui/case_screen.dart';
import 'package:litigation_assistant/ui/lawsuit_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../test/core_test.dart' show samplePetition, sampleJudgment;

Future<void> _font(String family, List<String> paths) async {
  final l = FontLoader(family);
  for (final p in paths) {
    l.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
  }
  await l.load();
}

Future<void> _shot(WidgetTester t, String name) async {
  final out = Platform.environment['LA_SHOTS'] ?? '/tmp/la_shots';
  Directory(out).createSync(recursive: true);
  final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
  final image = await t.runAsync(() => boundary.toImage(pixelRatio: 1));
  final bytes = await t.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
  File('$out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('لقطات', (t) async {
    await t.runAsync(() async {
      await _font('Amiri', ['assets/fonts/Amiri-Regular.ttf', 'assets/fonts/Amiri-Bold.ttf']);
      await _font('Cairo', ['assets/fonts/Cairo-Variable.ttf']);
      await _font('MaterialIcons', ['/opt/fl/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    });
    t.view.physicalSize = const Size(1440, 900);
    t.view.devicePixelRatio = 1;
    final root = Directory.systemTemp.createTempSync('la_').path;
    late AppState app;
    await t.runAsync(() async {
      app = await AppState.load(rootOverride: root);
      final pack = Platform.environment['LA_PACK'];
      if (pack != null) app.importPack(File(pack));
      final c = app.newCase(MemoKind.petitionReply)
        ..caseNo = '1111'
        ..caseYear = '27'
        ..plaintiff = 'شركة النموذج التجريبي للتجارة'
        ..regNo = '000000000'
        ..years = '2019/2021'
        ..committeeName = 'اللجنة المدمجة الثالثة'
        ..appealNo = '1234'
        ..appealYear = '2025'
        ..sessionDate = '10/03/2026'
        ..sourceText = samplePetition
        ..points = extractPoints(samplePetition);
      for (final p in c.points) {
        final m = matchDefenses('${p.title}\n${p.source}', app.library, c.kind, top: 1);
        if (m.isNotEmpty) applyDefense(p, m.first.defense);
        if (p.claim.isEmpty) p.claim = p.source.split('\n').last;
      }
      app.saveCase(c);
      final j = app.newCase(MemoKind.judgmentOpinion);
      final g = guessJudgment(sampleJudgment);
      j
        ..caseNo = '1111'
        ..caseYear = '27'
        ..plaintiff = 'شركة النموذج التجريبي للتجارة'
        ..years = '2019'
        ..judgmentCourt = g.court ?? ''
        ..judgmentCircuit = g.circuit ?? ''
        ..judgmentSession = g.session ?? ''
        ..judgmentOperative = g.operative ?? ''
        ..judgmentReasons = g.reasons
        ..sourceText = sampleJudgment
        ..points = [
          DisputePoint(
              title: 'مخالفة الحكم للثابت بالأوراق بشأن الإيرادات التقديرية',
              response: ['أقام الحكم قضاءه على انتظام الدفاتر، في حين أن الثابت من تقرير الفحص أن الشركة لم تقدم مستندات التكاليف.']),
        ]
        ..chat = [
          ChatMsg(fromUser: true, text: 'ما أقوى سبب للطعن على هذا الحكم؟'),
          ChatMsg(fromUser: false, text: 'أقوى الأسباب مخالفة الحكم للثابت بالأوراق، إذ اعتد بانتظام الدفاتر دون بحث مستندات التكاليف التي لم تقدمها الشركة أمام الفحص {يُستكمل من الأوراق}.'),
        ];
      app.saveCase(j);
      final l = app.lawsuitOf(j)!;
      l
        ..court = 'القضاء الإداري بالبحيرة'
        ..circuit = 'الدائرة الأولى ضرائب'
        ..filedOn = '12/04/2026'
        ..sltBranch = 'دمنهور ثان'
        ..judgmentResult = 'ضد المصلحة'
        ..nextSession = ''
        ..sessions = [
          SessionEntry(date: '14/06/2026', decision: 'للاطلاع والمذكرات'),
          SessionEntry(date: '20/09/2026', decision: 'حجز الدعوى للحكم'),
          SessionEntry(date: '15/11/2026', decision: 'صدر الحكم'),
        ];
      l.moveTo(LawsuitStatus.inSessions, date: '14/06/2026');
      l.moveTo(LawsuitStatus.reservedForJudgment, date: '20/09/2026');
      l.moveTo(LawsuitStatus.judged, date: '15/11/2026', note: 'ضد المصلحة');
      final dir = Directory.systemTemp.createTempSync('la_att_');
      for (final (n, c) in [
        ('عريضة الدعوى.pdf', AttachmentCategory.petition),
        ('مذكرة الدفاع.docx', AttachmentCategory.defenseMemo),
        ('الحكم.pdf', AttachmentCategory.judgment),
      ]) {
        final f = File('${dir.path}/$n')..writeAsStringSync('x');
        l.attachments.add(Attachment(file: app.storage.addAttachment(l, f), category: c));
      }
      app.saveLawsuit(l);
      final pl = app.lawsuitOf(c)!;
      pl
        ..nextSession = formatDmy(DateTime.now().add(const Duration(days: 5)))
        ..sltBranch = 'دمنهور ثان';
      pl.moveTo(LawsuitStatus.inSessions);
      app.saveLawsuit(pl);
    });

    Widget wrap(Widget home) => RepaintBoundary(
          key: const ValueKey('shot'),
          child: ChangeNotifierProvider.value(value: app, child: LitigationApp(key: UniqueKey(), home: home)),
        );

    for (final (i, name) in [(0, 'home'), (1, 'cases'), (2, 'library'), (3, 'references'), (4, 'settings'), (5, 'about')]) {
      await t.pumpWidget(wrap(AppShell(key: ValueKey(i), initial: i)));
      await t.pump(const Duration(milliseconds: 400));
      await _shot(t, name);
    }
    await t.pumpWidget(wrap(const SplashScreen()));
    await t.pump(const Duration(milliseconds: 1500));
    await _shot(t, 'splash');
    await t.pump(const Duration(seconds: 3));
    await t.pump(const Duration(seconds: 1));

    final id = app.cases.firstWhere((x) => x.kind == MemoKind.petitionReply).id;
    for (var s = 0; s < 6; s++) {
      await t.pumpWidget(wrap(CaseScreen(key: ValueKey('c$s'), caseId: id, initialStep: s)));
      await t.pump(const Duration(milliseconds: 400));
      await _shot(t, 'case_$s');
    }
    final lid = app.lawsuits.firstWhere((x) => x.status == LawsuitStatus.judged).id;
    for (var s = 0; s < 4; s++) {
      await t.pumpWidget(wrap(LawsuitScreen(key: ValueKey('l$s'), lawsuitId: lid, initialTab: s)));
      await t.pump(const Duration(milliseconds: 400));
      await _shot(t, 'lawsuit_$s');
    }
    final jid = app.cases.firstWhere((x) => x.kind == MemoKind.judgmentOpinion).id;
    for (final s in [0, 2, 4, 5]) {
      await t.pumpWidget(wrap(CaseScreen(key: ValueKey('j$s'), caseId: jid, initialStep: s)));
      await t.pump(const Duration(milliseconds: 400));
      await _shot(t, 'judgment_$s');
    }
  });
}
