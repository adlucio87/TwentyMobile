import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:pocketcrm/core/di/metadata_provider.dart';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:pocketcrm/core/utils/storage_service.dart';
import 'package:pocketcrm/data/connectors/base_graphql_connector.dart';
import 'package:graphql_flutter/graphql_flutter.dart';
import 'package:pocketcrm/core/network/custom_http_client.dart';
import 'package:pocketcrm/data/connectors/twenty_connector.dart';
import 'package:pocketcrm/domain/models/company.dart';
import 'package:pocketcrm/domain/models/contact.dart';
import 'package:pocketcrm/domain/models/note.dart';
import 'package:pocketcrm/domain/models/task.dart';
import 'package:pocketcrm/domain/models/workflow.dart';
import 'package:pocketcrm/domain/models/workflow_run.dart';
import 'package:pocketcrm/domain/models/workspace_member.dart';
import 'package:pocketcrm/core/auth/auth_service.dart';
import 'package:pocketcrm/core/auth/captcha_service.dart';
import 'package:pocketcrm/core/auth/oauth_pkce_service.dart';
import 'package:pocketcrm/domain/repositories/crm_repository.dart';
import 'package:pocketcrm/domain/services/ios_contacts_provider_service.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:pocketcrm/core/notifications/notification_service.dart';

part 'providers.g.dart';

@Riverpod(keepAlive: true)
Box<String> hiveStorageBox(HiveStorageBoxRef ref) {
  throw UnimplementedError(); // Overridden in main.dart
}

@Riverpod(keepAlive: true)
StorageService storageService(StorageServiceRef ref) {
  final secure = StorageService.createSecureStorage();
  final box = ref.watch(hiveStorageBoxProvider);
  return StorageService(secure, box);
}

@Riverpod(keepAlive: true)
AuthService authService(AuthServiceRef ref) {
  final storage = ref.watch(storageServiceProvider);
  return AuthService(storage);
}

@Riverpod(keepAlive: true)
CaptchaService captchaService(CaptchaServiceRef ref) {
  return CaptchaService();
}

final oauthPkceServiceProvider = Provider<OAuthPkceService>((ref) {
  final storage = ref.watch(storageServiceProvider);
  final auth = ref.watch(authServiceProvider);
  return OAuthPkceService(
    storageService: storage,
    authService: auth,
  );
});

@Riverpod(keepAlive: true)
Future<String> authMethod(AuthMethodRef ref) async {
  final storage = ref.watch(storageServiceProvider);
  return await storage.read(key: 'auth_method') ?? 'api_key';
}

@Riverpod(keepAlive: true)
Future<bool> isDemoMode(IsDemoModeRef ref) async {
  final storage = ref.watch(storageServiceProvider);
  final value = await storage.read(key: 'is_demo_mode');
  return value == 'true';
}

