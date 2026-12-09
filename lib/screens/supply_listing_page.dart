import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/food_rescue_api.dart';
import '../widgets/status_badge.dart';
import 'supply_editor.dart';

export 'supply_editor.dart';

class SupplyListingPage extends StatefulWidget {
  const SupplyListingPage({
    super.key,
    required this.api,
    required this.user,
    required this.onLogin,
    required this.onClaim,
  });

  final FoodRescueApi api;
  final Json? user;
  final Future<Json?> Function() onLogin;
  final VoidCallback onClaim;

  @override
  State<SupplyListingPage> createState() => _SupplyListingPageState();
}

class _SupplyListingPageState extends State<SupplyListingPage> {
  final _search = TextEditingController();
  final _area = TextEditingController();
  String _term = '';
  String _mode = '';
  String _type = '';
  String _category = '';
  String _suitability = '';
  String _ordering = '-created_at';
  bool _mine = false;
  int _page = 1;
  late Future<Json> _future;
  Future<Json>? _reference;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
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
    _search.dispose();
    _area.dispose();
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
    if (_area.text.trim().isNotEmpty) 'area': _area.text.trim(),
    if (_mine) 'scope': 'mine',
  });

  void _load({int page = 1}) => setState(() {
    _page = page;
    _future = _fetch();
  });

  Future<void> _searchSupply() async {
    _term = _search.text.trim();
    if (_term.length == 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan minimal dua karakter.')),
      );
      return;
    }
    _load();
  }

  Future<void> _edit() async {
    final user = widget.user ?? await widget.onLogin();
    if (!mounted || user == null) return;
    final listing = await Navigator.push<Json>(
      context,
      MaterialPageRoute(builder: (_) => SupplyEditor(api: widget.api)),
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
        ),
      ),
    );
    if (mounted) _load(page: _page);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'SUPPLY / BERBAGI YANG BERARTI',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 16),
        Text('Surplus ketemu manfaat.', style: theme.textTheme.headlineLarge),
        const Text(
          'Cari makanan kemasan atau bahan organik yang bisa dimanfaatkan.',
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _search,
          onSubmitted: (_) => _searchSupply(),
          decoration: const InputDecoration(
            labelText: 'Cari resource',
            hintText: 'Nasi, roti, ampas kopi',
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _searchSupply,
          child: const Text('Cari resource'),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Filter'),
          onExpansionChanged: (expanded) {
            if (expanded && _reference == null) {
              setState(() => _reference = widget.api.referenceData());
            }
          },
          children: [
            TextField(
              controller: _area,
              decoration: const InputDecoration(labelText: 'Area'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Jenis resource'),
              items: const [
                DropdownMenuItem(value: '', child: Text('Semua jenis')),
                DropdownMenuItem(
                  value: 'PACKAGED_FOOD_SURPLUS',
                  child: Text('Siap konsumsi'),
                ),
                DropdownMenuItem(
                  value: 'COMPOSTABLE_FOOD_WASTE',
                  child: Text('Bahan organik'),
                ),
              ],
              onChanged: (value) => setState(() {
                _type = value ?? '';
                _category = '';
              }),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _mode,
              decoration: const InputDecoration(labelText: 'Cara berbagi'),
              items: const [
                DropdownMenuItem(value: '', child: Text('Donasi & jual')),
                DropdownMenuItem(value: 'DONATE', child: Text('Donasi')),
                DropdownMenuItem(value: 'SELL', child: Text('Jual')),
              ],
              onChanged: (value) => _mode = value ?? '',
            ),
            const SizedBox(height: 8),
            FutureBuilder<Json>(
              future: _reference,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _LoadFailure(
                    error: snapshot.error,
                    retry: () =>
                        setState(() => _reference = widget.api.referenceData()),
                  );
                }
                final data = snapshot.data;
                if (data == null) {
                  return const Padding(
                    padding: EdgeInsets.all(8),
                    child: LinearProgressIndicator(),
                  );
                }
                final categories = (data['categories'] as List)
                    .cast<Json>()
                    .where(
                      (item) => _type.isEmpty || item['resource_type'] == _type,
                    );
                return Column(
                  spacing: 8,
                  children: [
                    _filterPicker(
                      'Kategori',
                      _category,
                      categories,
                      (value) => _category = value,
                      key: ValueKey(_type),
                    ),
                    _filterPicker(
                      'Pemanfaatan',
                      _suitability,
                      (data['suitabilities'] as List).cast<Json>(),
                      (value) => _suitability = value,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _ordering,
              decoration: const InputDecoration(labelText: 'Urutkan'),
              items: const [
                DropdownMenuItem(value: '-created_at', child: Text('Terbaru')),
                DropdownMenuItem(
                  value: 'available_until',
                  child: Text('Batas pickup terdekat'),
                ),
              ],
              onChanged: (value) => _ordering = value ?? '-created_at',
            ),
            TextButton(
              onPressed: _searchSupply,
              child: const Text('Terapkan filter'),
            ),
          ],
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
        const SizedBox(height: 8),
        Text(
          _mine ? 'Listing saya' : 'Pilihan untuk dimanfaatkan',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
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
            if (listings.isEmpty) {
              return const Text('Belum ada resource yang cocok.');
            }
            return Column(
              spacing: 12,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final listing in listings)
                  _ListingCard(listing: listing, onTap: () => _detail(listing)),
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
      ],
    );
  }

  Widget _filterPicker(
    String label,
    String selection,
    Iterable<Json> options,
    ValueChanged<String> onChanged, {
    Key? key,
  }) => DropdownButtonFormField<String>(
    key: key,
    isExpanded: true,
    initialValue: selection,
    decoration: InputDecoration(labelText: label),
    items: [
      const DropdownMenuItem(value: '', child: Text('Semua')),
      for (final item in options)
        DropdownMenuItem(
          value: item['code'] as String,
          child: Text(item['label'] as String),
        ),
    ],
    onChanged: (value) => onChanged(value ?? ''),
  );
}

class _ListingCard extends StatelessWidget {
  const _ListingCard({required this.listing, required this.onTap});

  final Json listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final food = listing['resource_type'] == 'PACKAGED_FOOD_SURPLUS';
    final photo = listing['image'];
    final location = listing['location'] as Map?;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: food
                ? theme.colorScheme.tertiary
                : theme.colorScheme.primaryContainer,
            child: _line(
              food ? 'resource' : 'compost',
              food ? 'Siap konsumsi' : 'Bahan organik',
              padding: 16,
            ),
          ),
          if (photo is String && photo.startsWith('http'))
            Image.network(
              photo,
              height: 170,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              spacing: 8,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: StatusBadge(
                    label: listing['mode'] == 'SELL' ? 'Jual' : 'Donasi',
                    tone: StatusBadgeTone.success,
                  ),
                ),
                Text(
                  listing['title'].toString(),
                  style: theme.textTheme.titleLarge,
                ),
                Text(
                  '${listing['quantity_available']} ${listing['unit']} tersedia',
                ),
                if (listing['mode'] == 'SELL')
                  Text('Rp ${listing['unit_price']} per ${listing['unit']}'),
                const Divider(),
                _line(
                  'deadline',
                  'Batas: ${_deadline(listing['available_until'])}',
                ),
                if (location != null)
                  _line(
                    'pin',
                    (location['area'] ?? location['label']).toString(),
                  ),
                if (food) _line('use', 'Konsumsi manusia'),
                if (listing['condition'] != null)
                  Text(listing['condition'].toString()),
                OutlinedButton(
                  onPressed: onTap,
                  child: const Text('Lihat detail →'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Widget _line(String icon, String text, {double padding = 0}) => Padding(
  padding: EdgeInsets.all(padding),
  child: Row(
    children: [
      SvgPicture.asset('assets/design/$icon.svg', width: 18, height: 18),
      const SizedBox(width: 8),
      Expanded(child: Text(text)),
    ],
  ),
);

String _deadline(dynamic value) {
  final parsed = DateTime.tryParse(value.toString());
  if (parsed == null) return '—';
  final local = parsed.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year}, ${two(local.hour)}:${two(local.minute)}';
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
  });
  final String id;
  final FoodRescueApi api;
  final Json? user;
  final Future<Json?> Function() onLogin;
  final VoidCallback onClaim;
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
    appBar: AppBar(title: const Text('Detail supply')),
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
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'SUPPLY / DETAIL',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                listing['title'].toString(),
                style: theme.textTheme.headlineLarge,
              ),
              const SizedBox(height: 12),
              Text(
                '${listing['quantity_available']} ${listing['unit']} tersedia · ${listing['mode'] == 'SELL' ? 'Rp ${listing['unit_price']}' : 'Donasi'}',
              ),
              const SizedBox(height: 12),
              Text(listing['description'].toString()),
              const Divider(height: 32),
              Text('Kondisi dan pickup', style: theme.textTheme.titleLarge),
              Text(listing['condition'].toString()),
              if (location != null)
                _line(
                  'pin',
                  (location['label'] ?? location['area']).toString(),
                ),
              _line('deadline', _deadline(listing['available_until'])),
              for (final key in [
                'storage_notes',
                'allergen_notes',
                'packaging_status',
              ])
                if (listing[key] != null) Text(listing[key].toString()),
              const SizedBox(height: 20),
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
                    onPressed: _working ? null : () => _manage(delete: false),
                    child: const Text('Tutup listing'),
                  ),
                TextButton(
                  onPressed: _working ? null : () => _manage(delete: true),
                  child: const Text('Hapus atau arsipkan'),
                ),
              ] else if (open)
                FilledButton(
                  onPressed: () async {
                    final user = _user ?? await widget.onLogin();
                    if (!context.mounted || user == null) return;
                    if (_user == null) setState(() => _user = user);
                    if ((listing['owner'] as Map?)?['id']?.toString() ==
                        user['id']?.toString()) {
                      return;
                    }
                    Navigator.pop(context);
                    widget.onClaim();
                  },
                  child: Text(
                    _user == null
                        ? 'Masuk untuk ajukan klaim'
                        : 'Buka reservasi',
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
