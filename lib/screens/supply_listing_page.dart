import 'package:flutter/material.dart';

import '../data/resource_updates.dart';

import 'package:flutter_svg/flutter_svg.dart';

import '../data/food_rescue_api.dart';
import 'supply_editor.dart';

export 'supply_editor.dart';

class SupplyListingPage extends StatefulWidget {
  const SupplyListingPage({
    super.key,
    required this.api,
    required this.user,
    required this.onLogin,
    required this.onClaim,
    this.footer,
    this.header,
    this.mine = false,
  });

  final FoodRescueApi api;
  final Json? user;
  final Future<Json?> Function() onLogin;
  final Future<void> Function(int listingId) onClaim;
  final Widget? footer;
  final PreferredSizeWidget? header;
  final bool mine;

  @override
  State<SupplyListingPage> createState() => _SupplyListingPageState();
}

class _SupplyListingPageState extends State<SupplyListingPage> {
  final _search = TextEditingController();
  String _area = '';
  String _term = '';
  String _mode = '';
  String _type = '';
  String _category = '';
  String _suitability = '';
  String _ordering = '-created_at';
  late bool _mine = widget.mine;
  int _page = 1;
  late Future<Json> _future;
  Future<Json>? _reference;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
    ResourceUpdates.instance.addListener(_load);
  }

  @override
  void didUpdateWidget(covariant SupplyListingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user != null && widget.user == null && _mine) {
      _mine = false;
      _page = 1;
      _future = _fetch();
    }
  }

  @override
  void dispose() {
    ResourceUpdates.instance.removeListener(_load);
    _search.dispose();
    super.dispose();
  }

  Future<Json> _fetch() => widget.api.listings({
    'page': _page,
    if (_term.length >= 2) 'q': _term,
    if (_mode.isNotEmpty) 'mode': _mode,
    if (_type.isNotEmpty) 'resource_type': _type,
    if (_category.isNotEmpty) 'category': _category,
    if (_suitability.isNotEmpty) 'suitability': _suitability,
    'ordering': _ordering,
    if (_area.isNotEmpty) 'area': _area,
    if (_mine) 'scope': 'mine',
  });

  void _load({int page = 1}) => setState(() {
    _page = page;
    _future = _fetch();
  });

  Future<void> _searchSupply() async {
    final term = _search.text.trim();
    if (term.length == 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan minimal dua karakter.')),
      );
      return;
    }
    _term = term;
    _load();
  }

  void _resetSearch() {
    _search.clear();
    _term = '';
    _type = '';
    _category = '';
    _mode = '';
    _suitability = '';
    _ordering = '-created_at';
    _area = '';
    _load();
  }

  Future<void> _edit() async {
    final user = widget.user ?? await widget.onLogin();
    if (!mounted || user == null) return;
    final listing = await Navigator.push<Json>(
      context,
      MaterialPageRoute(
        builder: (_) => SupplyEditor(
          api: widget.api,
          header: widget.header,
          footer: widget.footer,
        ),
      ),
    );
    if (mounted && listing != null) await _detail(listing);
  }

  Future<void> _detail(Json listing) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SupplyDetailPage(
          id: listing['id'].toString(),
          api: widget.api,
          user: widget.user,
          onLogin: widget.onLogin,
          onClaim: widget.onClaim,
          header: widget.header,
          footer: widget.footer,
        ),
      ),
    );
    if (mounted) _load(page: _page);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controlSize = const Size(44, 44);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SUPPLY  /  BERBAGI YANG BERARTI',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 50),
                Text(
                  'Surplus ketemu manfaat.',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontSize: 25,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Cari makanan kemasan atau bahan organik yang bisa dimanfaatkan.',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
                const SizedBox(height: 20),
              ],
            ),
            const SizedBox(height: 24),
            Text('Cari resource', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            TextField(
              controller: _search,
              onSubmitted: (_) => _searchSupply(),
              decoration: const InputDecoration(
                hintText: 'Nasi, roti, ampas kopi',
                constraints: BoxConstraints(minHeight: 44),
                contentPadding: EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: controlSize),
              onPressed: _searchSupply,
              child: const Text('Cari resource'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: controlSize,
                backgroundColor: colors.surface,
                foregroundColor: colors.onSurface,
              ),
              onPressed: _showFilters,
              child: const Text('Filter'),
            ),
            const SizedBox(height: 8),
            for (final label in [
              _resourceTypes[_type]!,
              _sharingModes[_mode]!,
              if (_area.isNotEmpty) _area,
              if (_category.isNotEmpty || _suitability.isNotEmpty)
                'Kategori atau peruntukan aktif',
              if (_ordering != '-created_at') 'Batas pickup terdekat',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              _mine ? 'Listing saya' : 'Pilihan untuk dimanfaatkan',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            FutureBuilder<Json>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return _LoadFailure(error: snapshot.error, retry: _load);
                }
                final data = snapshot.data!;
                final listings = (data['results'] as List).cast<Json>();
                return Column(
                  spacing: 16,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${data['count'] ?? listings.length} supply',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (listings.isEmpty)
                      Card(
                        margin: EdgeInsets.zero,
                        color: colors.surface,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(color: colors.outlineVariant),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            spacing: 16,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SvgPicture.asset(
                                'assets/design/supply-empty.svg',
                                width: 24,
                                height: 24,
                              ),
                              Text(
                                _mine
                                    ? 'Belum ada supply pada pilihan ini'
                                    : 'Belum ada supply yang sesuai',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontSize: 20,
                                ),
                              ),
                              const Text(
                                'Coba kata pencarian atau filter lain.',
                                style: TextStyle(fontSize: 16),
                              ),
                              OutlinedButton(
                                onPressed: _resetSearch,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: controlSize,
                                  foregroundColor: colors.onSurface,
                                ),
                                child: const Text('Reset pencarian'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    for (final listing in listings)
                      _ListingCard(
                        listing: listing,
                        onTap: () => _detail(listing),
                      ),
                    if (data['previous'] != null || data['next'] != null)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton(
                            onPressed: data['previous'] == null
                                ? null
                                : () => _load(page: _page - 1),
                            child: const Text('Sebelumnya'),
                          ),
                          Text('Halaman $_page'),
                          TextButton(
                            onPressed: data['next'] == null
                                ? null
                                : () => _load(page: _page + 1),
                            child: const Text('Berikutnya'),
                          ),
                        ],
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            if (widget.user == null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'Masuk untuk menawarkan supply atau mengajukan reservasi.',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
              ),
            Wrap(
              spacing: 8,
              children: [
                if (widget.user != null)
                  FilterChip(
                    label: const Text('Listing saya'),
                    selected: _mine,
                    onSelected: (value) {
                      _mine = value;
                      _load();
                    },
                  ),
                TextButton(
                  onPressed: _edit,
                  child: const Text('Tawarkan resource'),
                ),
              ],
            ),
            ?widget.footer,
          ],
        ),
      ),
    );
  }

  static const _resourceTypes = {
    '': 'Semua jenis',
    'PACKAGED_FOOD_SURPLUS': 'Makanan kemasan',
    'COMPOSTABLE_FOOD_WASTE': 'Bahan organik',
  };

  static const _sharingModes = {
    '': 'Donasi & jual',
    'DONATE': 'Donasi',
    'SELL': 'Jual',
  };

  Future<void> _showFilters() async {
    var type = _type;
    var mode = _mode;
    var category = _category;
    var suitability = _suitability;
    var ordering = _ordering;
    var area = _area;
    var formVersion = 0;
    _reference ??= widget.api.referenceData();
    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      constraints: const BoxConstraints(maxWidth: 480),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .84,
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  key: ValueKey(formVersion),
                  spacing: 12,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Filter resource',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontSize: 20),
                    ),
                    const SizedBox(height: 4),
                    FutureBuilder<Json>(
                      future: _reference,
                      builder: (context, snapshot) {
                        final data = snapshot.data;
                        if (data == null) {
                          return snapshot.hasError
                              ? _LoadFailure(
                                  error: snapshot.error,
                                  retry: () => update(() {
                                    _reference = widget.api.referenceData();
                                  }),
                                )
                              : const LinearProgressIndicator();
                        }
                        final categories = (data['categories'] as List)
                            .cast<Json>()
                            .where(
                              (item) =>
                                  type.isEmpty || item['resource_type'] == type,
                            );
                        final uses = (data['suitabilities'] as List)
                            .cast<Json>()
                            .where(
                              (item) => switch (type) {
                                'PACKAGED_FOOD_SURPLUS' =>
                                  item['code'] == 'HUMAN_CONSUMPTION',
                                'COMPOSTABLE_FOOD_WASTE' =>
                                  item['code'] != 'HUMAN_CONSUMPTION',
                                _ => true,
                              },
                            );
                        return Column(
                          spacing: 12,
                          children: [
                            _filterPicker(
                              context,
                              'Jenis resource',
                              type,
                              _resourceTypes,
                              (value) => update(() {
                                if (type == value) return;
                                type = value;
                                category = '';
                                suitability = '';
                              }),
                              autofocus: true,
                            ),
                            _filterPicker(
                              context,
                              'Kategori',
                              category,
                              {
                                '': 'Semua kategori',
                                for (final item in categories)
                                  item['code'] as String:
                                      item['label'] as String,
                              },
                              (value) => category = value,
                              key: ValueKey(('category', type)),
                            ),
                            _filterPicker(
                              context,
                              'Cara berbagi',
                              mode,
                              _sharingModes,
                              (value) => mode = value,
                            ),
                            _filterPicker(
                              context,
                              'Peruntukan',
                              suitability,
                              {
                                '': 'Semua peruntukan',
                                for (final item in uses)
                                  item['code'] as String:
                                      item['label'] as String,
                              },
                              (value) => suitability = value,
                              key: ValueKey(('suitability', type)),
                            ),
                          ],
                        );
                      },
                    ),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Filter lanjutan'),
                      children: [
                        TextFormField(
                          initialValue: area,
                          onChanged: (value) => area = value.trim(),
                          decoration: const InputDecoration(labelText: 'Area'),
                        ),
                        const SizedBox(height: 12),
                        _filterPicker(context, 'Urutkan', ordering, const {
                          '-created_at': 'Terbaru',
                          'available_until': 'Batas pickup terdekat',
                        }, (value) => ordering = value),
                      ],
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Terapkan filter'),
                    ),
                    OutlinedButton(
                      onPressed: () => update(() {
                        type = '';
                        category = '';
                        mode = '';
                        suitability = '';
                        ordering = '-created_at';
                        area = '';
                        formVersion++;
                      }),
                      child: const Text('Reset'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Tutup'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || apply != true) return;
    _type = type;
    _mode = mode;
    _category = category;
    _suitability = suitability;
    _ordering = ordering;
    _area = area;
    _load();
  }

  Widget _filterPicker(
    BuildContext context,
    String label,
    String selection,
    Map<String, String> options,
    ValueChanged<String> onChanged, {
    Key? key,
    bool autofocus = false,
  }) => Column(
    key: key,
    spacing: 8,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelLarge),
      Semantics(
        label: label,
        child: DropdownButtonFormField<String>(
          autofocus: autofocus,
          isExpanded: true,
          initialValue: options.containsKey(selection) ? selection : '',
          icon: const Icon(Icons.keyboard_arrow_down, size: 20),
          decoration: const InputDecoration(
            isDense: true,
            constraints: BoxConstraints(minHeight: 44),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          items: [
            for (final entry in options.entries)
              DropdownMenuItem(
                value: entry.key,
                child: Text(entry.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) => onChanged(value ?? ''),
        ),
      ),
    ],
  );
}

class _ListingCard extends StatelessWidget {
  const _ListingCard({required this.listing, required this.onTap});

  final Json listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final food = listing['resource_type'] == 'PACKAGED_FOOD_SURPLUS';
    final sale = listing['mode'] == 'SELL';
    final location = listing['location'] as Map?;
    final suitability = (listing['suitability'] as List? ?? const []);
    return Card(
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: colors.outlineVariant),
      ),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 80),
            color: food ? colors.tertiary : colors.primaryContainer,
            padding: const EdgeInsets.all(20),
            child: _line(
              food ? 'resource' : 'compost',
              food ? 'Siap konsumsi' : 'Bahan organik',
              iconSize: 32,
              style: theme.textTheme.labelLarge?.copyWith(
                color: food ? colors.onTertiary : colors.onPrimaryContainer,
              ),
            ),
          ),
          if (_photoUrl(listing) case final String photo)
            Image.network(
              photo,
              height: 160,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              spacing: 12,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _pill(
                  context,
                  sale ? 'Jual' : 'Donasi',
                  icon: 'mode',
                  background: sale
                      ? colors.tertiaryContainer
                      : colors.primaryContainer,
                  foreground: sale
                      ? colors.onTertiaryContainer
                      : colors.onPrimaryContainer,
                ),
                Text(
                  listing['title'].toString(),
                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 20),
                ),
                Text(
                  _quantity(listing),
                  style: theme.textTheme.titleMedium?.copyWith(fontSize: 18),
                ),
                if (sale)
                  Text('Rp ${listing['unit_price']} per ${listing['unit']}'),
                const Divider(height: 1),
                _line(
                  'deadline',
                  '${food ? 'Batas konsumsi' : 'Batas pickup'}: ${_deadline(listing['available_until'])}',
                ),
                if (location != null)
                  _line(
                    'pin',
                    (location['area'] ?? location['label']).toString(),
                  ),
                if (suitability.contains('HUMAN_CONSUMPTION'))
                  _pill(
                    context,
                    'Konsumsi manusia',
                    icon: 'use',
                    background: colors.secondaryContainer,
                    foreground: colors.onSecondaryContainer,
                  ),
                if (_asText(listing['condition']) case final String condition)
                  Text(
                    condition,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                const SizedBox(height: 0),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      foregroundColor: colors.onSurface,
                    ),
                    onPressed: onTap,
                    child: const Text('Lihat detail →'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String? _asText(dynamic value) =>
    value is String && value.trim().isNotEmpty ? value : null;

String? _photoUrl(Json listing) {
  final photo = _asText(listing['image']);
  final uri = photo == null ? null : Uri.tryParse(photo);
  return uri != null && (uri.scheme == 'http' || uri.scheme == 'https')
      ? photo
      : null;
}

String _quantity(Json listing) {
  final amount = listing['quantity_available'].toString();
  final quantity = amount.contains('.')
      ? amount
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'[.]$'), '')
      : amount;
  return '$quantity ${listing['unit']} tersedia';
}