@Riverpod(keepAlive: true)
Future<CRMRepository> crmRepository(CrmRepositoryRef ref) async {
  final storage = ref.watch(storageServiceProvider);

  final instanceUrl = await storage.read(key: 'instance_url');
  if (instanceUrl == null) {
    throw Exception('Instance URL not found');
  }

  // Costruiamo i customFields prelevando i metadata
  Map<String, List<String>> customFieldsMap = {};
  try {
    final metadata = await ref.watch(workspaceMetadataProvider.future);
    const standardPersonFields = {
      'id', 'name', 'emails', 'phones', 'avatarUrl', 'company', 'createdAt', 'updatedAt', 
      'deletedAt', 'createdBy', 'updatedBy', 'intro', 'jobTitle', 'linkedinLink', 
      'xLink', 'position', 'workLocation', 'performanceRating', 'searchVector'
    };
    const standardCompanyFields = {
      'id', 'name', 'domainName', 'createdAt', 'updatedAt', 'deletedAt', 'createdBy', 
      'updatedBy', 'employees', 'revenue', 'industry', 'linkedinLink', 'xLink', 
      'annualRecurringRevenue', 'address', 'accountOwner', 'idealCustomerProfile', 'logoUrl',
      'position', 'searchVector'
    };

    // Whitelist dei tipi scalari sicuri che non richiedono sub-campi
    const scalarTypes = {
      'TEXT', 'NUMBER', 'BOOLEAN', 'DATE', 'DATE_TIME', 'UUID', 'SELECT', 'RATING', 'URL', 'EMAIL', 'PHONE', 'MULTI_SELECT'
    };

    String? getGraphqlField(dynamic f) {
      final t = (f.type as String).toUpperCase();
      if (scalarTypes.contains(t)) {
        return f.name as String;
      }
      if (t == 'CURRENCY') {
        return '${f.name} { amountMicros currencyCode }';
      }
      if (t == 'FILE' || t == 'IMAGE' || t == 'AVATAR') {
        return '${f.name} { id }';
      }
      // Ignoriamo le relazioni (RELATION, etc.) perché richiedono { edges { node { id } } } e appesantiscono la query
      return null;
    }

    final personMetadata = metadata.where((e) => e.nameSingular.toLowerCase() == 'person').firstOrNull;
    if (personMetadata != null) {
      final stdLower = standardPersonFields.map((s) => s.toLowerCase()).toSet();
      customFieldsMap['person'] = personMetadata.fields
          .where((f) => f.isActive && !stdLower.contains(f.name.toLowerCase()) && !f.name.toLowerCase().contains('search') && !f.name.toLowerCase().contains('position'))
          .map((f) => getGraphqlField(f))
          .where((name) => name != null)
          .cast<String>()
          .toList();
    }
    
    final companyMetadata = metadata.where((e) => e.nameSingular.toLowerCase() == 'company').firstOrNull;
    if (companyMetadata != null) {
      final stdCompanyLower = standardCompanyFields.map((s) => s.toLowerCase()).toSet();
      customFieldsMap['company'] = companyMetadata.fields
          .where((f) => f.isActive && !stdCompanyLower.contains(f.name.toLowerCase()) && !f.name.toLowerCase().contains('search') && !f.name.toLowerCase().contains('position'))
          .map((f) => getGraphqlField(f))
          .where((name) => name != null)
          .cast<String>()
          .toList();
    }

    debugPrint('DEBUG CUSTOM FIELDS MAP (PERSON): ${customFieldsMap['person']}');
    debugPrint('DEBUG CUSTOM FIELDS MAP (COMPANY): ${customFieldsMap['company']}');

  } catch (e) {
    debugPrint('Error loading metadata for custom fields: $e');
  }

  final customHttpClient = TimeoutHttpClient(
    timeoutDuration: const Duration(seconds: 30),
  );

  final httpLink = HttpLink(
    '$instanceUrl/graphql',
    httpClient: customHttpClient,
  );

  final authLink = AuthLink(
    getToken: () async {
      final token = await storage.read(key: 'api_token');
      return token != null ? 'Bearer $token' : null;
    },
  );

  final link = authLink.concat(httpLink);

  final client = GraphQLClient(
    link: link,
    cache: GraphQLCache(),
    queryRequestTimeout: const Duration(seconds: 30),
  );
  final authService = ref.read(authServiceProvider);

  return TwentyConnector(
    client: client,
    storageService: storage,
    authService: authService,
    customFields: customFieldsMap,
    onTokenRefreshed: () {
      // Force cache invalidation to ensure fresh token is read.
      // the cache so AuthLink reads the fresh token.
      storage.invalidateCache(keys: [
        'api_token',
        'refresh_token',
        'token_expires_at',
      ]);
    },
  );
}

@Riverpod(keepAlive: true)
Future<List<WorkspaceMember>> workspaceMembers(WorkspaceMembersRef ref) async {
  final repo = await ref.watch(crmRepositoryProvider.future);
  return repo.getWorkspaceMembers();
}

@Riverpod(keepAlive: true)
class Contacts extends _$Contacts {
  String? _endCursor;
  bool _hasNextPage = false;
  bool _isLoadingMore = false;
  String? _currentSearch;

