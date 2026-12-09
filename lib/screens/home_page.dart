import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/food_rescue_api.dart';
import 'account_page.dart';
import 'pickup_page.dart';
import 'request_board_page.dart';
import 'reservation_page.dart';
import 'supply_listing_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.api});

  final FoodRescueApi api;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int? _selectedIndex;
  Json? _user;
  bool _checkingSession = true;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final user = await widget.api.session();
      if (mounted) setState(() => _user = user);
    } on ApiFailure {
      // Public navigation stays available when session lookup fails.
    } finally {
      if (mounted) setState(() => _checkingSession = false);
    }
  }

  void _select(int? index) => setState(() => _selectedIndex = index);

  Future<Json?> _account({bool register = false}) async {
    final result = await Navigator.push<Json>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AccountPage(api: widget.api, user: _user, register: register),
      ),
    );
    if (result != null && mounted) setState(() => _user = result);
    return _user;
  }

  Future<void> _logout() async {
    try {
      await widget.api.logout();
      if (mounted) setState(() => _user = null);
    } on ApiFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['Supply', 'Request', 'Reservasi', 'Pickup'];
    const icons = [
      Icons.inventory_2_outlined,
      Icons.assignment_outlined,
      Icons.handshake_outlined,
      Icons.event_available_outlined,
    ];
    final colors = Theme.of(context).colorScheme;
    final index = _selectedIndex;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: InkWell(
          onTap: () => _select(null),
          child: Text(
            'food rescue',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: colors.primary,
            ),
          ),
        ),
        actions: [
          if (!_checkingSession && _user != null)
            IconButton(
              tooltip: 'Profil',
              onPressed: _account,
              icon: const Icon(Icons.account_circle_outlined),
            ),
          Builder(
            builder: (context) => IconButton(
              tooltip: 'Buka menu',
              onPressed: Scaffold.of(context).openEndDrawer,
              icon: SvgPicture.asset(
                'assets/design/menu.svg',
                width: 22,
                height: 22,
              ),
            ),
          ),
        ],
      ),
      endDrawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              ListTile(
                title: const Text('Beranda'),
                onTap: () {
                  Navigator.pop(context);
                  _select(null);
                },
              ),
              for (var i = 0; i < labels.length; i++)
                ListTile(
                  leading: Icon(icons[i]),
                  title: Text(labels[i]),
                  onTap: () {
                    Navigator.pop(context);
                    _select(i);
                  },
                ),
              const Divider(),
              if (!_checkingSession)
                ListTile(
                  title: Text(_user == null ? 'Masuk' : 'Profil'),
                  onTap: () {
                    Navigator.pop(context);
                    _account();
                  },
                ),
              if (_user != null)
                ListTile(
                  title: const Text('Keluar'),
                  onTap: () {
                    Navigator.pop(context);
                    _logout();
                  },
                ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: switch (index) {
          0 => SupplyListingPage(
            api: widget.api,
            user: _user,
            onLogin: _account,
            onClaim: () => _select(2),
          ),
          1 => const RequestBoardPage(),
          2 => const ReservationPage(),
          3 => const PickupPage(),
          _ => _Landing(
            browse: () => _select(0),
            offer: () async {
              final user = _user ?? await _account();
              if (!context.mounted || user == null) return;
              final listing = await Navigator.push<Json>(
                context,
                MaterialPageRoute(
                  builder: (_) => SupplyEditor(api: widget.api),
                ),
              );
              if (!context.mounted || listing == null) return;
              _select(0);
              await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => SupplyDetailPage(
                    id: listing['id'].toString(),
                    api: widget.api,
                    user: _user,
                    onLogin: _account,
                    onClaim: () => _select(2),
                  ),
                ),
              );
            },
            requests: () => _select(1),
            join: _user == null && !_checkingSession
                ? () => _account(register: true)
                : null,
          ),
        },
      ),
      bottomNavigationBar: index == null
          ? null
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: _select,
              destinations: [
                for (var i = 0; i < labels.length; i++)
                  NavigationDestination(icon: Icon(icons[i]), label: labels[i]),
              ],
            ),
    );
  }
}

class _Landing extends StatelessWidget {
  const _Landing({
    required this.browse,
    required this.offer,
    required this.requests,
    this.join,
  });

