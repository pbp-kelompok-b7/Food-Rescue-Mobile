import '../api/api_client.dart';
import '../models/pickup.dart';

/// Calls the authenticated, non-admin pickup endpoints.
class PickupService {
  PickupService([ApiClient? client]) : _client = client ?? ApiClient();

  final ApiClient _client;

  /// POST `/reservations/{id}/pickup/` creates a pickup for an accepted
  /// reservation. Only its provider may schedule it; the backend sets the
  /// agreed location from the accepted snapshot.
  Future<Pickup> schedule({
    required int reservationId,
    required DateTime scheduledAt,
    String? instructions,
  }) async {
    await _client.bootstrapCsrf();
    final data = await _client.post(
      '/reservations/$reservationId/pickup/',
      body: {
        'scheduled_at': scheduledAt.toIso8601String(),
        'instructions': instructions,
      },
    );
    return Pickup.fromJson(data as Map<String, dynamic>);
  }

  /// GET `/pickups/` returns the signed-in user's paginated pickup list.
  /// Supports the backend `role`, `status`, `page`, and `page_size` filters.
  Future<PickupPageData> list({
    String? role,
    PickupStatus? status,
    int page = 1,
    int pageSize = 20,
  }) async {
    final query = <String, dynamic>{
      'page': page,
      'page_size': pageSize,
      'role': ?role,
      'status': ?status?.apiValue,
    };
    final data = await _client.get('/pickups/', query: query);
    return PickupPageData.fromJson(data as Map<String, dynamic>);
  }

  /// GET `/pickups/{id}/` returns one pickup visible to its participants.
  Future<Pickup> detail(int id) async {
    final data = await _client.get('/pickups/$id/');
    return Pickup.fromJson(data as Map<String, dynamic>);
  }

  /// PATCH `/pickups/{id}/` updates provider instructions while the pickup
  /// and its accepted reservation are still eligible for changes.
  Future<Pickup> updateInstructions({
    required int id,
    required String? instructions,
  }) async {
    await _client.bootstrapCsrf();
    final data = await _client.patch(
      '/pickups/$id/',
      body: {'instructions': instructions},
    );
    return Pickup.fromJson(data as Map<String, dynamic>);
  }

  /// POST `/pickups/{id}/complete/` records receiver confirmation that all
  /// reserved resource was received. The endpoint accepts an empty body.
  Future<Pickup> complete(int id) async {
    await _client.bootstrapCsrf();
    final data = await _client.post('/pickups/$id/complete/', body: const {});
    return Pickup.fromJson(data as Map<String, dynamic>);
  }

  /// POST `/pickups/{id}/no-show/` records a provider's required explanation
  /// after the scheduled pickup time; the backend also cancels the reservation.
  Future<Pickup> noShow({required int id, required String reason}) async {
    await _client.bootstrapCsrf();
    final data = await _client.post(
      '/pickups/$id/no-show/',
      body: {'reason': reason},
    );
    return Pickup.fromJson(data as Map<String, dynamic>);
  }
}

/// One page from the backend's `{count, next, previous, results}` response.
class PickupPageData {
  const PickupPageData({
    required this.count,
    required this.results,
    this.next,
    this.previous,
  });

  final int count;
  final List<Pickup> results;
  final String? next;
  final String? previous;

  factory PickupPageData.fromJson(Map<String, dynamic> json) {
    final rawResults = (json['results'] as List?) ?? const [];
    return PickupPageData(
      count: (json['count'] as num?)?.toInt() ?? rawResults.length,
      next: json['next'] as String?,
      previous: json['previous'] as String?,
      results: rawResults
          .whereType<Map<String, dynamic>>()
          .map(Pickup.fromJson)
          .toList(growable: false),
    );
  }
}
