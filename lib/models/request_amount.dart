final _decimal = RegExp(r'^([0-9]+)(?:\.([0-9]+))?$');

String requestDecimalInput(String value) => value.trim().replaceAll(',', '.');

/// Parses a nonnegative API decimal as an integer in the smallest unit.
BigInt? requestDecimalAmount(String? value, {required int places}) {
  if (value == null) return null;
  final match = _decimal.firstMatch(value);
  if (match == null) return null;
  final fraction = match[2] ?? '';
  if (fraction.length > places) return null;
  return BigInt.parse('${match[1]}${fraction.padRight(places, '0')}');
}

/// Parses a positive resource quantity in thousandths when its unit precision
/// is valid. Only kilograms may contain a fractional quantity.
BigInt? resourceQuantityAmount(String? value, {required String unit}) {
  final amount = requestDecimalAmount(
    requestDecimalInput(value ?? ''),
    places: 3,
  );
  if (amount == null || amount <= BigInt.zero) return null;
  if (unit.toLowerCase() != 'kg' && amount % BigInt.from(1000) != BigInt.zero) {
    return null;
  }
  return amount;
}
