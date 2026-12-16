/// أدوات اللغة العربية: التطبيع، تنوين الفتح، الترتيب، وتفقيط المبالغ.
library;

final _diacritics = RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');

/// تطبيع للبحث والمطابقة فقط (لا يُستخدم في نص المذكرة).
String normalizeAr(String s) {
  var t = s.replaceAll(_diacritics, '');
  t = t
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  t = toWesternDigits(t);
  return t.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
}

/// الأرقام العربية الهندية إلى أرقام غربية.
String toWesternDigits(String s) {
  const east = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = east.indexOf(ch);
    final j = persian.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (j >= 0) {
      b.write(j);
    } else {
      b.write(ch);
    }
  }
  return b.toString();
}

/// القاعدة الإملائية المعتمدة: تنوين الفتح على الألف (اً) لا (ًا).
String fixTanween(String s) => s.replaceAll('ًا', 'اً');

const _ordinals = [
  'أولاً', 'ثانياً', 'ثالثاً', 'رابعاً', 'خامساً', 'سادساً', 'سابعاً', 'ثامناً',
  'تاسعاً', 'عاشراً', 'حادي عشر', 'ثاني عشر', 'ثالث عشر', 'رابع عشر',
  'خامس عشر', 'سادس عشر', 'سابع عشر', 'ثامن عشر', 'تاسع عشر', 'عشرون',
];

/// الترتيب بالحروف: أولاً، ثانياً، ...
String ordinalAr(int n) => (n >= 1 && n <= _ordinals.length) ? _ordinals[n - 1] : '($n)';

const _ones = ['', 'واحد', 'اثنان', 'ثلاثة', 'أربعة', 'خمسة', 'ستة', 'سبعة', 'ثمانية', 'تسعة'];
const _teens = [
  'عشرة', 'أحد عشر', 'اثنا عشر', 'ثلاثة عشر', 'أربعة عشر', 'خمسة عشر',
  'ستة عشر', 'سبعة عشر', 'ثمانية عشر', 'تسعة عشر',
];
const _tens = ['', '', 'عشرون', 'ثلاثون', 'أربعون', 'خمسون', 'ستون', 'سبعون', 'ثمانون', 'تسعون'];
const _hundreds = [
  '', 'مائة', 'مائتان', 'ثلاثمائة', 'أربعمائة', 'خمسمائة', 'ستمائة', 'سبعمائة',
  'ثمانمائة', 'تسعمائة',
];

String _below1000(int n) {
  final parts = <String>[];
  final h = n ~/ 100;
  final r = n % 100;
  if (h > 0) parts.add(_hundreds[h]);
  if (r > 0) {
    if (r < 10) {
      parts.add(_ones[r]);
    } else if (r < 20) {
      parts.add(_teens[r - 10]);
    } else {
      final o = r % 10;
      final t = r ~/ 10;
      parts.add(o > 0 ? '${_ones[o]} و${_tens[t]}' : _tens[t]);
    }
  }
  return parts.join(' و');
}

/// (singular, dual, plural 3-10, accusative 11+)
const _scales = [
  ['', '', '', ''],
  ['ألف', 'ألفان', 'آلاف', 'ألف'],
  ['مليون', 'مليونان', 'ملايين', 'مليون'],
  ['مليار', 'ملياران', 'مليارات', 'مليار'],
];

String _withScale(int n, int scale) {
  if (scale == 0) return _below1000(n);
  final s = _scales[scale];
  if (n == 1) return s[0];
  if (n == 2) return s[1];
  if (n >= 3 && n <= 10) return '${_below1000(n)} ${s[2]}';
  return '${_below1000(n)} ${s[3]}';
}

/// تفقيط عدد صحيح: 8991860 ← ثمانية ملايين وتسعمائة وواحد وتسعون ألف وثمانمائة وستون
String numberToArabicWords(int n) {
  if (n == 0) return 'صفر';
  if (n < 0) return 'سالب ${numberToArabicWords(-n)}';
  final groups = <int>[];
  var x = n;
  while (x > 0) {
    groups.add(x % 1000);
    x ~/= 1000;
  }
  final parts = <String>[];
  for (var i = groups.length - 1; i >= 0; i--) {
    if (groups[i] == 0) continue;
    if (i >= _scales.length) return n.toString();
    parts.add(_withScale(groups[i], i));
  }
  return parts.join(' و');
}

/// «8991860 ج (ثمانية ملايين ... جنيهاً)» وفق قاعدة المذكرات: الرقم بلا فواصل والحروف بين قوسين.
String amountWithWords(int n) => '$n جنيه (${numberToArabicWords(n)} جنيهاً)';

/// قراءة رقم من نص قد يحوي فواصل أو أرقاماً عربية.
int? parseAmount(String s) {
  final t = toWesternDigits(s).replaceAll(RegExp(r'[,٬،\s]'), '');
  final m = RegExp(r'\d+').firstMatch(t);
  return m == null ? null : int.tryParse(m.group(0)!);
}
