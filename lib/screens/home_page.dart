import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../data/food_rescue_api.dart';
import '../models/user_ref.dart';
import '../services/pickup_service.dart';
import '../services/request_service.dart';
import '../services/reservation_service.dart';
import '../theme/app_spacing.dart';
import '../widgets/mobile_app_footer.dart';
import '../widgets/mobile_app_header.dart';
import 'account_page.dart';
import 'dashboard_page.dart';
import 'landing_page.dart';
import 'pickups/pickup_page.dart';
import 'request_board_page.dart';
import 'requests/request_app_bar.dart';
import 'reservations/claim_form_page.dart';
import 'reservations/reservation_inbox_page.dart';
import 'supply_listing_page.dart';

enum _Destination {
  home('Beranda'),
  supply('Cari resource'),
  requests('Papan request'),
  reservations('Reservasi'),
  pickup('Pickup'),
  myRequests('Request saya'),
  dashboard('Dashboard');

  const _Destination(this.label);
  final String label;
}

enum _Menu { navigation, account }

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.api,
    this.reservationService,
    this.requestService,
  });

  final FoodRescueApi api;
  final ReservationService? reservationService;
  final RequestService? requestService;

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
  final _requestBoardKey = GlobalKey<RequestBoardPageState>();
  final _visited = <_Destination>{};
  late final _activityApi = ApiClient(
    baseUrl: widget.api.baseUrl,
    cookieJar: widget.api.cookieJar,
  );
  late final ReservationService _reservationService =
      widget.reservationService ?? ReservationService(_activityApi);
  late final _pickupService = PickupService(_activityApi);
  late final _requestService =
      widget.requestService ?? RequestService(_activityApi);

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
        if (_destination == _Destination.myRequests ||
            _destination == _Destination.dashboard ||
            _activityDestinations.contains(_destination)) {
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

  Future<Json?> _openAccount({
    bool register = false,
    bool signIn = false,
    bool openDashboardAfterSignIn = true,
  }) async {
    final wasGuest = _user == null;
    setState(() => _menu = null);
    final user = await Navigator.of(context).push<Json>(
      MaterialPageRoute(
        builder: (_) => AccountPage(
          api: widget.api,
          user: signIn ? null : _user,
          register: register,
          header: _routeHeader,
          footer: _footer,
          onDashboard: () {
            Navigator.of(context).pop();
            _open(_Destination.dashboard);
          },
          onLogout: () async {
            await _logout();
            if (mounted && _user == null) {
              Navigator.of(context).popUntil((route) => route.isFirst);
            }
          },
        ),
      ),
    );
    if (mounted && user != null) {
      _setUser(user);
      if (wasGuest && openDashboardAfterSignIn) _open(_Destination.dashboard);
    }
    return signIn ? user : _user;
  }

  Future<bool>? _activitySignIn;

  Future<bool> _signInForActivity() => _activitySignIn ??=
      _openAccount(
        signIn: true,
        openDashboardAfterSignIn: false,
      ).then((user) => user != null).whenComplete(() {
        _activitySignIn = null;
      });

  Future<UserRef?> _signInForRequests() async {
    final user = await _openAccount(
      signIn: true,
      openDashboardAfterSignIn: false,
    );
    return user == null ? null : UserRef.fromJson(user);
  }

  VoidCallback _fromRequestPage(VoidCallback open) =>
      () => _fromRoute(open);

  void _openRequestCreation() {
    _open(_Destination.requests);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _destination == _Destination.requests) {
        _requestBoardKey.currentState?.openCreate();
      }
    });
  }

  late final RequestPageChrome _requestChrome = (
    appBar: _requestRouteAppBar,
    footer: (_) => _requestFooter(fromRoute: true),
  );

  PreferredSizeWidget _requestRouteAppBar(BuildContext context) {
    return requestAppBar(
      context,
      onHome: _fromRequestPage(_openHome),
      onProfile: _user == null ? null : _fromRequestPage(_openAccount),
      navigation: [
        ('Cari resource', _fromRequestPage(() => _open(_Destination.supply))),
        ('Papan request', _fromRequestPage(() => _open(_Destination.requests))),
        if (_user != null)
          (
            'Request saya',
            _fromRequestPage(() => _open(_Destination.myRequests)),
          )
        else ...[
          ('Masuk', _fromRequestPage(_openAccount)),
          ('Daftar', _fromRequestPage(() => _openAccount(register: true))),
        ],
      ],
    );
  }

  Widget _requestFooter({bool fromRoute = false}) {
    VoidCallback navigate(VoidCallback open) =>
        fromRoute ? _fromRequestPage(open) : open;
    return MobileAppFooter(
      onHome: navigate(_openHome),
      onSupply: navigate(() => _open(_Destination.supply)),
      onRequests: navigate(() => _open(_Destination.requests)),
      onHowItWorks: navigate(_openHowItWorks),
      onReservations: navigate(() => _open(_Destination.reservations)),
      onPickup: navigate(() => _open(_Destination.pickup)),
      shareAndAccountLinks: [
        ('Tawarkan resource', navigate(_offerSupply)),
        ('Buat request', navigate(_openRequestCreation)),
        if (_user == null) ...[
          ('Masuk', navigate(_openAccount)),
          ('Daftar', navigate(() => _openAccount(register: true))),
        ] else ...[
          ('Profil & kontak', navigate(_openAccount)),
          if (fromRoute || _destination != _Destination.myRequests)
            ('Request saya', navigate(() => _open(_Destination.myRequests))),
        ],
      ],
    );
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
      MaterialPageRoute(
        builder: (_) => SupplyEditor(
          api: widget.api,
          header: _routeHeader,
          footer: _footer,
        ),
      ),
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
          header: _routeHeader,
          footer: _footer,
        ),
      ),
    );
  }

  Future<void> _claimListing(int listingId) async {
    _open(_Destination.reservations);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ClaimFormPage(
          onNavigate: _navigateFromModule,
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

  Future<void> _open(_Destination destination) async {
    if ((_activityDestinations.contains(destination) ||
            destination == _Destination.dashboard ||
            destination == _Destination.myRequests) &&
        _user == null) {
      final user = await _openAccount(
        signIn: true,
        openDashboardAfterSignIn: false,
      );
      if (!mounted || user == null) return;
    }
    final leavingMyRequests =
        _destination == _Destination.myRequests &&
        destination != _Destination.myRequests;
    setState(() {
      _destination = destination;
      _menu = null;
      _visited.add(destination);
    });
    if (leavingMyRequests) _requestBoardKey.currentState?.refresh();
  }

  void _navigateFromModule(String destination) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    switch (destination) {
      case 'Beranda':
        _open(_Destination.home);
        break;
      case 'Cari resource':
        _open(_Destination.supply);
        break;
      case 'Papan request':
        _open(_Destination.requests);
        break;
      case 'Request saya':
        _open(_Destination.myRequests);
        break;
      case 'Reservasi':
        _open(_Destination.reservations);
        break;
      case 'Pickup':
        _open(_Destination.pickup);
        break;
      case 'Profil saya':
        _openAccount();
        break;
      case 'Keluar':
        _logout();
        break;
      case 'Supply saya':
        Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: _routeHeader,
              body: SupplyListingPage(
                api: widget.api,
                user: _user,
                onLogin: _openAccount,
                onClaim: _claimListing,
                mine: true,
                header: _routeHeader,
                footer: _footer,
              ),
            ),
          ),
        );
        break;
    }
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

  void _fromRoute(VoidCallback action) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    action();
  }

  PreferredSizeWidget get _routeHeader => AppBar(
    title: TextButton(
      onPressed: () => _fromRoute(_openHome),
      child: const Text('food rescue'),
    ),
    actions: [
      if (_user != null)
        IconButton(
          tooltip: 'Akun saya',
          onPressed: () => _fromRoute(() => _open(_Destination.dashboard)),
          icon: const Icon(Icons.account_circle_outlined),
        ),
      PopupMenuButton<VoidCallback>(
        tooltip: 'Buka navigasi',
        icon: const Icon(Icons.menu),
        onSelected: (action) => _fromRoute(action),
        itemBuilder: (_) => [
          PopupMenuItem(value: _openHome, child: const Text('Beranda')),
          PopupMenuItem(
            value: () => _open(_Destination.supply),
            child: const Text('Cari resource'),
          ),
          PopupMenuItem(
            value: () => _open(_Destination.requests),
            child: const Text('Papan request'),
          ),
          PopupMenuItem(
            value: () => _open(_Destination.dashboard),
            child: const Text('Dashboard'),
          ),
        ],
      ),
    ],
  );

  MobileAppFooter get _footer => MobileAppFooter(
    onHome: () => _fromRoute(_openHome),
    onSupply: () => _fromRoute(() => _open(_Destination.supply)),
    onRequests: () => _fromRoute(() => _open(_Destination.requests)),
    onHowItWorks: () => _fromRoute(_openHowItWorks),
    onReservations: () => _fromRoute(() => _open(_Destination.reservations)),
    onPickup: () => _fromRoute(() => _open(_Destination.pickup)),
    onOffer: () => _fromRoute(_offerSupply),
    onCreateRequest: () => _fromRoute(_openRequestCreation),
    onLogin: () => _fromRoute(() => _openAccount(signIn: true)),
    onRegister: () => _fromRoute(() => _openAccount(register: true)),
  );

  Widget _myRequestsPage({Key? key}) => RequestBoardPage(
    onNavigate: _navigateFromModule,
    key: key,
    mine: true,
    signedIn: true,
    service: _requestService,
    reservationService: _reservationService,
    onSignIn: _signInForRequests,
    onBrowseListings: _fromRequestPage(() => _open(_Destination.supply)),
    chrome: _requestChrome,
    footer: _requestFooter(),
  );

  @override
  Widget build(BuildContext context) {
    final footer = _footer;
    final shell = PopScope(
      canPop: _menu == null && _destination == _Destination.home,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_menu != null) {
          setState(() => _menu = null);
        } else if (_destination == _Destination.myRequests) {
          _open(_Destination.requests);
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
                          : [..._publicDestinations],
                      selected: _destination,
                      onSelected: _open,
                      actions: [
                        if (_menu == _Menu.account) ...[
                          ('Dashboard', () => _open(_Destination.dashboard)),
                          ('Profil', _openAccount),
                          (
                            _Destination.myRequests.label,
                            () => _open(_Destination.myRequests),
                          ),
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
                          header: _routeHeader,
                        )
                      else
                        const SizedBox.shrink(),
                      if (_visited.contains(_Destination.requests))
                        RequestBoardPage(
                          onNavigate: _navigateFromModule,
                          key: _requestBoardKey,
                          service: _requestService,
                          reservationService: _reservationService,
                          onSignIn: _signInForRequests,
                          onBrowseListings: _fromRequestPage(
                            () => _open(_Destination.supply),
                          ),
                          signedIn: _user != null,
                          chrome: _requestChrome,
                          footer: _requestFooter(),
                        )
                      else
                        const SizedBox.shrink(),
                      if (_visited.contains(_Destination.reservations))
                        ReservationInboxPage(
                          onNavigate: _navigateFromModule,
                          onSignIn: _signInForActivity,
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
                          onNavigate: _navigateFromModule,
                          onSignIn: _signInForActivity,
                          pickupService: _pickupService,
                          reservationService: _reservationService,
                          footer: const TransactionFooter(),
                          onAccount: () => _navigateFromModule('Profil saya'),
                        )
                      else
                        const SizedBox.shrink(),
                      if (_destination == _Destination.myRequests &&
                          _user != null)
                        _myRequestsPage(key: ValueKey(_user!['id']))
                      else
                        const SizedBox.shrink(),
                      if (_destination == _Destination.dashboard &&
                          _user != null)
                        DashboardPage(
                          key: ValueKey(_user!['id']),
                          user: _user!,
                          api: widget.api,
                          reservations: _reservationService,
                          requests: _requestService,
                          onProfile: _openAccount,
                          children: [
                            ReservationInboxPage(
                              onNavigate: _navigateFromModule,
                              onSignIn: _signInForActivity,
                              service: _reservationService,
                              footer: footer,
                              onBrowseListings: () =>
                                  _open(_Destination.supply),
                            ),
                            _myRequestsPage(),
                            SupplyListingPage(
                              api: widget.api,
                              user: _user,
                              onLogin: _openAccount,
                              onClaim: _claimListing,
                              mine: true,
                              header: _routeHeader,
                              footer: footer,
                            ),
                          ],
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
