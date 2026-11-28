/// Small formatting helpers shared by every screen.
library;

/// 60 → "60 kg", 62.5 → "62.5 kg".
String kg(double value) =>
    '${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)} kg';

/// 75 → "1:15". Under an hour is m:ss; longer is h:mm:ss.
String clock(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

/// 3900 seconds → "1 h 5 min", 300 → "5 min", 40 → "<1 min".
String duration(int seconds) {
  if (seconds < 60) return '<1 min';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

/// 4350.0 → "4,350".
String thousands(num value) {
  final digits = value.round().toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Thu, 27 Nov".
String shortDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

/// Turns total kilos lifted into something you can picture. Plain code,
/// so it's always right.
String volumeComparison(double kilos) {
  const things = [
    (5000.0, 'elephant', 'elephants', '🐘'),
    (1500.0, 'hippo', 'hippos', '🦛'),
    (700.0, 'cow', 'cows', '🐄'),
    (400.0, 'grand piano', 'grand pianos', '🎹'),
    (190.0, 'lion', 'lions', '🦁'),
    (60.0, 'goat', 'goats', '🐐'),
    (4.5, 'cat', 'cats', '🐈'),
  ];
  for (final (weight, one, many, emoji) in things) {
    if (kilos >= weight) {
      final count = kilos / weight;
      final n = count >= 10
          ? count.round().toString()
          : count.toStringAsFixed(1);
      final label = n == '1.0' ? 'a whole $one' : '$n $many';
      return "That's like lifting $label $emoji";
    }
  }
  return 'Every rep counts. Even the tiny ones 🐣';
}
