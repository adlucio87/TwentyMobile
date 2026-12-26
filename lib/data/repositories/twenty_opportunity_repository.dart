import 'package:gql/language.dart' show parseString;
import 'package:graphql_flutter/graphql_flutter.dart';
import 'package:pocketcrm/data/connectors/base_graphql_connector.dart';
import 'package:pocketcrm/domain/models/opportunity.dart';

const String getOpportunitiesQuery = r'''
  query GetOpportunities($filter: OpportunityFilterInput, $first: Int, $after: String) {
    opportunities(
      filter: $filter
      first: $first
      after: $after
      orderBy: { createdAt: DescNullsLast }
    ) {
      edges {
        node {
          id
          name
          amount { amountMicros currencyCode }
          stage
          closeDate
          companyId
          company { id name }
          pointOfContactId
          pointOfContact { id name { firstName lastName } }
          createdAt
        }
      }
      pageInfo { hasNextPage endCursor }
    }
  }
''';

const String getOpportunityByIdQuery = r'''
  query GetOpportunityById($id: UUID!) {
    opportunities(filter: { id: { eq: $id } }) {
      edges {
        node {
          id
          name
          amount { amountMicros currencyCode }
          stage
          closeDate
          companyId
          company { id name }
          pointOfContactId
          pointOfContact { id name { firstName lastName } }
          createdAt
        }
      }
    }
  }
''';

const String createOpportunityMutation = r'''
  mutation CreateOpportunity($input: OpportunityCreateInput!) {
    createOpportunity(data: $input) {
      id
      name
      amount { amountMicros currencyCode }
      stage
      closeDate
      companyId
      company { id name }
      pointOfContactId
      pointOfContact { id name { firstName lastName } }
      createdAt
    }
  }
''';

const String updateOpportunityMutation = r'''
  mutation UpdateOpportunity($id: UUID!, $input: OpportunityUpdateInput!) {
    updateOpportunity(id: $id, data: $input) {
      id
      name
      amount { amountMicros currencyCode }
      stage
      closeDate
      companyId
      company { id name }
      pointOfContactId
      pointOfContact { id name { firstName lastName } }
      createdAt
    }
  }
''';

const String deleteOpportunityMutation = r'''
  mutation DeleteOpportunity($id: UUID!) {
    deleteOpportunity(id: $id) { id }
  }
''';

class TwentyOpportunityRepository {
  final BaseGraphQLConnector _base;

  TwentyOpportunityRepository(this._base);

  Future<({List<Opportunity> opportunities, String? endCursor, bool hasNextPage})>
      getOpportunities({
    String? search,
    String? companyId,
    String? pointOfContactId,
    int pageSize = 50,
    String? after,
  }) async {
    final conditions = <Map<String, dynamic>>[];
    if (search != null && search.trim().isNotEmpty) {
      conditions.add({
        'name': {'ilike': '%${search.trim()}%'},
      });
    }
    if (companyId != null && companyId.isNotEmpty) {
      conditions.add({
        'companyId': {'eq': companyId},
      });
    }
    if (pointOfContactId != null && pointOfContactId.isNotEmpty) {
      conditions.add({
        'pointOfContactId': {'eq': pointOfContactId},
      });
    }

    Map<String, dynamic>? filter;
    if (conditions.length == 1) {
      filter = conditions.first;
    } else if (conditions.length > 1) {
      filter = {'and': conditions};
    }

    final options = QueryOptions(
      document: parseString(getOpportunitiesQuery),
      variables: {
        'first': pageSize,
        'filter': ?filter,
        'after': ?after,
      },
      fetchPolicy: FetchPolicy.networkOnly,
    );

    final result = await _base.queryWithRefresh(options);
    _base.handleResultException(result);

    final data = result.data?['opportunities'] as Map<String, dynamic>?;
    final edges = data?['edges'] as List? ?? const [];
    final pageInfo = data?['pageInfo'] as Map<String, dynamic>?;

    final list = edges
        .map((e) => Opportunity.fromTwenty(e['node'] as Map<String, dynamic>))
        .toList();

    return (
      opportunities: list,
      endCursor: pageInfo?['endCursor'] as String?,
      hasNextPage: pageInfo?['hasNextPage'] as bool? ?? false,
    );
  }

  Future<Opportunity> getOpportunityById(String id) async {
    final options = QueryOptions(
      document: parseString(getOpportunityByIdQuery),
      variables: {'id': id},
      fetchPolicy: FetchPolicy.networkOnly,
    );

    final result = await _base.queryWithRefresh(options);
    _base.handleResultException(result);

    final edges = result.data?['opportunities']?['edges'] as List?;
    if (edges == null || edges.isEmpty) {
      throw Exception('Opportunity not found');
    }

    return Opportunity.fromTwenty(edges.first['node'] as Map<String, dynamic>);
  }

  Future<Opportunity> createOpportunity({
    required String name,
    int? amountMicros,
    String currencyCode = 'EUR',
    String stage = 'NEW',
    DateTime? closeDate,
    String? companyId,
    String? pointOfContactId,
  }) async {
    final input = <String, dynamic>{
      'name': name,
      'stage': stage,
      if (amountMicros != null)
        'amount': {
          'amountMicros': amountMicros,
          'currencyCode': currencyCode,
        },
      if (closeDate != null)
        'closeDate': "${closeDate.toUtc().toIso8601String().split('.')[0]}Z",
      if (companyId != null && companyId.isNotEmpty) 'companyId': companyId,
      if (pointOfContactId != null && pointOfContactId.isNotEmpty)
        'pointOfContactId': pointOfContactId,
    };

    final options = MutationOptions(
      document: parseString(createOpportunityMutation),
      variables: {'input': input},
    );

    final result = await _base.mutateWithRefresh(options);
    _base.handleResultException(result);

    return Opportunity.fromTwenty(
      result.data?['createOpportunity'] as Map<String, dynamic>,
    );
  }

  Future<Opportunity> updateOpportunity(
    String id, {
    String? name,
    int? amountMicros,
    String? currencyCode,
    String? stage,
    DateTime? closeDate,
    bool clearCloseDate = false,
    String? companyId,
    bool clearCompany = false,
    String? pointOfContactId,
    bool clearPointOfContact = false,
  }) async {
    final input = <String, dynamic>{};
    if (name != null) input['name'] = name;
    if (stage != null) input['stage'] = stage;
    if (amountMicros != null) {
      input['amount'] = {
        'amountMicros': amountMicros,
        'currencyCode': currencyCode ?? 'EUR',
      };
    }
    if (clearCloseDate) {
      input['closeDate'] = null;
    } else if (closeDate != null) {
      input['closeDate'] =
          "${closeDate.toUtc().toIso8601String().split('.')[0]}Z";
    }
    if (clearCompany) {
      input['companyId'] = null;
    } else if (companyId != null) {
      input['companyId'] = companyId;
    }
    if (clearPointOfContact) {
      input['pointOfContactId'] = null;
    } else if (pointOfContactId != null) {
      input['pointOfContactId'] = pointOfContactId;
    }

    final options = MutationOptions(
      document: parseString(updateOpportunityMutation),
      variables: {'id': id, 'input': input},
    );

    final result = await _base.mutateWithRefresh(options);
    _base.handleResultException(result);

    return Opportunity.fromTwenty(
      result.data?['updateOpportunity'] as Map<String, dynamic>,
    );
  }

  Future<void> deleteOpportunity(String id) async {
    final options = MutationOptions(
      document: parseString(deleteOpportunityMutation),
      variables: {'id': id},
    );

    final result = await _base.mutateWithRefresh(options);
    _base.handleResultException(result);
  }
}
