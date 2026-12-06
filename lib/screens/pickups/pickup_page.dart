import 'package:flutter/material.dart';

import '../../models/pickup.dart';
import 'pickup_list_page.dart';

/// Entry point used by the existing bottom navigation.
class PickupPage extends StatelessWidget {
  const PickupPage({super.key, this.pickups = const []});

  final List<Pickup> pickups;

  @override
  Widget build(BuildContext context) => PickupListPage(pickups: pickups);
}