  @override
  FutureOr<List<Contact>> build() async {
    _endCursor = null;
    _hasNextPage = false;
    _currentSearch = null;
    final repo = await ref.watch(crmRepositoryProvider.future);
    final result = await repo.getContacts();
    _endCursor = result.endCursor;
    _hasNextPage = result.hasNextPage;
    return result.contacts;
  }

  Future<void> search(String query) async {
    _endCursor = null;
    _hasNextPage = false;
    _currentSearch = query.isEmpty ? null : query;
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = await ref.read(crmRepositoryProvider.future);
      final result = await repo.getContacts(search: _currentSearch);
      _endCursor = result.endCursor;
      _hasNextPage = result.hasNextPage;
      return result.contacts;
    });
  }

  bool get hasNextPage => _hasNextPage;
  bool get isLoadingMore => _isLoadingMore;

  Future<void> loadMore() async {
    if (_isLoadingMore || !_hasNextPage || _endCursor == null) return;
    final current = state.value;
    if (current == null) return;

    _isLoadingMore = true;
    try {
      final repo = await ref.read(crmRepositoryProvider.future);
      final result = await repo.getContacts(
        search: _currentSearch,
        after: _endCursor,
      );
      _endCursor = result.endCursor;
      _hasNextPage = result.hasNextPage;
      final merged = [...current, ...result.contacts];
      state = AsyncValue.data(merged);
    } finally {
      _isLoadingMore = false;
    }
  }

  Future<List<Contact>> fetchAllContactsForIosProvider() async {
    final repo = await ref.read(crmRepositoryProvider.future);
    final all = <Contact>[];
    String? after;
    var hasNext = true;
    while (hasNext) {
      final result = await repo.getContacts(pageSize: 100, after: after);
      all.addAll(result.contacts);
      after = result.endCursor;
      hasNext = result.hasNextPage && after != null;
    }
    return all;
  }

  void _upsertIosContact(Contact contact) {
    unawaited(IosContactsProviderService.instance.upsertIfEnabled(contact));
  }

  void _deleteIosContact(String id) {
    unawaited(IosContactsProviderService.instance.deleteIfEnabled(id));
  }

  Future<Contact> addContact({
    required String firstName,
    required String lastName,
    String? email,
    String? phone,
  }) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final newContact = await repo.createContact(
      firstName: firstName,
      lastName: lastName,
      email: email,
      phone: phone,
    );

    // Aggiorniamo ottimisticamente lo stato inserendo il nuovo contatto in cima
    // alla lista attuale. In questo modo l'UI si aggiorna all'istante!
    final currentState = state.value;
    if (currentState != null) {
      final updated = [newContact, ...currentState];
      state = AsyncValue.data(updated);
      _upsertIosContact(newContact);
    } else {
      // Se era vuoto o in errore, forziamo il reload dal backend
      ref.invalidateSelf();
    }

    return newContact;
  }

  Future<Contact> updateContact(
    String id, {
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    String? companyId,
    bool clearCompany = false,
    Map<String, dynamic>? customFields,
  }) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final updatedContact = await repo.updateContact(
      id,
      firstName: firstName,
      lastName: lastName,
      email: email,
      phone: phone,
      companyId: companyId,
      clearCompany: clearCompany,
      customFields: customFields,
    );

    // Optimistic update: replace the old contact with the updated one
    final currentState = state.value;
    if (currentState != null) {
      final index = currentState.indexWhere((c) => c.id == id);
      if (index != -1) {
        final newList = [...currentState];
        // We preserve some fields like avatarUrl and company that the update
        // mutation might not return fully, by merging with the old contact.
        // Wait, updatePerson returns the updated fields. Let's merge.
        final oldContact = newList[index];
        newList[index] = oldContact.copyWith(
          firstName: updatedContact.firstName.isNotEmpty
              ? updatedContact.firstName
              : oldContact.firstName,
          lastName: updatedContact.lastName.isNotEmpty
              ? updatedContact.lastName
              : oldContact.lastName,
          email: updatedContact.email ?? oldContact.email,
          phone: updatedContact.phone ?? oldContact.phone,
          companyId: clearCompany
              ? null
              : (updatedContact.companyId ?? oldContact.companyId),
          companyName: clearCompany
              ? null
              : (updatedContact.companyName ?? oldContact.companyName),
        );
        state = AsyncValue.data(newList);
        _upsertIosContact(newList[index]);
      }
    }

    // Also invalidate the contactDetailProvider for this specific contact
    // so the detail screen gets the fresh data next time it's accessed or currently viewed.
    ref.invalidate(contactDetailProvider(id));

    return updatedContact;
  }

  Future<void> deleteContact(String id) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final currentState = state.value;
    List<Contact>? previousState;

    // Optimistic update
    if (currentState != null) {
      previousState = List.from(currentState);
      final newList = currentState.where((c) => c.id != id).toList();
      state = AsyncValue.data(newList);
      _deleteIosContact(id);
    }

    try {
      final repo = await ref.read(crmRepositoryProvider.future);
      await repo.deleteContact(id);

      // Invalidate related providers or detail providers
      ref.invalidate(contactDetailProvider(id));
    } catch (e) {
      // Revert optimistic update on error
      if (previousState != null) {
        state = AsyncValue.data(previousState);
        for (final contact in previousState) {
          if (contact.id == id) {
            _upsertIosContact(contact);
            break;
          }
        }
      } else {
        ref.invalidateSelf();
      }
      rethrow;
    }
  }
}

