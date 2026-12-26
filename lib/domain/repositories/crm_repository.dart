import 'package:pocketcrm/domain/models/company.dart';
import 'package:pocketcrm/domain/models/contact.dart';
import 'package:pocketcrm/domain/models/note.dart';
import 'package:pocketcrm/domain/models/opportunity.dart';
import 'package:pocketcrm/domain/models/task.dart';
import 'package:pocketcrm/domain/models/workflow.dart';
import 'package:pocketcrm/domain/models/workflow_run.dart';
import 'package:pocketcrm/domain/models/workspace_member.dart';

abstract class CRMRepository {
  // Auth
  Future<String> getCurrentUserName();

  // Contacts
  Future<({List<Contact> contacts, String? endCursor, bool hasNextPage})> getContacts({
    String? search,
    int pageSize = 20,
    String? after,
  });
  Future<List<Contact>> getContactsByCompany(String companyId);
  Future<List<Contact>> getContactsByTask(String taskId);
  Future<Contact> getContactById(String id);
  Future<Contact> createContact({
    required String firstName,
    required String lastName,
    String? email,
    String? phone,
  });
  Future<Contact> updateContact(
    String id, {
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    String? companyId,
    bool clearCompany = false,
    Map<String, dynamic>? customFields,
  });
  Future<void> deleteContact(String id);

  // Companies
  Future<({List<Company> companies, String? endCursor, bool hasNextPage})> getCompanies({
    String? search,
    int pageSize = 20,
    String? after,
  });
  Future<Company> getCompanyById(String id);
  Future<Company> createCompany({required String name, String? domainName});
  Future<Company> updateCompany(String id, {String? name, String? domainName, Map<String, dynamic>? customFields});
  Future<List<WorkspaceMember>> getWorkspaceMembers();
  Future<void> deleteCompany(String id);

  // Notes
  Future<List<Note>> getNotesByContact(String contactId);
  Future<List<Note>> getNotesByCompany(String companyId);
  Future<List<Note>> getNotesByOpportunity(String opportunityId);
  Future<Note> createNote({
    String contactId = '',
    String? companyId,
    String? opportunityId,
    required String body,
    DateTime? dueAt,
  });
  Future<Note> updateNote(String id, {required String body, DateTime? dueAt});
  Future<void> deleteNote(String id);


  // Tasks
  Future<List<Task>> getTasks({bool? completed, bool onlyMine = true});
  Future<List<Task>> getOverdueTasks();
  Future<List<Task>> getTodayTasks();
  Future<List<Task>> getTomorrowTasks();
  Future<Task> createTask({
    required String title,
    String? body,
    DateTime? dueAt,
    String? contactId,
    String? companyId,
    String? opportunityId,
    String? assigneeId,
  });
  Future<Task> updateTask(String id, {
    String? title,
    String? body,
    DateTime? dueAt,
    bool clearDueDate = false,
    bool? completed,
    String? assigneeId,
  });
  Future<void> deleteTask(String id);

  // Today screen queries
  Future<List<Contact>> getRecentContacts({int limit = 5});

  // Opportunities
  Future<({List<Opportunity> opportunities, String? endCursor, bool hasNextPage})>
      getOpportunities({
    String? search,
    String? companyId,
    String? pointOfContactId,
    int pageSize = 50,
    String? after,
  });
  Future<Opportunity> getOpportunityById(String id);
  Future<Opportunity> createOpportunity({
    required String name,
    int? amountMicros,
    String currencyCode = 'EUR',
    String stage = 'NEW',
    DateTime? closeDate,
    String? companyId,
    String? pointOfContactId,
  });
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
  });
  Future<void> deleteOpportunity(String id);

  // Workflows
  Future<List<Workflow>> getManualWorkflows({required String objectType});
  Future<({bool success, String? workflowRunId, String? error})> triggerWorkflow({
    required String workflowId,
    required String recordId,
    Map<String, dynamic>? payload,
  });
  Future<List<WorkflowRun>> getWorkflowRuns();
}
