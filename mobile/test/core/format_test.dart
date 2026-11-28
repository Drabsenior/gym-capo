import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/format/format.dart';

void main() {
  test('kg drops a trailing .0', () {
    expect(kg(60), '60 kg');
    expect(kg(62.5), '62.5 kg');
  });

  test('clock and duration', () {
    expect(clock(const Duration(seconds: 75)), '1:15');
    expect(clock(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
    expect(duration(40), '<1 min');
    expect(duration(3900), '1 h 5 min');
  });

  test('thousands separators', () {
    expect(thousands(4350), '4,350');
    expect(thousands(1234567), '1,234,567');
    expect(thousands(900), '900');
  });

  test('volume becomes something you can picture', () {
    expect(volumeComparison(3000), "That's like lifting 2.0 hippos 🦛");
    expect(volumeComparison(5000), "That's like lifting a whole elephant 🐘");
    expect(volumeComparison(500), "That's like lifting 1.3 grand pianos 🎹");
    expect(volumeComparison(0), contains('Every rep counts'));
  });
}