@riverpod
class ContactDetail extends _$ContactDetail {
  @override
  FutureOr<Contact> build(String id) async {
    final repo = await ref.watch(crmRepositoryProvider.future);
    return repo.getContactById(id);
  }
}

@riverpod
class ContactNotes extends _$ContactNotes {
  @override
  FutureOr<List<Note>> build(String id) async {
    final repo = await ref.watch(crmRepositoryProvider.future);
    return repo.getNotesByContact(id);
  }

  Future<Note> updateNote(String noteId, String body, {DateTime? dueAt}) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final updatedNote = await repo.updateNote(noteId, body: body, dueAt: dueAt);

    final currentState = state.value;
    if (currentState != null) {
      final index = currentState.indexWhere((n) => n.id == noteId);
      if (index != -1) {
        final newList = [...currentState];
        newList[index] = updatedNote;
        state = AsyncValue.data(newList);
      }
    }

    return updatedNote;
  }

  Future<Note> addNote(String contactId, String body, {DateTime? dueAt}) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final newNote = await repo.createNote(
      contactId: contactId,
      body: body,
      dueAt: dueAt,
    );

    final currentState = state.value;
    if (currentState != null) {
      state = AsyncValue.data([newNote, ...currentState]);
    } else {
      ref.invalidateSelf();
    }

    return newNote;
  }

  Future<void> deleteNote(String noteId) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final currentState = state.value;
    List<Note>? previousState;

    if (currentState != null) {
      previousState = List.from(currentState);
      final newList = currentState.where((n) => n.id != noteId).toList();
      state = AsyncValue.data(newList);
    }

    try {
      final repo = await ref.read(crmRepositoryProvider.future);
      await repo.deleteNote(noteId);
    } catch (e) {
      if (previousState != null) {
        state = AsyncValue.data(previousState);
      } else {
        ref.invalidateSelf();
      }
      rethrow;
    }
  }
}

@riverpod
class CompanyDetail extends _$CompanyDetail {
  @override
  FutureOr<Company> build(String id) async {
    final repo = await ref.watch(crmRepositoryProvider.future);
    return repo.getCompanyById(id);
  }
}

@riverpod
class CompanyNotes extends _$CompanyNotes {
  @override
  FutureOr<List<Note>> build(String id) async {
    final repo = await ref.watch(crmRepositoryProvider.future);
    return repo.getNotesByCompany(id);
  }