  final VoidCallback browse;
  final VoidCallback offer;
  final VoidCallback requests;
  final VoidCallback? join;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListView(
      children: [
        Container(
          color: const Color(0xFFF0F9F1),
          padding: const EdgeInsets.fromLTRB(24, 36, 24, 28),
          child: Column(
            spacing: 14,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'BERBAGI PANGAN, KURANGI SISA',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.primary,
                  letterSpacing: 1.5,
                ),
              ),
              Text(
                'Makanan berlebih? Bagikan, jangan buang.',
                style: theme.textTheme.headlineLarge?.copyWith(
                  color: colors.onPrimaryContainer,
                ),
              ),
              const Text(
                'Temukan makanan siap konsumsi atau bahan organik yang masih bisa dimanfaatkan.',
              ),
              FilledButton(
                onPressed: browse,
                child: const Text('Cari resource'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: colors.tertiary,
                  foregroundColor: colors.onTertiary,
                ),
                onPressed: offer,
                child: const Text('Tawarkan resource'),
              ),
              const Text(
                'Jelajahi tanpa akun. Daftar saat ingin berbagi atau reservasi.',
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            spacing: 12,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Apa yang bisa dibagikan?',
                style: theme.textTheme.headlineSmall,
              ),
              _tile(
                theme,
                'food',
                'Makanan siap konsumsi',
                'Nasi kotak, roti, dan makanan kemasan yang masih layak dikonsumsi.',
                colors.tertiary,
              ),
              _tile(
                theme,
                'compost',
                'Bahan organik',
                'Ampas kopi, kulit buah, atau cangkang telur untuk kompos dan pemanfaatan yang sesuai.',
                colors.secondaryContainer,
              ),
            ],
          ),
        ),
        Container(
          color: const Color(0xFFFFF7E9),
          padding: const EdgeInsets.all(24),
          child: Column(
            spacing: 12,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              svg('request'),
              Text(
                'Butuh resource tertentu?',
                style: theme.textTheme.headlineSmall,
              ),
              const Text(
                'Buat request kebutuhanmu. Provider dapat menawarkan resource lewat papan request.',
              ),
              OutlinedButton(
                onPressed: requests,
                child: const Text('Lihat papan request →'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            spacing: 16,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ketemu, sepakat, ambil.',
                style: theme.textTheme.headlineSmall,
              ),
              _step(
                'search',
                'Temukan yang cocok',
                'Cek kondisi, jumlah, lokasi, dan batas waktu.',
              ),
              _step(
                'agreement',
                'Sepakati reservasi',
                'Ajukan klaim dan tunggu persetujuan pemilik.',
              ),
              _step(
                'pickup',
                'Atur waktu pengambilan',
                'Setelah disetujui, hubungi pasangan transaksi untuk pengambilan.',
              ),
              const Divider(),
              const Text(
                'Cek dulu, baru reservasi.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Text(
                'Kondisi dijelaskan pemilik. Pembayaran dan negosiasi berlangsung di luar platform.',
              ),
            ],
          ),
        ),
        if (join != null)
          Container(
            color: colors.primaryContainer,
            padding: const EdgeInsets.all(24),
            child: Column(
              spacing: 12,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Punya lebih? Ada yang membutuhkan.',
                  style: theme.textTheme.headlineSmall,
                ),
                FilledButton(
                  onPressed: join,
                  child: const Text('Daftar gratis'),
                ),
              ],
            ),
          ),
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Food Rescue · Pencarian lokasi oleh OpenStreetMap / Nominatim',
          ),
        ),
      ],
    );
  }

  Widget _tile(
    ThemeData theme,
    String icon,
    String title,
    String description,
    Color color,
  ) => Container(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
    ),
    padding: const EdgeInsets.all(16),
    child: Column(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        svg(icon),
        Text(title, style: theme.textTheme.titleLarge),
        Text(description),
      ],
    ),
  );

  Widget _step(String icon, String title, String subtitle) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: svg(icon),
    title: Text(title),
    subtitle: Text(subtitle),
  );

  Widget svg(String name) => Align(
    alignment: Alignment.centerLeft,
    widthFactor: 1,
    child: SvgPicture.asset('assets/design/$name.svg', width: 28, height: 28),
  );
}