Widget _pill(
  BuildContext context,
  String text, {
  String? icon,
  required Color background,
  required Color foreground,
}) => DecoratedBox(
  decoration: BoxDecoration(
    color: background,
    borderRadius: BorderRadius.circular(icon == null ? 14 : 8),
  ),
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (icon != null)
          SvgPicture.asset('assets/design/$icon.svg', width: 16, height: 16),
        Text(
          text,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: foreground),
        ),
      ],
    ),
  ),
);

Widget _line(
  String icon,
  String text, {
  double iconSize = 16,
  TextStyle? style,
}) => Row(
  spacing: 8,
  children: [
    SvgPicture.asset(
      'assets/design/$icon.svg',
      width: iconSize,
      height: iconSize,
    ),
    Expanded(child: Text(text, style: style)),
  ],
);

String _deadline(dynamic value) {
  final parsed = DateTime.tryParse(value.toString());
  if (parsed == null) return '—';
  final local = parsed.toLocal();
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
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.day} ${months[local.month - 1]}, $hour.$minute';
}

class _LoadFailure extends StatelessWidget {
  const _LoadFailure({required this.error, required this.retry});
  final Object? error;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        error is ApiFailure
            ? (error! as ApiFailure).message
            : 'Data tidak dapat dimuat.',
      ),
      TextButton(onPressed: retry, child: const Text('Coba lagi')),
    ],
  );
}

