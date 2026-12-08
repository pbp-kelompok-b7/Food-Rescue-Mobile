import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../services/reservation_service.dart';
import '../theme/app_spacing.dart';
import '../widgets/mobile_app_footer.dart';
import '../widgets/mobile_app_header.dart';
import 'landing_page.dart';
import 'pickup_page.dart';
import 'request_board_page.dart';
import 'reservations/reservation_inbox_page.dart';
import 'supply_listing_page.dart';

enum _Destination {
  home('Beranda'),
  supply('Cari resource'),
  requests('Papan request'),
  reservations('Reservasi'),
  pickup('Pickup');

  const _Destination(this.label);
  final String label;
}

enum _Menu { navigation, account }

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.reservationService});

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
  late final ReservationService _reservationService =
      widget.reservationService ?? ReservationService(ApiClient());

  _Destination _destination = _Destination.home;
  _Menu? _menu;
  bool _reservationVisited = false;
  bool _signedIn = false;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    try {
      final viewer = await _reservationService.currentViewer();
      if (mounted && viewer != null) setState(() => _signedIn = true);
    } on ApiException {
      // Public navigation stays usable when the session check is unavailable.
    } on FormatException {
      // A malformed session response does not prevent public browsing.
    }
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
      if (destination == _Destination.reservations) {
        _reservationVisited = true;
      }
    });
  }

  void _openHome() {
    _open(_Destination.home);
    if (_landingScroll.hasClients) _landingScroll.jumpTo(0);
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
          onAccount: _signedIn ? () => _toggleMenu(_Menu.account) : null,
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
                          : [
                              ..._publicDestinations,
                              if (!_signedIn) ..._activityDestinations,
                            ],
                      selected: _destination,
                      onSelected: _open,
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
                        footer: footer,
                      ),
                      _ModulePreview(
                        footer: footer,
                        child: const SupplyListingPage(),
                      ),
                      _ModulePreview(
                        footer: footer,
                        child: const RequestBoardPage(),
                      ),
                      if (_reservationVisited)
                        ReservationInboxPage(
                          service: _reservationService,
                          footer: const TransactionFooter(),
                        )
                      else
                        const SizedBox.shrink(),
                      const _ModulePreview(
                        footer: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: AppSpacing.pageInset,
                          ),
                          child: TransactionFooter(),
                        ),
                        child: PickupPage(),
                      ),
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
  });

  final List<_Destination> destinations;
  final _Destination selected;
  final ValueChanged<_Destination> onSelected;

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
