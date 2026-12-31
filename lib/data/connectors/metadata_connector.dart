import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:pocketcrm/core/utils/storage_service.dart';
import 'package:graphql_flutter/graphql_flutter.dart';
import 'package:pocketcrm/core/auth/auth_service.dart';
import 'package:pocketcrm/domain/models/metadata/object_metadata.dart';

class MetadataConnector {
  final GraphQLClient client;
  final AuthService? authService;
  final StorageService storageService;
  final http.Client? httpClient;

  /// Safety stop for the page loop, far above any real workspace.
  static const int _maxPages = 50;

  MetadataConnector({
    required this.client,
    required this.storageService,
    this.authService,
    this.httpClient,
  });

  Future<List<ObjectMetadata>> getWorkspaceMetadata() async {
    final token = await storageService.read(key: 'api_token');
    final instanceUrl = await storageService.read(key: 'instance_url');

    if (token == null || instanceUrl == null) {
      return [];
    }

    try {
      // Recent Twenty versions return 60 objects per page: without following
      // the cursor, the remaining objects would silently be missing.
      final dataList = <dynamic>[];
      final seenCursors = <String>{};
      String? cursor;
      for (var page = 0; page < _maxPages; page++) {
        final Map<String, dynamic>? pageInfo;
        final List<dynamic> objects;
        try {
          final body = await _fetchObjectsPage(instanceUrl, token, cursor);
          objects = _objectsOf(body);
          pageInfo = _pageInfoOf(body);
        } catch (e) {
          if (page == 0) rethrow;
          // A partial list is still more useful than none.
          debugPrint('Metadata page ${page + 1} failed: $e');
          break;
        }
        dataList.addAll(objects);

        final next = pageInfo?['endCursor'];
        if (pageInfo?['hasNextPage'] != true ||
            objects.isEmpty ||
            next is! String ||
            !seenCursors.add(next)) {
          break;
        }
        cursor = next;
      }

      return dataList.map((obj) {
        final fieldsList = obj['fields'] as List? ?? [];
        
        final mappedNode = Map<String, dynamic>.from(obj);
        mappedNode['fields'] = fieldsList;

        return ObjectMetadata.fromJson(mappedNode);
      }).toList();
    } catch (e) {
      throw Exception('REST fetch failed: $e');
    }
  }

  Future<dynamic> _fetchObjectsPage(
    String instanceUrl,
    String token,
    String? cursor,
  ) async {
    var url = Uri.parse('$instanceUrl/rest/metadata/objects');
    if (cursor != null) {
      url = url.replace(queryParameters: {'starting_after': cursor});
    }
    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
    final response = await (httpClient?.get(url, headers: headers) ??
            http.get(url, headers: headers))
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('REST API error: ${response.statusCode} - ${response.body}');
    }
    return jsonDecode(response.body);
  }

  static List<dynamic> _objectsOf(dynamic body) {
    if (body is List) return body;
    if (body is! Map) return const [];

    final data = body['data'];
    if (data is List) return data;
    final objects = data is Map ? data['objects'] : null;
    if (objects is List) return objects;
    if (body['objects'] is List) return body['objects'] as List;
    // Fallback if REST strangely wraps in edges
    if (objects is Map && objects['edges'] is List) {
      return (objects['edges'] as List).map((e) => e['node']).toList();
    }
    return const [];
  }

  static Map<String, dynamic>? _pageInfoOf(dynamic body) {
    if (body is! Map) return null;
    final data = body['data'];
    final objects = data is Map ? data['objects'] : null;
    final pageInfo = body['pageInfo'] ??
        (data is Map ? data['pageInfo'] : null) ??
        (objects is Map ? objects['pageInfo'] : null);
    return pageInfo is Map ? Map<String, dynamic>.from(pageInfo) : null;
  }
}
