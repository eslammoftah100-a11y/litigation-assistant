import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../core/models.dart';
import 'theme.dart';

/// إطار صفحة موحد بعنوان.
class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.title, this.subtitle, this.actions = const [], required this.child, this.scroll = true});
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final head = Padding(
      padding: const EdgeInsets.fromLTRB(36, 30, 36, 18),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GoldTitle(title, size: 34),
            if (subtitle != null) Text(subtitle!, style: const TextStyle(color: Lux.muted, fontSize: 14)),
          ]),
        ),
        ...actions.expand((a) => [const SizedBox(width: 10), a]),
      ]),
    );
    final body = Padding(padding: const EdgeInsets.fromLTRB(36, 0, 36, 30), child: child);
    return Column(children: [
      head,
      Expanded(child: scroll ? SingleChildScrollView(child: body) : body),
    ]);
  }
}

extension AppCtx on BuildContext {
  AppState get app => read<AppState>();
}

/// قائمة فقرات ↔ نص بفقرات مفصولة بسطر فارغ.
String parasToText(List<String> xs) => xs.join('\n\n');
List<String> textToParas(String s) =>
    s.split(RegExp(r'\n\s*\n')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

/// حقل نص بحالة داخلية، يحفظ عند كل تغيير.
class LuxField extends StatefulWidget {
  const LuxField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.lines = 1,
    this.hint,
    this.width,
    this.helper,
  });
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final int lines;
  final String? hint;
  final double? width;
  final String? helper;

  @override
  State<LuxField> createState() => _LuxFieldState();
}

class _LuxFieldState extends State<LuxField> {
  late final _c = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(covariant LuxField old) {
    super.didUpdateWidget(old);
    if (widget.value != _c.text && widget.value != old.value) _c.text = widget.value;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = TextField(
      controller: _c,
      minLines: widget.lines,
      maxLines: widget.lines == 1 ? 1 : widget.lines + 12,
      onChanged: widget.onChanged,
      style: const TextStyle(fontSize: 14.5, height: 1.7),
      decoration: InputDecoration(labelText: widget.label, hintText: widget.hint, helperText: widget.helper,
          helperStyle: const TextStyle(color: Lux.faint, fontSize: 11.5), helperMaxLines: 2),
    );
    return widget.width == null ? f : SizedBox(width: widget.width, child: f);
  }
}

Future<bool> confirm(BuildContext context, String title, String body, {String ok = 'متابعة', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: const TextStyle(fontFamily: Lux.heading, fontSize: 22)),
      content: Text(body, style: const TextStyle(color: Lux.muted, height: 1.7)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: Lux.danger) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// نافذة انتظار أثناء عمل طويل.
Future<T> withBusy<T>(BuildContext context, String message, Future<T> Function() task) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.4, color: Lux.gold)),
          const SizedBox(width: 18),
          Flexible(child: Text(message, style: const TextStyle(height: 1.6))),
        ]),
      ),
    ),
  );
  try {
    return await task();
  } finally {
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.text, this.action});
  final IconData icon;
  final String title;
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 56, color: Lux.goldDeep),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(fontFamily: Lux.heading, fontSize: 24)),
            const SizedBox(height: 6),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Lux.muted, height: 1.7)),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ]),
        ),
      );
}

/// اختيار فرع هيئة قضايا الدولة: من القائمة أو كتابة فرع آخر.
class BranchField extends StatelessWidget {
  const BranchField({super.key, required this.value, required this.onChanged, this.width = 420});
  final String value;
  final ValueChanged<String> onChanged;
  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Autocomplete<String>(
          initialValue: TextEditingValue(text: value),
          optionsBuilder: (v) => sltBranches.where((b) => v.text.isEmpty || b.contains(v.text.trim())),
          onSelected: onChanged,
          fieldViewBuilder: (context, ctrl, focus, onSubmit) => TextField(
            controller: ctrl,
            focusNode: focus,
            onChanged: onChanged,
            decoration: const InputDecoration(
              labelText: 'فرع هيئة قضايا الدولة',
              hintText: 'دمنهور ثان',
              prefixText: 'هيئة قضايا الدولة – فرع ',
            ),
          ),
        ),
      );
}