  Future<Note> updateNote(String noteId, String body, {DateTime? dueAt}) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final updatedNote = await repo.updateNote(noteId, body: body, dueAt: dueAt);

    final currentState = state.value;
    if (currentState != null) {
      final index = currentState.indexWhere((n) => n.id == noteId);
      if (index != -1) {
        final newList = [...currentState];
        newList[index] = updatedNote;
        state = AsyncValue.data(newList);
      }
    }

    return updatedNote;
  }

  Future<Note> addNote(String companyId, String body, {DateTime? dueAt}) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final newNote = await repo.createNote(
      companyId: companyId,
      body: body,
      dueAt: dueAt,
    );

    final currentState = state.value;
    if (currentState != null) {
      state = AsyncValue.data([newNote, ...currentState]);
    } else {
      ref.invalidateSelf();
    }

    return newNote;
  }

  Future<void> deleteNote(String noteId) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final currentState = state.value;
    List<Note>? previousState;

    if (currentState != null) {
      previousState = List.from(currentState);
      final newList = currentState.where((n) => n.id != noteId).toList();
      state = AsyncValue.data(newList);
    }

    try {
      final repo = await ref.read(crmRepositoryProvider.future);
      await repo.deleteNote(noteId);
    } catch (e) {
      if (previousState != null) {
        state = AsyncValue.data(previousState);
      } else {
        ref.invalidateSelf();
      }
      rethrow;
    }
  }
}

@riverpod
class CompanyContacts extends _$CompanyContacts {
  @override
  FutureOr<List<Contact>> build(String id) async {
    final repo = await ref.watch(crmRepositoryProvider.future);
    return repo.getContactsByCompany(id);
  }
}

@riverpod
class TaskContacts extends _$TaskContacts {
  @override
  FutureOr<List<Contact>> build(String id) async {
    final repo = await ref.watch(crmRepositoryProvider.future);
    return repo.getContactsByTask(id);
  }
}

@Riverpod(keepAlive: true)
Future<String> currentUserName(CurrentUserNameRef ref) async {
  final storage = ref.watch(storageServiceProvider);
  final authMethod = await storage.read(key: 'auth_method');
  if (authMethod == 'email' || authMethod == 'sso') {
    final firstName = await storage.read(key: 'user_first_name') ?? '';
    final lastName = await storage.read(key: 'user_last_name') ?? '';
    if (firstName.isEmpty && lastName.isEmpty) return '';
    return '$firstName $lastName'.trim();
  }

  // API key: there is no user behind the key. Show the member picked under Settings → "I am",
  // never the first member of the workspace (that was someone else's name).
  return await storage.read(key: BaseGraphQLConnector.apiKeyMemberNameKey) ?? '';
}

@Riverpod(keepAlive: true)
class Companies extends _$Companies {
  String? _endCursor;
  bool _hasNextPage = false;
  bool _isLoadingMore = false;
  String? _currentSearch;

  @override
  FutureOr<List<Company>> build() async {
    _endCursor = null;
    _hasNextPage = false;
    _currentSearch = null;
    final repo = await ref.watch(crmRepositoryProvider.future);
    final result = await repo.getCompanies();
    _endCursor = result.endCursor;
    _hasNextPage = result.hasNextPage;
    return result.companies;
  }

