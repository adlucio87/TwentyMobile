import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:graphql_flutter/graphql_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketcrm/core/utils/storage_service.dart';
import 'package:pocketcrm/data/connectors/metadata_connector.dart';

class _FakeStorage extends Fake implements StorageService {
  @override
  Future<String?> read({required String key}) async => switch (key) {
        'api_token' => 'token',
        'instance_url' => 'https://crm.example.com',
        _ => null,
      };
}

Map<String, dynamic> _object(String name, {List<Object>? fields}) => {
      'id': 'id-$name',
      'nameSingular': name,
      'namePlural': '${name}s',
      'fields': ?fields,
    };

http.Response _json(Object body) => http.Response(jsonEncode(body), 200);

void main() {
  late List<Uri> requests;

  MetadataConnector connector(http.Response Function(String? cursor) respond) {
    requests = [];
    return MetadataConnector(
      client: GraphQLClient(
        link: HttpLink('https://crm.example.com/metadata'),
        cache: GraphQLCache(),
      ),
      storageService: _FakeStorage(),
      httpClient: MockClient((request) async {
        requests.add(request.url);
        expect(request.headers['Authorization'], 'Bearer token');
        return respond(request.url.queryParameters['starting_after']);
      }),
    );
  }

  test('follows the cursor and reads the stage options', () async {
    final objects = await connector(
      (cursor) => cursor == null
          ? _json({
              'data': {
                'objects': [_object('person')],
              },
              'pageInfo': {'hasNextPage': true, 'endCursor': 'c1'},
            })
          : _json({
              'data': [
                _object('opportunity', fields: [
                  {
                    'id': 'f',
                    'name': 'stage',
                    'type': 'SELECT',
                    'options': [
                      {'value': 'LEAD', 'label': 'Hot lead', 'position': 0, 'color': 'sky'},
                    ],
                  },
                ]),
              ],
              'pageInfo': {'hasNextPage': false, 'endCursor': 'c2'},
            }),
    ).getWorkspaceMetadata();

    expect(objects.map((o) => o.nameSingular), ['person', 'opportunity']);
    expect(objects.last.fields.single.options.single.label, 'Hot lead');
    expect(requests.map((u) => u.query), ['', 'starting_after=c1']);
  });

  test('makes a single request when there is no page info', () async {
    final objects = await connector((_) => _json([_object('person')]))
        .getWorkspaceMetadata();
    expect(objects, hasLength(1));
    expect(requests, hasLength(1));
  });

  test('stops when the server repeats the same cursor', () async {
    await connector(
      (_) => _json({
        'data': [_object('person')],
        'pageInfo': {'hasNextPage': true, 'endCursor': 'same'},
      }),
    ).getWorkspaceMetadata();
    expect(requests, hasLength(2));
  });

  test('keeps the first page when a later one fails', () async {
    final objects = await connector(
      (cursor) => cursor == null
          ? _json({
              'data': [_object('person')],
              'pageInfo': {'hasNextPage': true, 'endCursor': 'c1'},
            })
          : http.Response('error', 500),
    ).getWorkspaceMetadata();
    expect(objects.single.nameSingular, 'person');
  });

  test('fails when the first page fails', () {
    expect(
      connector((_) => http.Response('denied', 403)).getWorkspaceMetadata(),
      throwsException,
    );
  });
}
