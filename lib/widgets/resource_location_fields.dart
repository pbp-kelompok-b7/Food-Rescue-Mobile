// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// Shared resource-location input for listings, requests, and reservation offers.
class ResourceLocationFields extends StatelessWidget {
  const ResourceLocationFields({
    super.key,
    required this.labelController,
    required this.areaController,
    required this.latitudeController,
    required this.longitudeController,
    this.errors = const {},
    this.enabled = true,
  });

  final TextEditingController labelController;
  final TextEditingController areaController;
  final TextEditingController latitudeController;
  final TextEditingController longitudeController;
  final Map<String, String> errors;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: labelController,
          enabled: enabled,
          maxLength: 300,
          decoration: InputDecoration(
            labelText: 'Alamat atau titik temu',
            errorText: errors['location'],
          ),
        ),
        const SizedBox(height: AppSpacing.small),
        TextField(
          controller: areaController,
          enabled: enabled,
          maxLength: 100,
          decoration: const InputDecoration(labelText: 'Area'),
        ),
        const SizedBox(height: AppSpacing.small),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: latitudeController,
                enabled: enabled,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(labelText: 'Latitude'),
              ),
            ),
            const SizedBox(width: AppSpacing.small),
            Expanded(
              child: TextField(
                controller: longitudeController,
                enabled: enabled,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(labelText: 'Longitude'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.small),
        Text(
          'Isi koordinat lokasi agar provider dan receiver dapat menemukan titik pickup.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