  Future<void> search(String query) async {
    _endCursor = null;
    _hasNextPage = false;
    _currentSearch = query.isEmpty ? null : query;
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = await ref.read(crmRepositoryProvider.future);
      final result = await repo.getCompanies(search: _currentSearch);
      _endCursor = result.endCursor;
      _hasNextPage = result.hasNextPage;
      return result.companies;
    });
  }

  bool get hasNextPage => _hasNextPage;
  bool get isLoadingMore => _isLoadingMore;

  /// Loads the next page (cursor-based, same as [Contacts.loadMore]).
  Future<void> loadMore() async {
    if (_isLoadingMore || !_hasNextPage || _endCursor == null) return;
    final current = state.value;
    if (current == null) return;

    _isLoadingMore = true;
    try {
      final repo = await ref.read(crmRepositoryProvider.future);
      final result = await repo.getCompanies(
        search: _currentSearch,
        after: _endCursor,
      );
      _endCursor = result.endCursor;
      _hasNextPage = result.hasNextPage;
      state = AsyncValue.data([...current, ...result.companies]);
    } finally {
      _isLoadingMore = false;
    }
  }

  Future<Company> addCompany({required String name, String? domainName}) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final newCompany = await repo.createCompany(
      name: name,
      domainName: domainName,
    );

    final currentState = state.value;
    if (currentState != null) {
      state = AsyncValue.data([newCompany, ...currentState]);
    } else {
      ref.invalidateSelf();
    }

    return newCompany;
  }

  Future<Company> updateCompany(
    String id, {
    String? name,
    String? domainName,
    Map<String, dynamic>? customFields,
  }) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final updatedCompany = await repo.updateCompany(
      id,
      name: name,
      domainName: domainName,
      customFields: customFields,
    );

    final currentState = state.value;
    if (currentState != null) {
      final index = currentState.indexWhere((c) => c.id == id);
      if (index != -1) {
        final newList = [...currentState];
        newList[index] = updatedCompany;
        state = AsyncValue.data(newList);
      }
    }

    ref.invalidate(companyDetailProvider(id));
    return updatedCompany;
  }

  Future<void> deleteCompany(String id) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final currentState = state.value;
    List<Company>? previousState;

    if (currentState != null) {
      previousState = List.from(currentState);
      final newList = currentState.where((c) => c.id != id).toList();
      state = AsyncValue.data(newList);
    }

    try {
      final repo = await ref.read(crmRepositoryProvider.future);
      await repo.deleteCompany(id);

      ref.invalidate(companyDetailProvider(id));
      // Also potentially invalidate related contacts? (if they had this company linked)
    } catch (e) {
      if (previousState != null) {
        state = AsyncValue.data(previousState);
      } else {
        ref.invalidateSelf();
      }
      rethrow;
    }
  }
}

enum TaskStatusFilter { todo, done, all }

enum TaskScopeFilter { mine, all }

enum TaskDueFilter { all, overdue, today, upcoming, noDueDate }

class TaskViewFilterState {
  final TaskStatusFilter status;
  final TaskScopeFilter scope;
  final TaskDueFilter due;
  final String search;

  const TaskViewFilterState({
    this.status = TaskStatusFilter.todo,
    this.scope = TaskScopeFilter.mine,
    this.due = TaskDueFilter.all,
    this.search = '',
  });

  bool get hasActiveFilters =>
      status != TaskStatusFilter.todo ||
      scope != TaskScopeFilter.mine ||
      due != TaskDueFilter.all ||
      search.trim().isNotEmpty;

  TaskViewFilterState copyWith({
    TaskStatusFilter? status,
    TaskScopeFilter? scope,
    TaskDueFilter? due,
    String? search,
  }) {
    return TaskViewFilterState(
      status: status ?? this.status,
      scope: scope ?? this.scope,
      due: due ?? this.due,
      search: search ?? this.search,
    );
  }
}

@riverpod
class TaskViewFilter extends _$TaskViewFilter {
  @override
  TaskViewFilterState build() => const TaskViewFilterState();

  void setStatus(TaskStatusFilter status) =>
      state = state.copyWith(status: status);

  void setScope(TaskScopeFilter scope) => state = state.copyWith(scope: scope);

  void setDue(TaskDueFilter due) => state = state.copyWith(due: due);

  void setSearch(String search) => state = state.copyWith(search: search);

  void reset() => state = const TaskViewFilterState();
}

@riverpod
class Tasks extends _$Tasks {
  @override
  FutureOr<List<Task>> build() async {
    final status = ref.watch(taskViewFilterProvider.select((f) => f.status));
    final scope = ref.watch(taskViewFilterProvider.select((f) => f.scope));
    final repo = await ref.watch(crmRepositoryProvider.future);
    final completed = switch (status) {
      TaskStatusFilter.todo => false,
      TaskStatusFilter.done => true,
      TaskStatusFilter.all => null,
    };
    return repo.getTasks(
      completed: completed,
      onlyMine: scope == TaskScopeFilter.mine,
    );
  }

