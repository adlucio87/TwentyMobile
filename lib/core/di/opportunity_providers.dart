import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/domain/models/note.dart';
import 'package:pocketcrm/domain/models/opportunity.dart';

class OpportunitiesNotifier extends AsyncNotifier<List<Opportunity>> {
  String? _endCursor;
  bool _hasNextPage = false;
  bool _isLoadingMore = false;
  String? _currentSearch;

  bool get hasNextPage => _hasNextPage;
  bool get isLoadingMore => _isLoadingMore;

  @override
  FutureOr<List<Opportunity>> build() async {
    _endCursor = null;
    _hasNextPage = false;
    _currentSearch = null;
    final repo = await ref.watch(crmRepositoryProvider.future);
    final res = await repo.getOpportunities();
    _endCursor = res.endCursor;
    _hasNextPage = res.hasNextPage;
    return res.opportunities;
  }

  Future<void> search(String query) async {
    _endCursor = null;
    _hasNextPage = false;
    _currentSearch = query.trim().isEmpty ? null : query.trim();
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = await ref.read(crmRepositoryProvider.future);
      final res = await repo.getOpportunities(search: _currentSearch);
      _endCursor = res.endCursor;
      _hasNextPage = res.hasNextPage;
      return res.opportunities;
    });
  }

  Future<void> loadMore() async {
    if (_isLoadingMore || !_hasNextPage || _endCursor == null) return;
    final current = state.value;
    if (current == null) return;

    _isLoadingMore = true;
    try {
      final repo = await ref.read(crmRepositoryProvider.future);
      final res = await repo.getOpportunities(
        search: _currentSearch,
        after: _endCursor,
      );
      _endCursor = res.endCursor;
      _hasNextPage = res.hasNextPage;
      state = AsyncValue.data([...current, ...res.opportunities]);
    } finally {
      _isLoadingMore = false;
    }
  }

  Future<Opportunity> addOpportunity({
    required String name,
    int? amountMicros,
    String currencyCode = 'EUR',
    String stage = 'NEW',
    DateTime? closeDate,
    String? companyId,
    String? pointOfContactId,
  }) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final created = await repo.createOpportunity(
      name: name,
      amountMicros: amountMicros,
      currencyCode: currencyCode,
      stage: stage,
      closeDate: closeDate,
      companyId: companyId,
      pointOfContactId: pointOfContactId,
    );

    final current = state.value;
    if (current != null) {
      state = AsyncValue.data([created, ...current]);
    } else {
      ref.invalidateSelf();
    }
    if (companyId != null) {
      ref.invalidate(companyOpportunitiesProvider(companyId));
    }
    if (pointOfContactId != null) {
      ref.invalidate(contactOpportunitiesProvider(pointOfContactId));
    }
    return created;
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
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final current = state.value;
    List<Opportunity>? rollback;
    if (current != null && stage != null) {
      rollback = List<Opportunity>.from(current);
      state = AsyncValue.data(
        current
            .map((o) => o.id == id ? o.copyWith(stage: stage) : o)
            .toList(),
      );
    }

    try {
      final repo = await ref.read(crmRepositoryProvider.future);
      final updated = await repo.updateOpportunity(
        id,
        name: name,
        amountMicros: amountMicros,
        currencyCode: currencyCode,
        stage: stage,
        closeDate: closeDate,
        clearCloseDate: clearCloseDate,
        companyId: companyId,
        clearCompany: clearCompany,
        pointOfContactId: pointOfContactId,
        clearPointOfContact: clearPointOfContact,
      );

      final latest = state.value;
      if (latest != null) {
        final idx = latest.indexWhere((o) => o.id == id);
        if (idx != -1) {
          final next = [...latest];
          next[idx] = updated;
          state = AsyncValue.data(next);
        }
      }
      ref.invalidate(opportunityDetailProvider(id));
      return updated;
    } catch (e) {
      if (rollback != null) {
        state = AsyncValue.data(rollback);
      }
      rethrow;
    }
  }

  Future<void> deleteOpportunity(String id) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final current = state.value;
    List<Opportunity>? rollback;
    if (current != null) {
      rollback = List<Opportunity>.from(current);
      state = AsyncValue.data(current.where((o) => o.id != id).toList());
    }

    try {
      final repo = await ref.read(crmRepositoryProvider.future);
      await repo.deleteOpportunity(id);
      ref.invalidate(opportunityDetailProvider(id));
    } catch (e) {
      if (rollback != null) {
        state = AsyncValue.data(rollback);
      } else {
        ref.invalidateSelf();
      }
      rethrow;
    }
  }
}

final opportunitiesProvider =
    AsyncNotifierProvider<OpportunitiesNotifier, List<Opportunity>>(
  OpportunitiesNotifier.new,
);

/// Ordered pipeline stages derived from canonical Twenty stages + any custom
/// stage values encountered in workspace records.
final opportunityStagesProvider = Provider<List<String>>((ref) {
  final deals = ref.watch(opportunitiesProvider).valueOrNull ?? const [];
  final stages = <String>[...Opportunity.defaultStages];
  for (final d in deals) {
    if (d.stage.isNotEmpty && !stages.contains(d.stage)) {
      stages.add(d.stage);
    }
  }
  return stages;
});

final opportunityDetailProvider =
    FutureProvider.family<Opportunity, String>((ref, id) async {
  final repo = await ref.watch(crmRepositoryProvider.future);
  return repo.getOpportunityById(id);
});

final companyOpportunitiesProvider =
    FutureProvider.family<List<Opportunity>, String>((ref, companyId) async {
  final repo = await ref.watch(crmRepositoryProvider.future);
  final res = await repo.getOpportunities(companyId: companyId);
  return res.opportunities;
});

final contactOpportunitiesProvider =
    FutureProvider.family<List<Opportunity>, String>((ref, contactId) async {
  final repo = await ref.watch(crmRepositoryProvider.future);
  final res = await repo.getOpportunities(pointOfContactId: contactId);
  return res.opportunities;
});

class OpportunityNotesNotifier
    extends FamilyAsyncNotifier<List<Note>, String> {
  @override
  FutureOr<List<Note>> build(String arg) async {
    final repo = await ref.watch(crmRepositoryProvider.future);
    return repo.getNotesByOpportunity(arg);
  }

  Future<Note> addNote(String body, {DateTime? dueAt}) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final note = await repo.createNote(
      opportunityId: arg,
      body: body,
      dueAt: dueAt,
    );
    final current = state.value;
    if (current != null) {
      state = AsyncValue.data([note, ...current]);
    } else {
      ref.invalidateSelf();
    }
    return note;
  }

  Future<Note> updateNote(String noteId, String body, {DateTime? dueAt}) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final updated = await repo.updateNote(noteId, body: body, dueAt: dueAt);
    final current = state.value;
    if (current != null) {
      final idx = current.indexWhere((n) => n.id == noteId);
      if (idx != -1) {
        final next = [...current];
        next[idx] = updated;
        state = AsyncValue.data(next);
      }
    }
    return updated;
  }
}

final opportunityNotesProvider = AsyncNotifierProvider.family<
    OpportunityNotesNotifier, List<Note>, String>(
  OpportunityNotesNotifier.new,
);
