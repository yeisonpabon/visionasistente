import 'package:flutter_test/flutter_test.dart';
import 'package:vision_accesible/main.dart';

void main() {
  test('detects the wake phrase without a following command', () {
    expect(comandoDespuesDeActivacion('¡Oye, Visión!'), '');
  });

  test('extracts a command after the wake phrase', () {
    expect(
      comandoDespuesDeActivacion('Oye Visión, ¿qué hora es?'),
      'que hora es',
    );
  });

  test('does not match the wake phrase inside another word', () {
    expect(comandoDespuesDeActivacion('Oye visionario, dime la hora'), isNull);
  });
}
