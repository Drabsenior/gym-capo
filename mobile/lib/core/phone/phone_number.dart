import 'package:equatable/equatable.dart';

class Country {
  const Country({
    required this.name,
    required this.flag,
    required this.dialCode,
    required this.length,
    this.mobilePrefixes = const [],
  });

  final String name;
  final String flag;
  final String dialCode;

  /// Digits after the country code.
  final int length;

  /// First digits of a mobile number, for an early "that's not right" hint.
  final List<String> mobilePrefixes;
}

const ethiopia = Country(
  name: 'Ethiopia',
  flag: '🇪🇹',
  dialCode: '+251',
  length: 9,
  mobilePrefixes: ['9', '7'],
);

const countries = [
  ethiopia,
  Country(
    name: 'Kenya',
    flag: '🇰🇪',
    dialCode: '+254',
    length: 9,
    mobilePrefixes: ['7', '1'],
  ),
  Country(
    name: 'United Arab Emirates',
    flag: '🇦🇪',
    dialCode: '+971',
    length: 9,
    mobilePrefixes: ['5'],
  ),
  Country(
    name: 'United Kingdom',
    flag: '🇬🇧',
    dialCode: '+44',
    length: 10,
    mobilePrefixes: ['7'],
  ),
  Country(name: 'United States', flag: '🇺🇸', dialCode: '+1', length: 10),
];

/// A phone number being typed on the keypad. Immutable: every key press
/// returns a new value, which keeps the widget that shows it simple.
class PhoneNumber extends Equatable {
  const PhoneNumber(this.country, [this.digits = '']);

  final Country country;
  final String digits;

  PhoneNumber add(String digit) {
    // People type the local trunk zero (0912…); the country code replaces it.
    if (digits.isEmpty && digit == '0') return this;
    if (digits.length >= country.length) return this;
    return PhoneNumber(country, digits + digit);
  }

  PhoneNumber backspace() => digits.isEmpty
      ? this
      : PhoneNumber(country, digits.substring(0, digits.length - 1));

  PhoneNumber withCountry(Country next) => PhoneNumber(
    next,
    digits.length > next.length ? digits.substring(0, next.length) : digits,
  );

  /// A hint as soon as the first digit can't be right, so users don't type
  /// the whole thing first.
  String? get problem {
    if (digits.isEmpty || country.mobilePrefixes.isEmpty) return null;
    if (country.mobilePrefixes.contains(digits[0])) return null;
    return '${country.name} mobile numbers start with '
        '${country.mobilePrefixes.join(' or ')}.';
  }

  bool get isValid => digits.length == country.length && problem == null;

  /// What the API stores: +251912345678.
  String get e164 => '${country.dialCode}$digits';

  /// "912 345 678": groups of three, the last group takes the rest.
  String get formatted {
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 3 || i == 6) out.write(' ');
      out.write(digits[i]);
    }
    return out.toString();
  }

  @override
  List<Object?> get props => [country.dialCode, digits];
}