  Future<Task> addTask(
    String title, {
    DateTime? dueAt,
    String? contactId,
    String? companyId,
    String? opportunityId,
    String? assigneeId,
  }) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final newTask = await repo.createTask(
      title: title,
      dueAt: dueAt,
      contactId: contactId,
      companyId: companyId,
      opportunityId: opportunityId,
      assigneeId: assigneeId,
    );

    // Aggiorniamo ottimisticamente lo stato inserendo il nuovo task in cima
    final currentState = state.value;
    if (currentState != null) {
      state = AsyncValue.data([newTask, ...currentState]);
    } else {
      ref.invalidateSelf();
    }

    await NotificationService().scheduleTaskReminder(newTask);

    return newTask;
  }

  Future<Task> updateTask(
    String id, {
    String? title,
    String? body,
    DateTime? dueAt,
    bool clearDueDate = false,
    bool? completed,
    String? assigneeId,
  }) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final repo = await ref.read(crmRepositoryProvider.future);
    final updatedTask = await repo.updateTask(
      id,
      title: title,
      body: body,
      dueAt: dueAt,
      clearDueDate: clearDueDate,
      completed: completed,
      assigneeId: assigneeId,
    );

    final currentState = state.value;
    if (currentState != null) {
      final index = currentState.indexWhere((t) => t.id == id);
      if (index != -1) {
        final statusFilter = ref.read(taskViewFilterProvider).status;
        final matchesFilter = switch (statusFilter) {
          TaskStatusFilter.all => true,
          TaskStatusFilter.todo => completed != true,
          TaskStatusFilter.done => completed != false,
        };
        if (completed != null && !matchesFilter) {
          // Remove from the active list when status no longer matches the filter.
          final newList = [...currentState];
          newList.removeAt(index);
          state = AsyncValue.data(newList);
        } else {
          final newList = [...currentState];
          newList[index] = updatedTask;
          state = AsyncValue.data(newList);
        }
      }
    }

    if (updatedTask.completed == true) {
      await NotificationService().cancelTaskReminder(updatedTask.id);
    } else {
      await NotificationService().scheduleTaskReminder(updatedTask);
    }

    return updatedTask;
  }

  Future<void> deleteTask(String id) async {
    final isDemo = await ref.read(isDemoModeProvider.future);
    if (isDemo) throw Exception('Demo mode: Modification is not allowed.');

    final currentState = state.value;
    List<Task>? previousState;

    if (currentState != null) {
      previousState = List.from(currentState);
      final newList = currentState.where((t) => t.id != id).toList();
      state = AsyncValue.data(newList);
    }

    try {
      final repo = await ref.read(crmRepositoryProvider.future);
      await repo.deleteTask(id);
      await NotificationService().cancelTaskReminder(id);
    } catch (e) {
      if (previousState != null) {
        state = AsyncValue.data(previousState);
      } else {
        ref.invalidateSelf();
      }
      rethrow;
    }
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Workflow providers
// ──────────────────────────────────────────────────────────────────────────────

@riverpod
class ManualWorkflows extends _$ManualWorkflows {
  @override
  FutureOr<List<Workflow>> build(String objectType) async {
    final repo = await ref.watch(crmRepositoryProvider.future);
    return repo.getManualWorkflows(objectType: objectType);
  }

  /// Force refresh of the workflows list.
  Future<void> refresh() async {
    ref.invalidateSelf();
  }
}

@riverpod
class WorkflowRunsList extends _$WorkflowRunsList {
  @override
  FutureOr<List<WorkflowRun>> build() async {
    final repo = await ref.watch(crmRepositoryProvider.future);
    return repo.getWorkflowRuns();
  }

  /// Force refresh of the workflow runs list.
  Future<void> refresh() async {
    ref.invalidateSelf();
  }
}