class SupplyDetailPage extends StatefulWidget {
  const SupplyDetailPage({
    super.key,
    required this.id,
    required this.api,
    required this.user,
    required this.onLogin,
    required this.onClaim,
    this.header,
    this.footer,
  });
  final PreferredSizeWidget? header;
  final Widget? footer;
  final String id;
  final FoodRescueApi api;
  final Json? user;
  final Future<Json?> Function() onLogin;
  final Future<void> Function(int listingId) onClaim;
  @override
  State<SupplyDetailPage> createState() => _SupplyDetailState();
}

class _SupplyDetailState extends State<SupplyDetailPage> {
  late Future<Json> _future = widget.api.listing(widget.id);
  late Json? _user = widget.user;
  bool _working = false;
  void _reload() => setState(() => _future = widget.api.listing(widget.id));

  Future<void> _manage({required bool delete}) async {
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(delete ? 'Hapus atau arsipkan listing?' : 'Tutup listing?'),
        content: delete
            ? const Text(
                'Listing dengan riwayat reservasi akan diarsipkan oleh server.',
              )
            : TextField(
                controller: reason,
                decoration: const InputDecoration(
                  labelText: 'Alasan penutupan',
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(delete ? 'Hapus / arsipkan' : 'Tutup'),
          ),
        ],
      ),
    );
    final detail = reason.text.trim();
    reason.dispose();
    if (!mounted || confirmed != true) return;
    if (!delete && detail.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan alasan penutupan.')),
      );
      return;
    }
    setState(() => _working = true);
    try {
      if (delete) {
        await widget.api.deleteListing(widget.id);
        if (mounted) Navigator.pop(context, true);
      } else {
        await widget.api.closeListing(widget.id, detail);
        if (mounted) _reload();
      }
    } on ApiFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFBFAF7),
    appBar:
        widget.header ??
        AppBar(
          automaticallyImplyLeading: false,
          title: Text(
            'food rescue',
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
        ),
    body: SafeArea(
      child: FutureBuilder<Json>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: _LoadFailure(error: snapshot.error, retry: _reload),
            );
          }
          final listing = snapshot.data!;
          final theme = Theme.of(context);
          final location = listing['location'] as Map?;
          final owner =
              (listing['owner'] as Map?)?['id']?.toString() ==
                  _user?['id']?.toString() &&
              _user != null;
          final open = listing['status'] == 'AVAILABLE';
          final colors = theme.colorScheme;
          final sale = listing['mode'] == 'SELL';
          final food = listing['resource_type'] == 'PACKAGED_FOOD_SURPLUS';
          final title = listing['title'].toString();
          final photo = _photoUrl(listing);
          final status = switch (listing['status']) {
            'AVAILABLE' => 'TERSEDIA',
            'CLOSED' => 'DITUTUP',
            'EXPIRED' => 'KEDALUWARSA',
            'ARCHIVED' => 'DIARSIPKAN',
            _ => 'TIDAK TERSEDIA',
          };
          const panel = Color(0xFFE8F2E8);
          final muted = TextStyle(color: colors.onSurfaceVariant);
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('← Kembali'),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'SUPPLY / DETAIL',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontSize: 22,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _pill(
                        context,
                        sale ? 'JUAL' : 'DONASI',
                        background: panel,
                        foreground: colors.primary,
                      ),
                      _pill(
                        context,
                        status,
                        background: panel,
                        foreground: colors.primary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: photo != null
                        ? Image.network(
                            photo,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: 210,
                            errorBuilder: (_, _, _) =>
                                _emptyPhoto(context, title),
                          )
                        : _emptyPhoto(context, title),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _quantity(listing),
                    style: theme.textTheme.titleLarge?.copyWith(fontSize: 20),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sale
                        ? 'Rp ${listing['unit_price']} / ${listing['unit']}'
                        : 'Siap dibagikan',
                    style: muted,
                  ),
                  const SizedBox(height: 16),
                  if (owner) ...[
                    if (open)
                      FilledButton(
                        onPressed: _working
                            ? null
                            : () async {
                                final saved = await Navigator.push<Json>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => SupplyEditor(
                                      api: widget.api,
                                      header: widget.header,
                                      footer: widget.footer,
                                      existing: listing,
                                    ),
                                  ),
                                );
                                if (mounted && saved != null) _reload();
                              },
                        child: const Text('Edit listing'),
                      ),
                    if (open)
                      OutlinedButton(
                        onPressed: _working
                            ? null
                            : () => _manage(delete: false),
                        child: const Text('Tutup listing'),
                      ),
                    TextButton(
                      onPressed: _working ? null : () => _manage(delete: true),
                      child: const Text('Hapus atau arsipkan'),
                    ),
                  ] else if (open)
                    FilledButton(
                      style: FilledButton.styleFrom(
                        alignment: Alignment.centerLeft,
                      ),
                      onPressed: () async {
                        final user = _user ?? await widget.onLogin();
                        if (!context.mounted || user == null) return;
                        if (_user == null) setState(() => _user = user);
                        if ((listing['owner'] as Map?)?['id']?.toString() ==
                            user['id']?.toString()) {
                          return;
                        }
                        final listingId = int.parse(widget.id);
                        Navigator.pop(context);
                        await widget.onClaim(listingId);
                      },
                      child: Text(
                        _user == null
                            ? 'Masuk untuk ajukan klaim'
                            : 'Ajukan permintaan',
                      ),
                    ),
                  const SizedBox(height: 32),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: panel,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Text(
                          food
                              ? 'Periksa detail dan batas konsumsi.'
                              : 'Periksa detail dan batas pickup.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text('Tentang resource', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 6),
                  Text(listing['description'].toString(), style: muted),
                  const SizedBox(height: 32),
                  Text(
                    'Kondisi & informasi',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  for (final (label, value) in [
                    (
                      food ? 'Batas konsumsi' : 'Batas pickup',
                      _deadline(listing['available_until']),
                    ),
                    ('Penyimpanan', _asText(listing['storage_notes'])),
                    ('Kondisi', _asText(listing['condition'])),
                    ('Alergen', _asText(listing['allergen_notes'])),
                    ('Kemasan', _asText(listing['packaging_status'])),
                  ])
                    if (value != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          spacing: 8,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 2, child: Text(label, style: muted)),
                            Expanded(flex: 3, child: Text(value)),
                          ],
                        ),
                      ),
                  if (location != null) ...[
                    const SizedBox(height: 32),
                    Text('Lokasi pickup', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text((location['area'] ?? location['label']).toString()),
                    if (!owner)
                      Text(
                        'Alamat lengkap dibagikan setelah permintaan diterima.',
                        style: muted,
                      ),
                  ],
                  const SizedBox(height: 32),
                  ?widget.footer,
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

Widget _emptyPhoto(BuildContext context, String title) {
  final theme = Theme.of(context);
  return Container(
    color: const Color(0xFFE8F2E8),
    constraints: const BoxConstraints(minHeight: 210),
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: theme.textTheme.headlineSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: CircleAvatar(
            radius: 24,
            backgroundColor: theme.colorScheme.surface,
            child: SvgPicture.asset('assets/design/image-placeholder.svg'),
          ),
        ),
        const SizedBox(height: 8),
        const Text('Belum ada foto', textAlign: TextAlign.center),
        Text(
          'Pemilik belum menambahkan foto untuk resource ini.',
          textAlign: TextAlign.center,
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    ),
  );
}
