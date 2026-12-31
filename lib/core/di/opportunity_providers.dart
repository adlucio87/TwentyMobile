import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:pocketcrm/core/di/metadata_provider.dart';
import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/domain/models/note.dart';
import 'package:pocketcrm/domain/models/opportunity.dart';
import 'package:pocketcrm/domain/models/opportunity_stage.dart';

class OpportunitiesNotifier extends AsyncNotifier<List<Opportunity>> {
  String? _endCursor;
  bool _hasNextPage = false;
  bool _isLoadingMore = false;
  bool _isLoadingAll = false;
  String? _currentSearch;

  /// Bumped whenever the list restarts from page one, so that a page requested
  /// for the previous list is dropped instead of appended to the new one.
  int _generation = 0;

  /// The pipeline loads pages up to this many deals, to stay within the API
  /// rate limit on very large workspaces.
  static const int maxPipelineDeals = 1000;

  bool get hasNextPage => _hasNextPage;
  bool get isLoadingMore => _isLoadingMore;

  @override
  FutureOr<List<Opportunity>> build() async {
    _restart(null);
    final repo = await ref.watch(crmRepositoryProvider.future);
    final res = await repo.getOpportunities();
    _endCursor = res.endCursor;
    _hasNextPage = res.hasNextPage;
    return res.opportunities;
  }

  void _restart(String? search) {
    _generation++;
    _endCursor = null;
    _hasNextPage = false;
    _isLoadingMore = false;
    _isLoadingAll = false;
    _currentSearch = search;
  }

  Future<void> search(String query) async {
    _restart(query.trim().isEmpty ? null : query.trim());
    final generation = _generation;
    state = const AsyncValue.loading();
    final result = await AsyncValue.guard(() async {
      final repo = await ref.read(crmRepositoryProvider.future);
      final res = await repo.getOpportunities(search: _currentSearch);
      if (generation == _generation) {
        _endCursor = res.endCursor;
        _hasNextPage = res.hasNextPage;
      }
      return res.opportunities;
    });
    if (generation == _generation) state = result;
  }

  Future<void> loadMore() async {
    if (_isLoadingMore || !_hasNextPage || _endCursor == null) return;
    if (state.valueOrNull == null) return;

    final generation = _generation;
    _isLoadingMore = true;
    try {
      final repo = await ref.read(crmRepositoryProvider.future);
      final res = await repo.getOpportunities(
        search: _currentSearch,
        after: _endCursor,
      );
      if (generation != _generation) return;
      // A server that keeps returning the same cursor would never finish.
      _hasNextPage = res.hasNextPage && res.endCursor != _endCursor;
      _endCursor = res.endCursor;

      // Read again: the list may have been edited while the page was loading.
      final latest = state.valueOrNull ?? const <Opportunity>[];
      final known = latest.map((o) => o.id).toSet();
      state = AsyncValue.data([
        ...latest,
        ...res.opportunities.where((o) => known.add(o.id)),
      ]);
    } finally {
      if (generation == _generation) _isLoadingMore = false;
    }
  }

  /// Loads the remaining pages, so that the pipeline counts and totals cover
  /// every deal and not just the first page.
  Future<void> loadAll() async {
    if (_isLoadingAll) return;
    final generation = _generation;
    _isLoadingAll = true;
    try {
      while (generation == _generation &&
          _hasNextPage &&
          _endCursor != null &&
          !_isLoadingMore &&
          (state.valueOrNull?.length ?? maxPipelineDeals) < maxPipelineDeals) {
        await loadMore();
      }
    } catch (e) {
      // The deals loaded so far stay visible, with counts marked as partial.
      debugPrint('Loading all opportunities stopped: $e');
    } finally {
      if (generation == _generation) _isLoadingAll = false;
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
    final original = current?.where((o) => o.id == id).firstOrNull;
    if (current != null && stage != null) {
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
      // Restore only this deal: more pages may have been loaded meanwhile.
      final latest = state.valueOrNull;
      if (latest != null && original != null && stage != null) {
        state = AsyncValue.data(
          latest.map((o) => o.id == id ? original : o).toList(),
        );
      }
      rethrow;
    }
  }

  Future<void> deleteOpportunity(String id) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final current = state.value;
    final index = current?.indexWhere((o) => o.id == id) ?? -1;
    final removed = index >= 0 ? current![index] : null;
    if (current != null) {
      state = AsyncValue.data(current.where((o) => o.id != id).toList());
    }

    try {
      final repo = await ref.read(crmRepositoryProvider.future);
      await repo.deleteOpportunity(id);
      ref.invalidate(opportunityDetailProvider(id));
    } catch (e) {
      final latest = state.valueOrNull;
      if (latest == null) {
        ref.invalidateSelf();
      } else if (removed != null && !latest.any((o) => o.id == id)) {
        state = AsyncValue.data(
          [...latest]..insert(index.clamp(0, latest.length), removed),
        );
      }
      rethrow;
    }
  }
}

final opportunitiesProvider =
    AsyncNotifierProvider<OpportunitiesNotifier, List<Opportunity>>(
  OpportunitiesNotifier.new,
);

/// Stages configured in Twenty for the `opportunity.stage` field.
final opportunityStageCatalogProvider = Provider<OpportunityStageCatalog>((ref) {
  final objects = ref.watch(workspaceMetadataProvider).valueOrNull ?? const [];
  final stageField = objects
      .where((o) => o.nameSingular == 'opportunity')
      .firstOrNull
      ?.fields
      .where((f) => f.name == 'stage')
      .firstOrNull;
  return OpportunityStageCatalog.fromOptions(stageField?.options ?? const []);
});

/// Pipeline columns for the loaded deals, in the order configured in Twenty.
final opportunityStagesProvider = Provider<List<OpportunityStage>>((ref) {
  final deals = ref.watch(opportunitiesProvider).valueOrNull ?? const [];
  return ref
      .watch(opportunityStageCatalogProvider)
      .columns(deals.map((d) => d.stage));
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
