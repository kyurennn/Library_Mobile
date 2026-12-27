import 'package:library_mobile/core/constants/api_endpoints.dart';
import 'package:library_mobile/core/network/api_client.dart';
import 'package:library_mobile/data/models/library_info_model.dart';

// Service API untuk profil lokasi & kontak Open Library Telkom University
class LibraryService {
  LibraryService({ApiClient? client}) : _client = client ?? ApiClient.instance;

  final ApiClient _client;

  Future<LibraryInfo> getLibraryInfo() async {
    final data =
        await _client.get(ApiEndpoints.libraryInfo) as Map<String, dynamic>;
    return LibraryInfo.fromJson(data);
  }
}
