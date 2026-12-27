/// Money is always a whole number of paise. Nothing here touches a double.
library;

/// One crore rupees. Keeps every sum exact, including on the web.
const maxAmountPaise = 1000000000;

final _amount = RegExp(r'^₹?\s*(\d+|\d{1,2}(?:,\d{2})*,\d{3}|\d{1,3}(?:,\d{3})+)(?:\.(\d{1,2}))?$');

// Each of these scripts has ten consecutive digits starting at its own zero.
final _digits = <String, String>{
  for (final zero in '०০੦૦୦௦౦೦൦'.codeUnits)
    for (var i = 0; i < 10; i++) String.fromCharCode(zero + i): '$i',
};
final _localDigit = RegExp('[${_digits.keys.join()}]');

/// Accept digits from every language in the picker, including mixed keyboard input.
String latinDigits(String text) => text.replaceAllMapped(_localDigit, (m) => _digits[m[0]]!);

/// Reads a positive rupee amount, or returns null if it is not clearly one.
int? parseRupees(String text) {
  final match = _amount.firstMatch(latinDigits(text.trim()));
  if (match == null) return null;
  final digits = match[1]!.replaceAll(',', '');
  if (digits.length > 9) return null;
  final paise = int.parse(digits) * 100 + int.parse((match[2] ?? '').padRight(2, '0'));
  return paise > 0 && paise <= maxAmountPaise ? paise : null;
}

/// For the side of a chart, such as ₹500, ₹15K or ₹2.5L.
String shortRupees(int paise) {
  final rupees = paise ~/ 100;
  if (rupees < 10000) return formatPaise(rupees * 100);
  final (unit, name) = rupees < 100000 ? (1000, 'K') : (100000, 'L');
  final number = (rupees / unit).toStringAsFixed(1);
  return '₹${number.endsWith('.0') ? number.substring(0, number.length - 2) : number}$name';
}

/// Shows paise with Indian digit grouping, and only shows paise when there are some.
String formatPaise(int paise) {
  final whole = (paise.abs() ~/ 100).toString();
  final part = paise.abs() % 100;
  final grouped = whole.length <= 3
      ? whole
      : '${whole.substring(0, whole.length - 3).replaceAllMapped(RegExp(r'\B(?=(\d{2})+$)'), (_) => ',')},${whole.substring(whole.length - 3)}';
  return '${paise < 0 ? '−' : ''}₹$grouped${part == 0 ? '' : '.${part.toString().padLeft(2, '0')}'}';
}
