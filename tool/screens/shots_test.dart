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
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../test/core_test.dart' show samplePetition;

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

    final id = app.cases.first.id;
    for (var s = 0; s < 5; s++) {
      await t.pumpWidget(wrap(CaseScreen(key: ValueKey('c$s'), caseId: id, initialStep: s)));
      await t.pump(const Duration(milliseconds: 400));
      await _shot(t, 'case_$s');
    }
  });
}
