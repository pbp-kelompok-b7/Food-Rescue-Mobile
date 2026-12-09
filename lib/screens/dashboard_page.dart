import 'package:flutter/material.dart';

import '../data/food_rescue_api.dart';
import '../data/resource_updates.dart';
import '../services/request_service.dart';
import '../services/reservation_service.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.user,
    required this.api,
    required this.reservations,
    required this.requests,
    required this.onProfile,
    required this.children,
  });
  final Json user;
  final FoodRescueApi api;
  final ReservationService reservations;
  final RequestService requests;
  final VoidCallback onProfile;
  final List<Widget> children;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<List<int>> _counts = _load();

  @override
  void initState() {
    super.initState();
    ResourceUpdates.instance.addListener(_refreshCounts);
  }

  void _refreshCounts() {
    final counts = _load();
    setState(() {
      _counts = counts;
    });
  }

  @override
  void dispose() {
    ResourceUpdates.instance.removeListener(_refreshCounts);
    super.dispose();
  }

  Future<List<int>> _load() => Future.wait([
    widget.reservations.list().then((page) => page.count),
    widget.requests.listMine().then((page) => page.count),
    widget.api.listings({'scope': 'mine'}).then((page) => page['count'] as int),
  ]);

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'DASHBOARD',
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(height: 12),
              Text(
                'Halo, ${widget.user['display_name']} 👋',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontSize: 24),
              ),
              const SizedBox(height: 8),
              const Text(
                'Pantau reservasi, kebutuhan, dan resource yang kamu bagikan.',
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: widget.onProfile,
                child: const Text('Profil & kontak'),
              ),
            ],
          ),
        ),
        FutureBuilder<List<int>>(
          future: _counts,
          builder: (context, snapshot) => Column(
            children: [
              TabBar(
                tabs: [
                  for (var i = 0; i < 3; i++)
                    Tab(
                      text:
                          '${['Reservasi', 'Request', 'Resource'][i]} (${snapshot.data?[i] ?? '…'})',
                    ),
                ],
              ),
              if (snapshot.hasError)
                TextButton(
                  onPressed: _refreshCounts,
                  child: const Text('Jumlah belum tersedia. Coba lagi'),
                ),
            ],
          ),
        ),
        Expanded(child: TabBarView(children: widget.children)),
      ],
    ),
  );
}
