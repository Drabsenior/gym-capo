import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/phone/phone_number.dart';

PhoneNumber typed(String digits, [Country country = ethiopia]) =>
    digits.split('').fold(PhoneNumber(country), (p, d) => p.add(d));

void main() {
  test('the local leading zero is dropped', () {
    expect(typed('0912345678').digits, '912345678');
  });

  test('formats in groups of three and builds E.164', () {
    final phone = typed('912345678');
    expect(phone.formatted, '912 345 678');
    expect(phone.e164, '+251912345678');
    expect(phone.isValid, isTrue);
  });

  test('stops at the country length', () {
    expect(typed('9123456789999').digits, '912345678');
  });

  test('flags a first digit that cannot start a mobile number', () {
    final phone = typed('5');
    expect(phone.problem, contains('start with 9 or 7'));
    expect(typed('512345678').isValid, isFalse);
  });

  test('switching country trims extra digits', () {
    final us = countries.firstWhere((c) => c.dialCode == '+1');
    final kenya = countries.firstWhere((c) => c.dialCode == '+254');
    expect(typed('2025550123', us).withCountry(kenya).digits, '202555012');
  });
}
