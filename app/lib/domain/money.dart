/// Money is always a whole number of paise. Nothing here touches a double.
library;

/// One crore rupees. Keeps every sum exact, including on the web.
const maxAmountPaise = 1000000000;

final _amount = RegExp(r'^₹?\s*(\d+|\d{1,2}(?:,\d{2})*,\d{3}|\d{1,3}(?:,\d{3})+)(?:\.(\d{1,2}))?$');

/// Reads a positive rupee amount, or returns null if it is not clearly one.
int? parseRupees(String text) {
  final normalized = text.trim().replaceAllMapped(
    RegExp('[०-९]'),
    (digit) => (digit[0]!.codeUnitAt(0) - 0x0966).toString(),
  );
  final match = _amount.firstMatch(normalized);
  if (match == null) return null;
  final digits = match[1]!.replaceAll(',', '');
  if (digits.length > 9) return null;
  final paise = int.parse(digits) * 100 + int.parse((match[2] ?? '').padRight(2, '0'));
  return paise > 0 && paise <= maxAmountPaise ? paise : null;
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
