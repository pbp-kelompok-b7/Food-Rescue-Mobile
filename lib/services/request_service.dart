import '../api/api_client.dart';
import '../models/request_amount.dart';
import '../models/request_browse.dart';
import '../models/request_location.dart';
import '../models/resource_request.dart';
import '../models/user_ref.dart';

typedef RequestViewer = ({int id, bool isAdmin});

class RequestService {
  RequestService(this._client);

  final ApiClient _client;

  Future<RequestViewer?> currentViewer() async {
    final data = await _client.get('/auth/session/');
    if (data is Map<String, dynamic>) {
      if (data['authenticated'] == false) return null;
      final user = data['user'];
      if (data['authenticated'] == true &&
          user is Map<String, dynamic> &&
          user['id'] is int) {
        return (id: user['id'] as int, isAdmin: user['is_admin'] == true);
      }
    }
    throw const FormatException('Unexpected auth session response.');
  }

  Future<UserRef> signIn({
    required String email,
    required String password,
  }) async {
    await _client.bootstrapCsrf();
    final data = await _client.post(
      '/auth/login/',
      body: {'email': email, 'password': password},
    ) as Map<String, dynamic>;
    return UserRef.fromJson(data);
  }

  Future<ResourceRequest> detail(int id) async {
    final data = await _client.get('/requests/$id/') as Map<String, dynamic>;
    return ResourceRequest.fromJson(data);
  }

  Future<void> close(int id, String reason) async {
    await _client.bootstrapCsrf();
    await _client.post('/requests/$id/close/', body: {'reason': reason});
  }

  Future<void> remove(int id) async {
    await _client.bootstrapCsrf();
    await _client.delete('/requests/$id/');
  }

  Future<RequestPage> listPublic({
    int page = 1,
    String search = '',
    String area = '',
    RequestFilters filters = const RequestFilters(),
  }) => _list(page: page, search: search, area: area, filters: filters);

  Future<RequestPage> listMine({
    int page = 1,
    String search = '',
    String area = '',
    RequestFilters filters = const RequestFilters(),
  }) => _list(
    page: page,
    search: search,
    area: area,
    filters: filters,
    mine: true,
  );

  Future<RequestPage> _list({
    required int page,
    required String search,
    required String area,
    required RequestFilters filters,
    bool mine = false,
  }) async {
    final data = await _client.get(
      '/requests/',
      query: {
        'page': page,
        if (mine) 'scope': 'mine',
        if (search.isNotEmpty) 'q': search,
        if (area.isNotEmpty) 'area': area,
        ...filters.toQuery(mine: mine),
      },
    ) as Map<String, dynamic>;
    return RequestPage.fromJson(data);
  }

  Future<RequestFilterOptions> filterOptions() async {
    final data = await _client.get('/reference-data/') as Map<String, dynamic>;
    return RequestFilterOptions.fromJson(data);
  }

  Future<List<RequestLocation>> searchLocations(String query) =>
      _lookupLocations('/locations/search/', query);

  Future<List<RequestLocation>> suggestLocations(String query) =>
      _lookupLocations('/locations/suggestions/', query);

  Future<List<RequestLocation>> _lookupLocations(
    String path,
    String query,
  ) async {
    final data =
        await _client.get(path, query: {'q': query}) as Map<String, dynamic>;
    return [
      for (final result in data['results'] as List<dynamic>)
        RequestLocation.fromJson(result as Map<String, dynamic>),
    ];
  }

  Future<bool> save({
    ResourceRequest? original,
    String? title,
    String? description,
    required String resourceType,
    required String category,
    required String intendedUse,
    required String quantity,
    required String unit,
    required RequestLocation location,
    required bool donateOnly,
    required String? maxUnitPrice,
    required DateTime validUntil,
  }) async {
    final oldLocation = original?.location;
    final body = <String, dynamic>{
      if (title != null &&
          (original == null || title.trim() != (original.title ?? '')))
        'title': title.trim(),
      if (description != null &&
          (original == null ||
              description.trim() != (original.description ?? '')))
        'description': description.trim(),
      if (resourceType != original?.resourceType) 'resource_type': resourceType,
      if (category != original?.category) 'category': category,
      if (intendedUse != original?.intendedUse) 'intended_use': intendedUse,
      if (original == null ||
          requestDecimalAmount(quantity, places: 3) !=
              requestDecimalAmount(original.quantityNeeded, places: 3))
        'quantity_needed': quantity,
      if (unit != original?.unit) 'unit': unit,
      if (location.label != oldLocation?.label ||
          location.area != oldLocation?.area ||
          location.latitude != oldLocation?.latitude ||
          location.longitude != oldLocation?.longitude)
        'location': location.toJson(),
      if (donateOnly != original?.donateOnly) 'donate_only': donateOnly,
      if (original == null ||
          (!(donateOnly && original.donateOnly) &&
              requestDecimalAmount(maxUnitPrice, places: 2) !=
                  requestDecimalAmount(original.maxUnitPrice, places: 2)))
        'max_unit_price': maxUnitPrice,
      if (validUntil != original?.validUntil)
        'valid_until': validUntil.toUtc().toIso8601String(),
    };
    if (body.isEmpty) return false;
    await _client.bootstrapCsrf();
    if (original == null) {
      await _client.post('/requests/', body: body);
    } else {
      await _client.patch('/requests/${original.id}/', body: body);
    }
    return true;
  }
}
