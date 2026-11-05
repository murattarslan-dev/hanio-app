import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/dashboard/logic/greeting.dart';

void main() {
  test('greetingFor: saate gore selamlama', () {
    DateTime at(int h) => DateTime(2026, 11, 5, h, 30);
    expect(greetingFor(at(5)), 'Günaydın');
    expect(greetingFor(at(11)), 'Günaydın');
    expect(greetingFor(at(12)), 'İyi günler');
    expect(greetingFor(at(17)), 'İyi günler');
    expect(greetingFor(at(18)), 'İyi akşamlar');
    expect(greetingFor(at(21)), 'İyi akşamlar');
    expect(greetingFor(at(22)), 'İyi geceler');
    expect(greetingFor(at(2)), 'İyi geceler');
  });
}
