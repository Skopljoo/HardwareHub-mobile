/// Formatiranje cijena i datuma bez dodatnih paketa.
class Fmt {
  Fmt._();

  /// Fiksni kurs konvertibilne marke: 1 EUR = 1.95583 KM.
  static const double kmPerEur = 1.95583;

  static double toEur(double km) => km / kmPerEur;

  static String _group(int value) {
    final s = value.abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return (value < 0 ? '-' : '') + buf.toString();
  }

  /// 1234.5 -> "1.234,50"
  static String number(double v, {int decimals = 2}) {
    final rounded = (v.abs() * 100).round() / 100;
    final whole = rounded.truncate();
    final sign = v < 0 ? '-' : '';
    if (decimals == 0) return sign + _group(v.abs().round());
    final frac = ((rounded - whole) * 100).round().toString().padLeft(2, '0');
    return '$sign${_group(whole)},$frac';
  }

  static String km(double v, {int decimals = 2}) => '${number(v, decimals: decimals)} KM';
  static String eur(double km, {int decimals = 2}) => '€ ${number(toEur(km), decimals: decimals)}';

  static String watts(int w) => '$w W';

  static String date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}.';
}
