import 'package:flutter_test/flutter_test.dart';
import 'package:gql/language.dart' show printNode;
import 'package:graphql_flutter/graphql_flutter.dart';
import 'package:mockito/mockito.dart';
import 'package:pocketcrm/data/connectors/dynamic_object_connector.dart';
import 'package:pocketcrm/data/graphql/dynamic_query_builder.dart';
import 'package:pocketcrm/domain/models/metadata/field_metadata.dart';
import 'package:pocketcrm/domain/models/metadata/object_metadata.dart';

import 'twenty_connector_test.mocks.dart';

void main() {
  final opportunityMetadata = ObjectMetadata(
    id: 'obj-opp',
    nameSingular: 'opportunity',
    namePlural: 'opportunities',
    fields: [
      FieldMetadata(id: 'f1', name: 'name', type: 'TEXT'),
      FieldMetadata(id: 'f2', name: 'company', type: 'RELATION'),
      FieldMetadata(id: 'f3', name: 'messageThreadTargets', type: 'RELATION'),
      FieldMetadata(id: 'f4', name: 'messageThreads', type: 'RELATION'),
      FieldMetadata(id: 'f5', name: 'calendarEventTargets', type: 'RELATION'),
    ],
  );

  group('DynamicQueryBuilder', () {
    test('skips messageThreadTargets and messageThreads in field selection', () {
      final query = DynamicQueryBuilder.buildListQuery(opportunityMetadata);

      expect(query, contains('name'));
      expect(query, contains('company { id name }'));
      expect(query, contains('calendarEventTargets { id title }'));
      expect(query, isNot(contains('messageThreadTargets')));
      expect(query, isNot(contains('messageThreads')));
    });

    test('omits all RELATION fields when includeRelations is false', () {
      final query = DynamicQueryBuilder.buildListQuery(
        opportunityMetadata,
        includeRelations: false,
      );

      expect(query, contains('name'));
      expect(query, isNot(contains('company')));
      expect(query, isNot(contains('calendarEventTargets')));
    });
  });

  group('DynamicObjectConnector', () {
    late MockGraphQLClient mockClient;
    late DynamicObjectConnector connector;

    setUp(() {
      mockClient = MockGraphQLClient();
      connector = DynamicObjectConnector(client: mockClient);
    });

    test('getRecords retries without relations on PERMISSION_DENIED', () async {
      final restrictedMetadata = ObjectMetadata(
        id: 'obj-opp',
        nameSingular: 'opportunity',
        namePlural: 'opportunities',
        fields: [
          FieldMetadata(id: 'f1', name: 'name', type: 'TEXT'),
          FieldMetadata(id: 'f2', name: 'secretRelation', type: 'RELATION'),
        ],
      );

      var callCount = 0;
      when(mockClient.query(any)).thenAnswer((invocation) async {
        callCount++;
        final options = invocation.positionalArguments.first as QueryOptions;
        final doc = printNode(options.document);

        if (callCount == 1) {
          expect(doc, contains('secretRelation'));
          return QueryResult(
            options: options,
            source: QueryResultSource.network,
            exception: OperationException(
              graphqlErrors: const [
                GraphQLError(
                  message:
                      'Entity performing the request does not have permission',
                  extensions: {
                    'subCode': 'PERMISSION_DENIED',
                    'code': 'FORBIDDEN',
                  },
                ),
              ],
            ),
          );
        }

        expect(doc, isNot(contains('secretRelation')));
        return QueryResult(
          options: options,
          source: QueryResultSource.network,
          data: {
            'opportunities': {
              'edges': [
                {
                  'node': {'id': 'opp-1', 'name': 'Big Deal'},
                },
              ],
              'pageInfo': {'hasNextPage': false, 'endCursor': null},
            },
          },
        );
      });

      final result = await connector.getRecords(restrictedMetadata);
      expect(callCount, 2);
      expect(result.records.length, 1);
      expect(result.records.first.id, 'opp-1');
    });

    test('getRecordById retries without relations on FORBIDDEN', () async {
      final restrictedMetadata = ObjectMetadata(
        id: 'obj-opp',
        nameSingular: 'opportunity',
        namePlural: 'opportunities',
        fields: [
          FieldMetadata(id: 'f1', name: 'name', type: 'TEXT'),
          FieldMetadata(id: 'f2', name: 'secretRelation', type: 'RELATION'),
        ],
      );

      var callCount = 0;
      when(mockClient.query(any)).thenAnswer((invocation) async {
        callCount++;
        final options = invocation.positionalArguments.first as QueryOptions;
        final doc = printNode(options.document);

        if (callCount == 1) {
          expect(doc, contains('secretRelation'));
          return QueryResult(
            options: options,
            source: QueryResultSource.network,
            exception: OperationException(
              graphqlErrors: const [
                GraphQLError(
                  message: 'Forbidden',
                  extensions: {'code': 'FORBIDDEN'},
                ),
              ],
            ),
          );
        }

        expect(doc, isNot(contains('secretRelation')));
        return QueryResult(
          options: options,
          source: QueryResultSource.network,
          data: {
            'opportunities': {
              'edges': [
                {
                  'node': {'id': 'opp-1', 'name': 'Big Deal'},
                },
              ],
            },
          },
        );
      });

      final record = await connector.getRecordById(restrictedMetadata, 'opp-1');
      expect(callCount, 2);
      expect(record.id, 'opp-1');
    });
  });
}
