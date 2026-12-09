import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../data/food_rescue_api.dart';
import '../services/pickup_service.dart';
import '../services/reservation_service.dart';
import '../theme/app_spacing.dart';
import '../widgets/mobile_app_footer.dart';
import '../widgets/mobile_app_header.dart';
import 'account_page.dart';
import 'landing_page.dart';
import 'pickups/pickup_page.dart';
import 'request_board_page.dart';
import 'reservations/claim_form_page.dart';
import 'reservations/reservation_inbox_page.dart';
import 'supply_listing_page.dart';

enum _Destination {
  home('Beranda'),
  supply('Cari resource'),
  requests('Papan request'),
  reservations('Reservasi saya'),
  pickup('Pickup');

  const _Destination(this.label);
  final String label;
}

enum _Menu { navigation, account }

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.api, this.reservationService});

  final FoodRescueApi api;
  final ReservationService? reservationService;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _publicDestinations = [
    _Destination.supply,
    _Destination.requests,
  ];
  static const _activityDestinations = [
    _Destination.reservations,
    _Destination.pickup,
  ];

  final _landingScroll = ScrollController();
  final _howItWorks = GlobalKey();
  final _visited = <_Destination>{};
  late final _activityApi = ApiClient(
    baseUrl: widget.api.baseUrl,
    cookieJar: widget.api.cookieJar,
  );
  late final ReservationService _reservationService =
      widget.reservationService ?? ReservationService(_activityApi);
  late final _pickupService = PickupService(_activityApi);

  _Destination _destination = _Destination.home;
  _Menu? _menu;
  Json? _user;
  bool _checkingSession = true;
  bool _loggingOut = false;
  int _supplyRevision = 0;
  int _reservationRevision = 0;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    try {
      final user = await widget.api.session();
      if (mounted && _checkingSession) _setUser(user);
    } on ApiFailure {
      // Public navigation stays usable when the session check is unavailable.
    } finally {
      if (mounted) setState(() => _checkingSession = false);
    }
  }

  void _setUser(Json? user) {
    setState(() {
      if (_user?['id'] != user?['id']) {
        _visited.removeAll(_activityDestinations);
        if (_activityDestinations.contains(_destination)) {
          if (user == null) {
            _destination = _Destination.home;
          } else {
            _visited.add(_destination);
          }
        }
      }
      _user = user;
      _checkingSession = false;
    });
  }

  Future<Json?> _openAccount({bool register = false}) async {
    setState(() => _menu = null);
    final user = await Navigator.of(context).push<Json>(
      MaterialPageRoute(
        builder: (_) =>
            AccountPage(api: widget.api, user: _user, register: register),
      ),
    );
    if (mounted && user != null) _setUser(user);
    return _user;
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    setState(() {
      _menu = null;
      _loggingOut = true;
    });
    try {
      await widget.api.logout();
      if (mounted) _setUser(null);
    } on ApiFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  Future<void> _offerSupply() async {
    final user = _user ?? await _openAccount();
    if (!mounted || user == null) return;
    final listing = await Navigator.of(context).push<Json>(
      MaterialPageRoute(builder: (_) => SupplyEditor(api: widget.api)),
    );
    if (!mounted || listing == null) return;
    _supplyRevision++;
    _open(_Destination.supply);
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SupplyDetailPage(
          id: listing['id'].toString(),
          api: widget.api,
          user: _user,
          onLogin: _openAccount,
          onClaim: _claimListing,
        ),
      ),
    );
  }

  Future<void> _claimListing(int listingId) async {
    _open(_Destination.reservations);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ClaimFormPage(
          listingId: listingId,
          service: _reservationService,
          onHome: _closeRouteThenOpenHome,
          onMenu: () => _closeRouteThenToggleMenu(_Menu.navigation),
          onBackToListing: _closeRouteThenOpenSupply,
          onAccount: _user != null
              ? () => _closeRouteThenToggleMenu(_Menu.account)
              : null,
        ),
      ),
    );
    if (mounted) setState(() => _reservationRevision++);
  }

  @override
  void dispose() {
    _landingScroll.dispose();
    super.dispose();
  }

  void _toggleMenu(_Menu menu) {
    setState(() => _menu = _menu == menu ? null : menu);
  }

  void _open(_Destination destination) {
    setState(() {
      _destination = destination;
      _menu = null;
      _visited.add(destination);
    });
  }

  void _openHome() {
    _open(_Destination.home);
    if (_landingScroll.hasClients) _landingScroll.jumpTo(0);
  }

  void _closeRouteThenOpenHome() {
    Navigator.of(context).pop();
    _openHome();
  }

  void _closeRouteThenOpenSupply() {
    Navigator.of(context).pop();
    _open(_Destination.supply);
  }

  void _closeRouteThenToggleMenu(_Menu menu) {
    Navigator.of(context).pop();
    _toggleMenu(menu);
  }

  void _openHowItWorks() {
    _open(_Destination.home);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _howItWorks.currentContext;
      if (target != null && _destination == _Destination.home) {
        Scrollable.ensureVisible(target);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final footer = MobileAppFooter(
      onHome: _openHome,
      onSupply: () => _open(_Destination.supply),
      onRequests: () => _open(_Destination.requests),
      onHowItWorks: _openHowItWorks,
      onReservations: () => _open(_Destination.reservations),
      onPickup: () => _open(_Destination.pickup),
      showActivityLinks: _user != null,
    );

    final shell = PopScope(
      canPop: _menu == null && _destination == _Destination.home,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_menu != null) {
          setState(() => _menu = null);
        } else {
          _openHome();
        }
      },
      child: Scaffold(
        appBar: MobileAppHeader(
          onHome: _openHome,
          onMenu: () => _toggleMenu(_Menu.navigation),
          menuOpen: _menu == _Menu.navigation,
          onAccount: _user != null ? () => _toggleMenu(_Menu.account) : null,
          accountOpen: _menu == _Menu.account,
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) => Column(
              children: [
                if (_menu != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: constraints.maxHeight * .65,
                    ),
                    child: _NavigationMenu(
                      destinations: _menu == _Menu.account
                          ? _activityDestinations
                          : _publicDestinations,
                      selected: _destination,
                      onSelected: _open,
                      actions: [
                        if (_menu == _Menu.account) ...[
                          ('Profil', _openAccount),
                          if (!_loggingOut) ('Keluar', _logout),
                        ] else if (!_checkingSession && _user == null) ...[
                          ('Masuk', _openAccount),
                          ('Daftar', () => _openAccount(register: true)),
                        ],
                      ],
                    ),
                  ),
                Expanded(
                  child: IndexedStack(
                    index: _destination.index,
                    sizing: StackFit.expand,
                    children: [
                      LandingPage(
                        controller: _landingScroll,
                        howItWorksKey: _howItWorks,
                        onSupply: () => _open(_Destination.supply),
                        onRequests: () => _open(_Destination.requests),
                        onOffer: _offerSupply,
                        onRegister: !_checkingSession && _user == null
                            ? () => _openAccount(register: true)
                            : null,
                        footer: footer,
                      ),
                      if (_visited.contains(_Destination.supply))
                        SupplyListingPage(
                          key: ValueKey(_supplyRevision),
                          api: widget.api,
                          user: _user,
                          onLogin: _openAccount,
                          onClaim: _claimListing,
                          footer: footer,
                        )
                      else
                        const SizedBox.shrink(),
                      _ModulePreview(
                        footer: footer,
                        child: const RequestBoardPage(),
                      ),
                      if (_visited.contains(_Destination.reservations))
                        ReservationInboxPage(
                          key: ValueKey(_reservationRevision),
                          service: _reservationService,
                          footer: footer,
                          onBrowseListings: () => _open(_Destination.supply),
                          onHome: _closeRouteThenOpenHome,
                          onMenu: () =>
                              _closeRouteThenToggleMenu(_Menu.navigation),
                          onAccount: _user != null
                              ? () => _closeRouteThenToggleMenu(_Menu.account)
                              : null,
                        )
                      else
                        const SizedBox.shrink(),
                      if (_visited.contains(_Destination.pickup))
                        PickupPage(
                          pickupService: _pickupService,
                          reservationService: _reservationService,
                          footer: const TransactionFooter(),
                        )
                      else
                        const SizedBox.shrink(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: shell,
        ),
      ),
    );
  }
}

class _NavigationMenu extends StatelessWidget {
  const _NavigationMenu({
    required this.destinations,
    required this.selected,
    required this.onSelected,
    required this.actions,
  });

  final List<_Destination> destinations;
  final _Destination selected;
  final ValueChanged<_Destination> onSelected;
  final List<(String, VoidCallback)> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surface,
      shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
      child: ListView(
        primary: false,
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pageInset,
          0,
          AppSpacing.pageInset,
          AppSpacing.large,
        ),
        children: [
          for (final destination in destinations)
            ListTile(
              title: Text(destination.label),
              titleTextStyle: theme.textTheme.labelLarge,
              minTileHeight: 48,
              selected: destination == selected,
              selectedColor: colors.onPrimaryContainer,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              onTap: () => onSelected(destination),
            ),
          for (final (label, action) in actions)
            ListTile(
              title: Text(label),
              titleTextStyle: theme.textTheme.labelLarge,
              minTileHeight: 48,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              onTap: action,
            ),
        ],
      ),
    );
  }
}

// The starter module pages are non-scrollable. Their eventual list screens
// can render the footer at the end of their own scroll content.
class _ModulePreview extends StatelessWidget {
  const _ModulePreview({required this.child, required this.footer});

  final Widget child;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      primary: false,
      slivers: [
        SliverFillRemaining(hasScrollBody: false, child: child),
        SliverToBoxAdapter(child: footer),
      ],
    );
  }
}
