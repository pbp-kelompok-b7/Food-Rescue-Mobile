import 'package:intl/intl.dart';

const _categoryLabels = {
  'prepared_meal': 'Makanan siap saji',
  'bakery': 'Roti dan kue',
  'snack': 'Makanan ringan',
  'coffee_grounds': 'Ampas kopi',
  'fruit_vegetable_scraps': 'Sisa buah dan sayuran',
  'eggshells': 'Cangkang telur',
};

String requestCategoryLabel(String category) =>
    _categoryLabels[category] ?? category.replaceAll('_', ' ');

String formatRequestDecimal(String value) => value.contains('.')
    ? value
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '')
          .replaceFirst('.', ',')
    : value;

String formatRequestQuantity(String quantity, String unit) {
  final unitLabel = switch (unit) {
    'PCS' => 'buah',
    'BOX' => 'boks',
    _ => unit.toLowerCase(),
  };
  return '${formatRequestDecimal(quantity)} $unitLabel';
}

String formatRequestDeadline(DateTime deadline) {
  final jakarta = deadline.toUtc().add(const Duration(hours: 7));
  return "${DateFormat('dd/MM/yyyy, HH.mm').format(jakarta)} WIB";
}
