import 'package:flutter/material.dart';

import '../../services/pickup_service.dart';
import '../../services/reservation_service.dart';
import 'pickup_list_page.dart';

/// Entry point used by the existing bottom navigation.
class PickupPage extends StatelessWidget {
  const PickupPage({
    super.key,
    this.pickupService,
    this.reservationService,
    this.footer,
    this.onNavigate,
    this.onAccount,
    this.onSignIn,
  });

  final PickupService? pickupService;
  final ReservationService? reservationService;

  final Widget? footer;
  final ValueChanged<String>? onNavigate;
  final VoidCallback? onAccount;
  final Future<bool> Function()? onSignIn;

  @override
  Widget build(BuildContext context) => PickupListPage(
    pickupService: pickupService,
    reservationService: reservationService,
    footer: footer,
    onNavigate: onNavigate,
    onAccount: onAccount,
    onSignIn: onSignIn,
  );
}
