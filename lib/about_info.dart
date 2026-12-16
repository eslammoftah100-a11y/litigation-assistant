/// بيانات التطبيق والمصمم. الحقوق ثابتة ولا تُعدَّل من الإعدادات.
class AboutInfo {
  static const appName = 'مساعد الدعاوى';
  static const appTagline = 'منظومة إعداد مذكرات الدفاع في الدعاوى الضريبية';
  static const version = String.fromEnvironment('APP_VERSION', defaultValue: '0.1.0-dev');
  static const designer = 'إسلام مفتاح';
  static const designerEn = 'Eslam Moftah';
  static const credit = 'إعداد وتصميم: إسلام مفتاح';
  static const copyright = '© 2026 إسلام مفتاح — جميع الحقوق محفوظة';

  /// رقم التواصل (هاتف وواتساب) بطلب المصمم.
  static const phone = '01008245940';

  /// رابط واتساب بصيغة دولية لمصر: 01xxxxxxxxx ← 201xxxxxxxxx
  static String get whatsappUrl {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final intl = digits.startsWith('0') ? '20${digits.substring(1)}' : digits;
    return 'https://wa.me/$intl';
  }
}
