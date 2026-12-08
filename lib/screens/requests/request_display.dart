import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/resource_request.dart';

const requestWibOffset = Duration(hours: 7);
const requestMobileWidth = 390.0;
const requestControlHeight = 44.0;
const requestPageColor = Color(0xFFFBFAF7);
const requestIllustrationColor = Color(0xFFE8F2E8);
const requestSelectionColor = Color(0xFFE6F2E8);
const requestCardShadow = BoxShadow(
  color: Color(0x0A000000),
  offset: Offset(0, 4),
  blurRadius: 12,
);

const requestButtonSize = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size(0, requestControlHeight)),
  visualDensity: VisualDensity.standard,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

ButtonStyle requestSecondaryButton(ColorScheme colors) =>
    requestButtonSize.merge(
      OutlinedButton.styleFrom(
        foregroundColor: colors.onSurface,
        backgroundColor: colors.surface,
        side: BorderSide(color: colors.outline),
      ),
    );

String requestReference(int id) => 'RQ-${id.toString().padLeft(3, '0')}';

String formatRequestShortDeadline(DateTime deadline) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final jakarta = deadline.toUtc().add(requestWibOffset);
  return '${jakarta.day} ${months[jakarta.month - 1]}, '
      '${DateFormat('HH.mm').format(jakarta)}';
}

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

String? requestResourceTypeLabel(String? resourceType) =>
    switch (resourceType) {
      'COMPOSTABLE_FOOD_WASTE' => 'Bahan organik',
      'PACKAGED_FOOD_SURPLUS' => 'Makanan kemasan',
      _ => null,
    };

String requestUseLabel(String intendedUse) => switch (intendedUse) {
  'HUMAN_CONSUMPTION' => 'Konsumsi manusia',
  'COMPOSTING' => 'Kompos',
  'BSF' => 'Budidaya BSF',
  'ANIMAL_FEED' => 'Pakan hewan',
  'UPCYCLING' => 'Upcycling',
  _ => intendedUse.replaceAll('_', ' '),
};

String requestBoardBudgetLabel(ResourceRequest request) {
  final maxUnitPrice = request.maxUnitPrice;
  if (request.donateOnly) return 'Donasi saja';
  if (maxUnitPrice == null) return 'Terima donasi atau penjualan';
  final number = num.tryParse(maxUnitPrice);
  final price = number == null
      ? maxUnitPrice
      : NumberFormat.decimalPattern('id_ID').format(number);
  return 'Maks. Rp$price / ${request.unit.toLowerCase()}';
}

String formatRequestDecimal(String value) => value.contains('.')
    ? value
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '')
          .replaceFirst('.', ',')
    : value;

String formatRequestQuantity(String quantity, String unit) {
  final unitLabel = switch (unit.toLowerCase()) {
    'pcs' => 'buah',
    'box' => 'boks',
    _ => unit.toLowerCase(),
  };
  return '${formatRequestDecimal(quantity)} $unitLabel';
}

String formatRequestDeadline(DateTime deadline) {
  final jakarta = deadline.toUtc().add(requestWibOffset);
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return '${jakarta.day} ${months[jakarta.month - 1]} ${jakarta.year}, '
      '${DateFormat('HH.mm').format(jakarta)} WIB';
}

const _requestStatusNames = {
  'OPEN': 'Terbuka',
  'ALLOCATED': 'Dialokasikan',
  'FULFILLED': 'Terpenuhi',
  'CLOSED': 'Ditutup',
  'EXPIRED': 'Kedaluwarsa',
};

Iterable<String> get requestStatusCodes => _requestStatusNames.keys;

String requestStatusName(String code) => _requestStatusNames[code] ?? code;

String requestStatusLabel(ResourceRequest request) =>
    request.isArchived ? 'Diarsipkan' : requestStatusName(request.status);
