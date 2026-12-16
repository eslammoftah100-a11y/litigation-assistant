/// تجريد النص من البيانات المعرِّفة قبل إرساله للذكاء الاصطناعي، وإعادتها بعد الرد على الجهاز.
library;

import 'arabic.dart';

class Anonymizer {
  final Map<String, String> _map = {}; // رمز ← الأصل
  int _n = 0;

  String _token(String kind, String original) {
    for (final e in _map.entries) {
      if (e.value == original) return e.key;
    }
    _n++;
    final t = '[$kind-$_n]';
    _map[t] = original;
    return t;
  }

  /// [names]: اسم الطاعن وأي أسماء أخرى معروفة. [numbers]: رقم التسجيل وأرقام أخرى.
  String hide(String text, {List<String> names = const [], List<String> numbers = const []}) {
    var t = text;
    for (final n in names.where((n) => n.trim().length >= 3)) {
      t = t.replaceAll(n.trim(), _token('اسم', n.trim()));
    }
    for (final n in numbers.where((n) => n.trim().length >= 4)) {
      t = t.replaceAll(n.trim(), _token('رقم', n.trim()));
      final w = toWesternDigits(n.trim());
      if (w != n.trim()) t = t.replaceAll(w, _token('رقم', n.trim()));
    }
    // الرقم القومي (14 رقماً)، والهواتف، والبريد
    t = t.replaceAllMapped(RegExp(r'(?<![0-9])[23][0-9]{13}(?![0-9])'), (m) => _token('رقم_قومي', m.group(0)!));
    t = t.replaceAllMapped(RegExp(r'(?<![0-9])01[0-25][0-9]{8}(?![0-9])'), (m) => _token('هاتف', m.group(0)!));
    t = t.replaceAllMapped(RegExp(r'[\w.\-+]+@[\w\-]+\.[\w.\-]+'), (m) => _token('بريد', m.group(0)!));
    // أرقام التسجيل الضريبي (9 أرقام عادة)
    t = t.replaceAllMapped(RegExp(r'(?<![0-9])[0-9]{9}(?![0-9])'), (m) => _token('رقم', m.group(0)!));
    return t;
  }

  String restore(String text) {
    var t = text;
    for (final e in _map.entries) {
      t = t.replaceAll(e.key, e.value);
    }
    return t;
  }

  int get count => _map.length;
}
