import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

class MobileAppFooter extends StatelessWidget {
  const MobileAppFooter({
    super.key,
    required this.onHome,
    required this.onSupply,
    required this.onRequests,
    required this.onHowItWorks,
    required this.onReservations,
    required this.onPickup,
    this.shareAndAccountLinks,
    this.onOffer,
    this.onCreateRequest,
    this.onLogin,
    this.onRegister,
  });

  final VoidCallback onHome;
  final VoidCallback onSupply;
  final VoidCallback onRequests;
  final VoidCallback onHowItWorks;
  final VoidCallback onReservations;
  final VoidCallback onPickup;
  final List<(String, VoidCallback)>? shareAndAccountLinks;
  final VoidCallback? onOffer, onCreateRequest, onLogin, onRegister;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final copy = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
      height: 1.5,
    );
    final small = copy?.copyWith(fontSize: 12);
    final label = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w700,
      fontVariations: const [FontVariation.weight(700)],
    );
    return Material(
      color: colors.surface,
      shape: Border(top: BorderSide(color: colors.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageInset,
          vertical: AppSpacing.extraLarge,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: onHome,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.small),
                child: Text(
                  'food rescue',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: colors.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.extraSmall),
            Text(
              'Mempertemukan pemilik pangan berlebih dengan yang bisa '
              'memanfaatkannya. Untuk makanan siap konsumsi dan bahan organik.',
              style: copy,
            ),
            const SizedBox(height: AppSpacing.extraLarge),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _FooterGroup(
                    title: 'Jelajahi',
                    links: [
                      ('Cari resource', onSupply),
                      ('Papan request', onRequests),
                      ('Cara kerja', onHowItWorks),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.large),
                Expanded(
                  child: _FooterGroup(
                    title: 'Berbagi & akun',
                    links:
                        shareAndAccountLinks ??
                        [
                          ('Tawarkan resource', onOffer ?? onSupply),
                          ('Buat request', onCreateRequest ?? onRequests),
                          ('Masuk', onLogin ?? onHome),
                          ('Daftar', onRegister ?? onHome),
                        ],
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.extraLarge),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.large),
            Text('Periksa kondisi sebelum reservasi.', style: label),
            const SizedBox(height: AppSpacing.small),
            Text(
              'Kondisi dan kesesuaian dijelaskan pemilik, bukan diverifikasi '
              'otomatis. Kontak dibuka bagi pasangan transaksi setelah '
              'ACCEPTED. Pembayaran dan negosiasi berlangsung di luar platform.',
              style: copy,
            ),
            const SizedBox(height: AppSpacing.extraLarge),
            Text('© ${DateTime.now().year} Food Rescue', style: small),
            const SizedBox(height: AppSpacing.small),
            Text('Pencarian lokasi: OpenStreetMap / Nominatim', style: small),
          ],
        ),
      ),
    );
  }
}

class _FooterGroup extends StatelessWidget {
  const _FooterGroup({required this.title, required this.links});

  final String title;
  final List<(String, VoidCallback)> links;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
            fontVariations: const [FontVariation.weight(700)],
          ),
        ),
        const SizedBox(height: AppSpacing.extraSmall),
        for (final (label, onTap) in links)
          InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class TransactionFooter extends StatelessWidget {
  const TransactionFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final copy = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      height: 1.5,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.extraLarge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pembayaran dan koordinasi dilakukan langsung antara peserta.',
            style: copy,
          ),
          const SizedBox(height: AppSpacing.small),
          Text(
            '© ${DateTime.now().year} Food Rescue',
            style: copy?.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}
