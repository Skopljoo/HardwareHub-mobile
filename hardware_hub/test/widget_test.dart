// Ovaj fajl postoji namjerno: `flutter create .` tada ne generiše
// default test koji referencira nepostojeći `MyApp`.
import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_hub/core/utils/format.dart';

void main() {
  test('formatiranje cijena', () {
    expect(Fmt.number(1234.5), '1.234,50');
    expect(Fmt.km(99), '99,00 KM');
    expect(Fmt.number(1999.99, decimals: 0), '2.000');
  });
}
