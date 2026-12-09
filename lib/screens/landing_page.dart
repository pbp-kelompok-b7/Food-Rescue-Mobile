import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';

class LandingPage extends StatelessWidget {
  const LandingPage({
    super.key,
    required this.controller,
    required this.howItWorksKey,
    required this.onSupply,
    required this.onRequests,
    required this.onOffer,
    this.onRegister,
    required this.footer,
  });

  final ScrollController controller;
  final GlobalKey howItWorksKey;
  final VoidCallback onSupply;
  final VoidCallback onRequests;
  final VoidCallback onOffer;
  final VoidCallback? onRegister;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final type = theme.textTheme;
    final accent = FilledButton.styleFrom(
      backgroundColor: colors.tertiary,
      foregroundColor: colors.onTertiary,
    );
    final muted = type.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
      height: 1.5,
    );
    return SingleChildScrollView(
      controller: controller,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Section(
            color: AppTheme.organic,
            padding: const EdgeInsets.fromLTRB(24, 42, 24, 32),
            children: [
              Text(
                'Berbagi pangan, kurangi sisa',
                style: AppTheme.caption.copyWith(color: colors.primary),
              ),
              const SizedBox(height: AppSpacing.extraLarge),
              Text(
                'Makanan berlebih? Bagikan, jangan buang.',
                style: type.headlineLarge?.copyWith(
                  fontSize: 32,
                  height: 1.25,
                  color: colors.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.pageInset),
              Text(
                'Temukan makanan siap konsumsi atau bahan organik yang masih '
                'bisa dimanfaatkan.',
                style: type.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: AppSpacing.pageInset),
              FilledButton(
                onPressed: onSupply,
                child: const Text('Cari resource'),
              ),
              const SizedBox(height: AppSpacing.small),
              FilledButton(
                style: accent,
                onPressed: onOffer,
                child: const Text('Tawarkan resource'),
              ),
              const SizedBox(height: AppSpacing.large),
              Text(
                'Jelajahi tanpa akun. Daftar saat ingin berbagi atau reservasi.',
                style: muted,
              ),
            ],
          ),
          _Section(
            color: colors.surface,
            children: [
              Text('Apa yang bisa dibagikan?', style: type.headlineSmall),
              const SizedBox(height: AppSpacing.large),
              _ResourceCard(
                icon: Icons.inventory_2_outlined,
                title: 'Makanan siap konsumsi',
                description:
                    'Nasi kotak, roti, dan makanan kemasan yang masih '
                    'layak dan belum dikonsumsi.',
                color: colors.tertiary,
                foreground: colors.onTertiary,
              ),
              const SizedBox(height: AppSpacing.large),
              _ResourceCard(
                icon: Icons.eco_outlined,
                title: 'Bahan organik',
                description:
                    'Ampas kopi, kulit buah, atau cangkang telur untuk '
                    'kompos dan pemanfaatan yang sesuai.',
                color: colors.secondaryContainer,
                foreground: colors.onSecondaryContainer,
              ),
            ],
          ),
          _Section(
            color: AppTheme.harvest,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Icon(
                  Icons.assignment_outlined,
                  color: colors.onTertiaryContainer,
                  size: 32,
                ),
              ),
              const SizedBox(height: AppSpacing.large),
              Text('Butuh resource tertentu?', style: type.headlineSmall),
              const SizedBox(height: AppSpacing.large),
              Text(
                'Buat request kebutuhanmu. Provider dapat menawarkan resource '
                'langsung tanpa membuat listing publik.',
                style: type.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.large),
              OutlinedButton(
                onPressed: onRequests,
                style: OutlinedButton.styleFrom(
                  backgroundColor: colors.surface,
                  foregroundColor: colors.onSurface,
                  side: BorderSide(color: colors.outline),
                ),
                child: const Text('Lihat papan request  →'),
              ),
            ],
          ),
          _Section(
            key: howItWorksKey,
            color: colors.surface,
            children: [
              Text('Ketemu, sepakat, ambil.', style: type.headlineSmall),
              const SizedBox(height: AppSpacing.extraLarge),
              const _HowItWorksStep(
                icon: Icons.search,
                title: 'Temukan yang cocok',
                description:
                    'Cek kondisi, jumlah, lokasi, dan batas waktu. '
                    'Atau tawarkan resource milikmu.',
              ),
              const SizedBox(height: AppSpacing.extraLarge),
              const _HowItWorksStep(
                icon: Icons.handshake_outlined,
                title: 'Sepakati reservasi',
                description:
                    'Klaim disetujui provider. Tawaran ke request '
                    'disetujui receiver. ACCEPTED baru mengalokasikan quantity.',
              ),
              const SizedBox(height: AppSpacing.extraLarge),
              const _HowItWorksStep(
                icon: Icons.event_available_outlined,
                title: 'Atur waktu pengambilan',
                description:
                    'WhatsApp kedua pihak wajib diisi. Provider '
                    'menjadwalkan, receiver menandai penerimaan selesai.',
              ),
              const SizedBox(height: AppSpacing.extraLarge),
              const Divider(height: 1),
              const SizedBox(height: AppSpacing.large),
              Text('Cek dulu, baru reservasi.', style: type.titleMedium),
              const SizedBox(height: AppSpacing.small),
              Text(
                'Kondisi dijelaskan pemilik, bukan diverifikasi otomatis. '
                'Kontak hanya tersedia bagi pasangan transaksi setelah '
                'ACCEPTED. Pembayaran di luar platform.',
                style: muted,
              ),
            ],
          ),
          if (onRegister != null)
            _Section(
              color: colors.primaryContainer,
              children: [
                Text(
                  'Punya lebih? Ada yang membutuhkan.',
                  style: type.headlineSmall?.copyWith(
                    color: colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: AppSpacing.medium),
                Text(
                  'Satu akun untuk berbagi sekaligus menerima.',
                  style: type.bodyMedium?.copyWith(
                    color: colors.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: AppSpacing.large),
                FilledButton(
                  style: accent,
                  onPressed: onRegister,
                  child: const Text('Daftar gratis'),
                ),
              ],
            ),
          footer,
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.color,
    required this.children,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
  });

  final Color color;
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class _ResourceCard extends StatelessWidget {
  const _ResourceCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.foreground,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.dialog),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.pageInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: foreground, size: 32),
            const SizedBox(height: AppSpacing.medium),
            Text(
              title,
              style: type.titleLarge?.copyWith(color: foreground, fontSize: 20),
            ),
            const SizedBox(height: AppSpacing.small),
            Text(
              description,
              style: type.bodyLarge?.copyWith(color: foreground),
            ),
          ],
        ),
      ),
    );
  }
}

class _HowItWorksStep extends StatelessWidget {
  const _HowItWorksStep({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: Icon(icon, color: colors.primary),
        ),
        const SizedBox(width: AppSpacing.large),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.extraSmall),
              Text(
                description,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
