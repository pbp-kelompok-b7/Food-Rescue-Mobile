// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../services/request_service.dart';
import '../services/reservation_service.dart';
import 'pickup_page.dart';
import 'request_board_page.dart';
import 'reservations/reservation_inbox_page.dart';
import 'supply_listing_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.reservationService});

  final ReservationService? reservationService;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;
  bool _requestTabVisited = false;
  bool _reservationTabVisited = false;
  late final ApiClient _apiClient = ApiClient();
  late final RequestService _requestService = RequestService(_apiClient);
  late final ReservationService _reservationService =
      widget.reservationService ?? ReservationService(_apiClient);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Food Rescue')),
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            const SupplyListingPage(),
            if (_requestTabVisited)
              RequestBoardPage(
                service: _requestService,
                reservationService: _reservationService,
              )
            else
              const SizedBox.shrink(),
            if (_reservationTabVisited)
              ReservationInboxPage(service: _reservationService)
            else
              const SizedBox.shrink(),
            const PickupPage(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
            if (index == 1) _requestTabVisited = true;
            if (index == 2) _reservationTabVisited = true;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            label: 'Supply',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            label: 'Request',
          ),
          NavigationDestination(
            icon: Icon(Icons.handshake_outlined),
            label: 'Reservasi',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_available_outlined),
            label: 'Pickup',
          ),
        ],
      ),
    );
  }
}
