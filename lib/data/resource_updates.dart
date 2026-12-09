import 'package:flutter/foundation.dart';

/// Invalidates resource views after successful writes across API services.
class ResourceUpdates extends ChangeNotifier {
  static final instance = ResourceUpdates._();
  ResourceUpdates._();

  void didWrite(String path) {
    final segment = path.replaceFirst(RegExp(r'^/+'), '').split('/').first;
    if (const {
      'listings',
      'requests',
      'reservations',
      'pickups',
    }.contains(segment)) {
      notifyListeners();
    }
  }
}
