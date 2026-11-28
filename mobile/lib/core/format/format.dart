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

/// The date part only, as the API wants it: "2026-11-28".
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// "2026-11-28" → a local midnight DateTime.
DateTime parseDate(String iso) {
  final p = iso.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// Midnight at the start of [d]'s day.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "November 2026".
String monthTitle(DateTime d) => '${_monthNames[d.month - 1]} ${d.year}';

/// "28 Nov".
String dayMonth(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// −0.45 → "−0.5 kg", 1.2 → "+1.2 kg". A real minus sign, which reads
/// better than a hyphen.
String signedKg(double v) {
  final rounded = (v * 10).round() / 10;
  if (rounded == 0) return '±0 kg';
  final sign = rounded > 0 ? '+' : '−';
  return '$sign${kg(rounded.abs())}';
}

/// 0 → "today", 1 → "1 day", 5 → "5 days".
String days(int n) => switch (n) {
  0 => 'today',
  1 => '1 day',
  _ => '$n days',
};
