import 'package:flutter/material.dart';

import '../../services/pickup_service.dart';
import '../../services/reservation_service.dart';
import 'pickup_list_page.dart';

/// Entry point used by the existing bottom navigation.
class PickupPage extends StatelessWidget {
  const PickupPage({super.key, this.pickupService, this.reservationService});

  final PickupService? pickupService;
  final ReservationService? reservationService;

  @override
  Widget build(BuildContext context) =>
      PickupListPage(
        pickupService: pickupService,
        reservationService: reservationService,
      );
}
