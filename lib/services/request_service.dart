import '../api/api_client.dart';
import '../models/resource_request.dart';

class RequestService {
  RequestService(this._client);

  final ApiClient _client;

  Future<ResourceRequest> detail(int id) async {
    final data = await _client.get('/requests/$id/') as Map<String, dynamic>;
    return ResourceRequest.fromJson(data);
  }

  Future<List<ResourceRequest>> listPublic() async {
    final data = await _client.get('/requests/') as Map<String, dynamic>;
    final results = data['results'] as List<dynamic>;
    return [
      for (final entry in results)
        ResourceRequest.fromJson(entry as Map<String, dynamic>),
    ];
  }
}
