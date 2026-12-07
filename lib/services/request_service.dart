import '../api/api_client.dart';
import '../models/request_browse.dart';
import '../models/resource_request.dart';

class RequestService {
  RequestService(this._client);

  final ApiClient _client;

  Future<ResourceRequest> detail(int id) async {
    final data = await _client.get('/requests/$id/') as Map<String, dynamic>;
    return ResourceRequest.fromJson(data);
  }

  Future<RequestPage> listPublic({
    int page = 1,
    String search = '',
    String area = '',
    RequestFilters filters = const RequestFilters(),
  }) async {
    final data = await _client.get(
      '/requests/',
      query: {
        'page': page,
        if (search.isNotEmpty) 'q': search,
        if (area.isNotEmpty) 'area': area,
        ...filters.toQuery(),
      },
    ) as Map<String, dynamic>;
    return RequestPage.fromJson(data);
  }

  Future<RequestFilterOptions> filterOptions() async {
    final data = await _client.get('/reference-data/') as Map<String, dynamic>;
    return RequestFilterOptions.fromJson(data);
  }
}
