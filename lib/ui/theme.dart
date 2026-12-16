import 'package:material_ui/material_ui.dart';

/// هوية بصرية فاخرة: فحمي وذهبي.
class Lux {
  static const bg = Color(0xFF111317);
  static const panel = Color(0xFF181B20);
  static const card = Color(0xFF1F2329);
  static const cardHi = Color(0xFF262B33);
  static const line = Color(0xFF2E333C);
  static const gold = Color(0xFFC9A24B);
  static const goldLight = Color(0xFFE6C77A);
  static const goldDeep = Color(0xFF9C7A2E);
  static const ivory = Color(0xFFF1EADB);
  static const muted = Color(0xFFA7A193);
  static const faint = Color(0xFF6E6A61);
  static const danger = Color(0xFFD9776A);
  static const ok = Color(0xFF8DBE8A);

  static const goldGradient = LinearGradient(
    colors: [goldLight, gold, goldDeep],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const heading = 'Amiri';
  static const body = 'Cairo';

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: body,
      colorScheme: const ColorScheme.dark(
        primary: gold,
        onPrimary: Color(0xFF1A1408),
        secondary: goldLight,
        surface: card,
        onSurface: ivory,
        error: danger,
      ),
      scaffoldBackgroundColor: bg,
    );
    return base.copyWith(
      dividerColor: line,
      textTheme: base.textTheme.apply(bodyColor: ivory, displayColor: ivory, fontFamily: body),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF15181D),
        labelStyle: const TextStyle(color: muted),
        hintStyle: const TextStyle(color: faint),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: line)),
        enabledBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: line)),
        focusedBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: gold, width: 1.4)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: gold,
          foregroundColor: const Color(0xFF1A1408),
          textStyle: const TextStyle(fontFamily: body, fontWeight: FontWeight.w700, fontSize: 14),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: goldLight,
          side: const BorderSide(color: goldDeep),
          textStyle: const TextStyle(fontFamily: body, fontWeight: FontWeight.w600, fontSize: 14),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: goldLight)),
      dialogTheme: DialogThemeData(
        backgroundColor: panel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: line)),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: cardHi,
        contentTextStyle: TextStyle(color: ivory, fontFamily: body),
        behavior: SnackBarBehavior.floating,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? gold : muted),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? goldDeep : line),
      ),
      tooltipTheme: const TooltipThemeData(
        decoration: BoxDecoration(color: cardHi, borderRadius: BorderRadius.all(Radius.circular(6))),
        textStyle: TextStyle(color: ivory, fontFamily: body, fontSize: 12),
      ),
    );
  }
}

/// عنوان بخط أميري ذهبي.
class GoldTitle extends StatelessWidget {
  const GoldTitle(this.text, {super.key, this.size = 30});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (r) => Lux.goldGradient.createShader(r),
        child: Text(text,
            style: TextStyle(fontFamily: Lux.heading, fontSize: size, fontWeight: FontWeight.w700, color: Colors.white, height: 1.3)),
      );
}

/// بطاقة فاخرة بحد ذهبي خفيف.
class LuxCard extends StatelessWidget {
  const LuxCard({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.onTap, this.highlight = false});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Lux.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: highlight ? Lux.goldDeep : Lux.line),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
    if (onTap == null) return box;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: onTap, child: box),
    );
  }
}

/// زخرفة ميزان العدالة المرسومة (بلا صور خارجية).
class ScalesMark extends StatelessWidget {
  const ScalesMark({super.key, this.size = 56});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _ScalesPainter()),
      );
}

class _ScalesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()
      ..shader = Lux.goldGradient.createShader(Offset.zero & s)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.045
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..shader = Lux.goldGradient.createShader(Offset.zero & s);
    final w = s.width, h = s.height;
    // العمود والقاعدة
    canvas.drawLine(Offset(w * .5, h * .16), Offset(w * .5, h * .84), paint);
    canvas.drawLine(Offset(w * .3, h * .86), Offset(w * .7, h * .86), paint);
    canvas.drawCircle(Offset(w * .5, h * .13), w * .05, fill);
    // العارضة
    canvas.drawLine(Offset(w * .14, h * .26), Offset(w * .86, h * .26), paint);
    // الحبال والكفتان
    for (final x in [w * .2, w * .8]) {
      canvas.drawLine(Offset(x, h * .26), Offset(x - w * .1, h * .52), paint);
      canvas.drawLine(Offset(x, h * .26), Offset(x + w * .1, h * .52), paint);
      final pan = Path()
        ..moveTo(x - w * .14, h * .52)
        ..quadraticBezierTo(x, h * .68, x + w * .14, h * .52)
        ..close();
      canvas.drawPath(pan, fill);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// شارة صغيرة.
class Chip2 extends StatelessWidget {
  const Chip2(this.text, {super.key, this.color = Lux.gold});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: .5)),
        ),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12, top: 4),
        child: Row(children: [
          Container(width: 4, height: 20, decoration: BoxDecoration(gradient: Lux.goldGradient, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Text(text, style: const TextStyle(fontFamily: Lux.heading, fontSize: 21, fontWeight: FontWeight.w700, color: Lux.ivory)),
          const Spacer(),
          if (trailing != null) trailing!,
        ]),
      );
}

void toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg, style: TextStyle(color: error ? Lux.danger : Lux.ivory)),
    duration: Duration(seconds: error ? 6 : 3),
  ));
}
