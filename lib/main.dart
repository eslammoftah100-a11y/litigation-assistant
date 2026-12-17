import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'about_info.dart';
import 'app_state.dart';
import 'ui/about_screen.dart';
import 'ui/lawsuits_screen.dart';
import 'ui/home_screen.dart';
import 'ui/library_screen.dart';
import 'ui/references_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.load();
  runApp(ChangeNotifierProvider.value(value: state, child: const LitigationApp()));
}

class LitigationApp extends StatelessWidget {
  const LitigationApp({super.key, this.home});
  final Widget? home;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: AboutInfo.appName,
        debugShowCheckedModeBanner: false,
        theme: Lux.theme(),
        locale: const Locale('ar', 'EG'),
        supportedLocales: const [Locale('ar', 'EG')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: home ?? const SplashScreen(),
      );
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 2300), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (_, a, __) => FadeTransition(opacity: a, child: const AppShell()),
      ));
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(colors: [Color(0xFF1E2229), Lux.bg], radius: 1.1),
        ),
        child: Center(
          child: FadeTransition(
            opacity: fade,
            child: ScaleTransition(
              scale: Tween(begin: .94, end: 1.0).animate(fade),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const ScalesMark(size: 110),
                const SizedBox(height: 22),
                const GoldTitle(AboutInfo.appName, size: 52),
                const SizedBox(height: 6),
                const Text(AboutInfo.appTagline, style: TextStyle(color: Lux.muted, fontSize: 16)),
                const SizedBox(height: 40),
                Container(width: 180, height: 1, decoration: const BoxDecoration(gradient: Lux.goldGradient)),
                const SizedBox(height: 16),
                const Text(AboutInfo.credit,
                    style: TextStyle(color: Lux.goldLight, fontSize: 14, letterSpacing: .3, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// الهيكل الرئيسي: شريط تنقل جانبي فاخر وصفحات.
class AppShell extends StatefulWidget {
  const AppShell({super.key, this.initial = 0});
  final int initial;
  @override
  State<AppShell> createState() => AppShellState();
}

class AppShellState extends State<AppShell> {
  late int index = widget.initial;

  void go(int i) => setState(() => index = i);

  static const _items = [
    (Icons.dashboard_outlined, Icons.dashboard, 'الرئيسية'),
    (Icons.folder_copy_outlined, Icons.folder_copy, 'الدعاوى'),
    (Icons.menu_book_outlined, Icons.menu_book, 'مكتبة الدفوع'),
    (Icons.history_edu_outlined, Icons.history_edu, 'مرجع المذكرات'),
    (Icons.tune_outlined, Icons.tune, 'الإعدادات'),
    (Icons.info_outline, Icons.info, 'عن التطبيق'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onNavigate: go),
      const LawsuitsScreen(),
      const LibraryScreen(),
      const ReferencesScreen(),
      const SettingsScreen(),
      const AboutScreen(),
    ];
    return Scaffold(
      body: Row(children: [
        Container(
          width: 230,
          decoration: const BoxDecoration(
            color: Lux.panel,
            border: BorderDirectional(end: BorderSide(color: Lux.line)),
          ),
          child: Column(children: [
            const SizedBox(height: 28),
            const ScalesMark(size: 54),
            const SizedBox(height: 10),
            const GoldTitle(AboutInfo.appName, size: 26),
            const SizedBox(height: 26),
            for (var i = 0; i < _items.length; i++)
              _NavItem(
                icon: index == i ? _items[i].$2 : _items[i].$1,
                label: _items[i].$3,
                selected: index == i,
                onTap: () => go(i),
              ),
            const Spacer(),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Column(children: [
                Text(AboutInfo.credit, style: TextStyle(color: Lux.faint, fontSize: 11)),
                SizedBox(height: 2),
                Text('الإصدار \u200E${AboutInfo.version}\u200E', style: TextStyle(color: Lux.faint, fontSize: 10)),
              ]),
            ),
          ]),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: KeyedSubtree(key: ValueKey(index), child: pages[index]),
          ),
        ),
      ]),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        child: Material(
          color: selected ? Lux.gold.withValues(alpha: .10) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: selected ? Lux.goldDeep : Colors.transparent),
              ),
              child: Row(children: [
                Icon(icon, size: 20, color: selected ? Lux.goldLight : Lux.muted),
                const SizedBox(width: 12),
                Text(label,
                    style: TextStyle(
                        color: selected ? Lux.ivory : Lux.muted, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
              ]),
            ),
          ),
        ),
      );
}
