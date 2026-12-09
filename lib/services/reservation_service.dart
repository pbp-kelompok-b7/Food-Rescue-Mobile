import '../api/api_client.dart';
import '../models/reservation.dart';
import '../models/user_ref.dart';

/// Web-service calls for the Match/Reservation module. Each method maps to one
/// Django REST Framework endpoint under `/api/v1/`. The service only sends
/// requests and parses responses; business rules live in the backend.
class ReservationService {
  ReservationService(this._client);

  final ApiClient _client;

  /// Reuse the authenticated transport for related reservation workflows.
  ApiClient get client => _client;

  /// Current authenticated session user, or null when signed out.
  Future<UserRef?> currentViewer() async {
    final data = await _client.get('/auth/session/');
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Unexpected auth session response.');
    }
    if (data['authenticated'] == false) return null;
    if (data['authenticated'] != true ||
        data['user'] is! Map<String, dynamic>) {
      throw const FormatException('Unexpected auth session response.');
    }
    return UserRef.fromJson(data['user'] as Map<String, dynamic>);
  }

  /// `GET /reservations/` — reservations the user participates in.
  /// [role] is `provider` or `receiver`; [status] is a backend status value
  /// (PENDING/ACCEPTED/REJECTED/CANCELLED); [sourceType] is LISTING_CLAIM or
  /// REQUEST_OFFER.
  Future<ReservationPage> list({
    String? role,
    String? status,
    String? sourceType,
    int? page,
    int? pageSize,
  }) async {
    final query = <String, dynamic>{};
    if (role != null) query['role'] = role;
    if (status != null) query['status'] = status;
    if (sourceType != null) query['source_type'] = sourceType;
    if (page != null) query['page'] = page;
    if (pageSize != null) query['page_size'] = pageSize;
    final data = await _client.get('/reservations/', query: query);
    return ReservationPage.fromJson(data as Map<String, dynamic>);
  }

  /// `GET /reservations/{id}/`.
  Future<Reservation> detail(int id) async {
    final data = await _client.get('/reservations/$id/');
    return Reservation.fromJson(data as Map<String, dynamic>);
  }

  /// `GET /listings/{id}/` — the listing being claimed (public read). Returned
  /// as a raw map; the Supply Listing module owns the typed model.
  Future<Map<String, dynamic>> fetchListing(int id) async {
    final data = await _client.get('/listings/$id/');
    return data as Map<String, dynamic>;
  }

  /// `GET /requests/{id}/` — the request being offered to (public read). Used
  /// to prefill the offer terms that must match the request.
  Future<Map<String, dynamic>> fetchRequest(int id) async {
    final data = await _client.get('/requests/$id/');
    return data as Map<String, dynamic>;
  }

  /// `GET /requests/` — public requests accepting offers.
  Future<Map<String, dynamic>> browseRequests({
    String? search,
    int page = 1,
  }) async {
    final query = <String, dynamic>{'page': page, 'page_size': 20};
    if (search != null && search.isNotEmpty) query['q'] = search;
    final data = await _client.get('/requests/', query: query);
    if (data is! Map<String, dynamic> || data['results'] is! List) {
      throw const FormatException('Unexpected request list response.');
    }
    return data;
  }

  /// `POST /listings/{listingId}/claims/` — claim a supply listing. The body
  /// carries only `quantity`; the backend derives the rest from the listing.
  Future<Reservation> claimListing({
    required int listingId,
    required String quantity,
  }) async {
    await _client.bootstrapCsrf();
    final data = await _client.post(
      '/listings/$listingId/claims/',
      body: {'quantity': quantity},
    );
    return Reservation.fromJson(data as Map<String, dynamic>);
  }

  /// `POST /requests/{requestId}/offers/` — offer resource to a request.
  /// [body] must match the request's resource_type/category/unit/intended_use
  /// or the backend rejects it with `terms_mismatch`.
  Future<Reservation> offerToRequest({
    required int requestId,
    required Map<String, dynamic> body,
  }) async {
    await _client.bootstrapCsrf();
    final data = await _client.post('/requests/$requestId/offers/', body: body);
    return Reservation.fromJson(data as Map<String, dynamic>);
  }

  /// `PATCH /reservations/{id}/` — revise a PENDING reservation's quantity.
  /// Requires the latest [expectedVersion] (optimistic concurrency).
  Future<Reservation> revise({
    required int id,
    required String quantity,
    required int expectedVersion,
  }) async {
    await _client.bootstrapCsrf();
    final data = await _client.patch(
      '/reservations/$id/',
      body: {'quantity': quantity, 'expected_version': expectedVersion},
    );
    return Reservation.fromJson(data as Map<String, dynamic>);
  }

  /// `POST /reservations/{id}/accept/`. Requires [expectedVersion].
  Future<Reservation> accept({
    required int id,
    required int expectedVersion,
  }) async {
    await _client.bootstrapCsrf();
    final data = await _client.post(
      '/reservations/$id/accept/',
      body: {'expected_version': expectedVersion},
    );
    return Reservation.fromJson(data as Map<String, dynamic>);
  }

  /// `POST /reservations/{id}/reject/`. Requires [reason] and [expectedVersion].
  Future<Reservation> reject({
    required int id,
    required String reason,
    required int expectedVersion,
  }) async {
    await _client.bootstrapCsrf();
    final data = await _client.post(
      '/reservations/$id/reject/',
      body: {'reason': reason, 'expected_version': expectedVersion},
    );
    return Reservation.fromJson(data as Map<String, dynamic>);
  }

  /// `POST /reservations/{id}/cancel/`. Requires [reason].
  Future<Reservation> cancel({required int id, required String reason}) async {
    await _client.bootstrapCsrf();
    final data = await _client.post(
      '/reservations/$id/cancel/',
      body: {'reason': reason},
    );
    return Reservation.fromJson(data as Map<String, dynamic>);
  }
}
