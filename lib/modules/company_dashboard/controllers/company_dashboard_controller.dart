import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../data/models/client_account_model.dart';
import '../../../data/models/client_assignment_model.dart';
import '../../../data/services/api_endpoint.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/section_data.dart';
import '../data/company_dashboard_mock_data.dart';
import '../models/company_dashboard_models.dart';

class CompanyDashboardController extends GetxController {
  final ApiService? _injectedApi;

  CompanyDashboardController({ApiService? apiService})
    : _injectedApi = apiService;

  ApiService get _api => _injectedApi ?? Get.find<ApiService>();

  String get currentCompanyId {
    if (Get.isRegistered<SectionData>()) {
      return SectionData.instance.companyId.trim();
    }
    return '';
  }

  // ─── Tab Navigation ────────────────────────────────────────────────────────
  final Rx<CompanyDashboardTab> currentTab = CompanyDashboardTab.overview.obs;

  void setTab(CompanyDashboardTab tab) {
    currentTab.value = tab;
  }

  // ─── Real Client Collection & State ─────────────────────────────────────────
  final RxList<ClientAccount> clients = <ClientAccount>[].obs;
  final RxBool isLoadingClients = false.obs;
  final RxBool isCreatingClient = false.obs;
  final RxString clientsError = ''.obs;
  final RxString createClientError = ''.obs;
  final RxString clientSearchQuery = ''.obs;

  // ─── Client Assignment State ───────────────────────────────────────────────
  final Rx<ClientCreationOperationState> clientCreationState =
      ClientCreationOperationState.idle.obs;
  final RxBool isAssigningEngineer = false.obs;
  final RxString assignEngineerError = ''.obs;
  final Rxn<ClientAccount> lastCreatedClient = Rxn<ClientAccount>();
  final RxnString lastSelectedEngineerId = RxnString();
  final Rxn<ClientAssignmentModel> lastAssignment =
      Rxn<ClientAssignmentModel>();
  final RxMap<String, ClientAssignmentModel> clientAssignmentsByClientId =
      <String, ClientAssignmentModel>{}.obs;

  Worker? _companyWorker;
  int _clientFetchRevision = 0;
  bool _disposed = false;

  // ─── Reactive Data Collections (Local Mock) ────────────────────────────────
  final Rx<CompanyProfile> profile = Rx<CompanyProfile>(
    CompanyDashboardMockData.getInitialProfile(),
  );
  final RxList<EngineerAccountModel> engineers = <EngineerAccountModel>[].obs;
  final RxList<CompanyProject> projects = <CompanyProject>[].obs;
  final RxList<CompanyAuditReport> reports = <CompanyAuditReport>[].obs;

  // ─── Search & Filter State ────────────────────────────────────────────────
  final RxString engineerSearchQuery = ''.obs;
  final RxString engineerStatusFilter =
      'All'.obs; // 'All', 'Active', 'Inactive'

  final RxString projectSearchQuery = ''.obs;
  final RxString projectStatusFilter =
      'All'.obs; // 'All', 'Active', 'In Review', 'Draft', 'Completed'

  final RxString reportSearchQuery = ''.obs;
  final RxString reportStatusFilter =
      'All'.obs; // 'All', 'Awaiting Review', 'In Review', 'Reviewed'
  final RxString reportAiFilter = 'All'
      .obs; // 'All', 'Review Required', 'Insufficient Info', 'No Issues Found'

  @override
  void onInit() {
    super.onInit();
    _loadInitialData();
    _initCompanyListener();
    unawaited(fetchClients());
    unawaited(fetchEngineers());
  }

  void openEngineersTab() => setTab(CompanyDashboardTab.engineers);

  void _initCompanyListener() {
    if (Get.isRegistered<SectionData>()) {
      _companyWorker?.dispose();
      _companyWorker = ever<dynamic>(SectionData.instance.company, (comp) {
        if (_disposed) return;
        _resetEngineerScope();
        if (comp != null) unawaited(fetchEngineers(force: true));
        if (comp == null) {
          clients.clear();
          clientsError.value = '';
        } else {
          fetchClients(force: true);
        }
      });
    }
  }

  void _loadInitialData() {
    profile.value = CompanyDashboardMockData.getInitialProfile();
    projects.assignAll(CompanyDashboardMockData.getInitialProjects());
    reports.assignAll(CompanyDashboardMockData.getInitialReports());
  }

  /// Restores initial demo mock data without affecting real clients or session
  void resetToDefaults() {
    _loadInitialData();
    if (Get.context != null) {
      Get.snackbar(
        'Demo Data Reset',
        'Initial sample records have been restored.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.white,
        colorText: const Color(0xFF111827),
        margin: const EdgeInsets.all(16),
        borderRadius: 12,
      );
    }
  }

  // ─── Client Actions & Computed Properties ──────────────────────────────────
  int get totalClientsCount => clients.length;

  List<ClientAccount> get filteredClients {
    final query = clientSearchQuery.value.trim().toLowerCase();
    if (query.isEmpty) return clients.toList();

    return clients.where((c) {
      final name = c.name.toLowerCase();
      final email = c.email.toLowerCase();
      final loginId = c.loginId.toLowerCase();
      return name.contains(query) ||
          email.contains(query) ||
          loginId.contains(query);
    }).toList();
  }

  Future<void> fetchClients({bool force = false}) async {
    final companyId = currentCompanyId;
    if (companyId.isEmpty) {
      clientsError.value = 'Company session is unavailable. Please sign in as a company administrator.';
      isLoadingClients.value = false;
      return;
    }

    if (isLoadingClients.value && !force) return;

    isLoadingClients.value = true;
    clientsError.value = '';
    final fetchRevision = ++_clientFetchRevision;

    try {
      final response = await _api.get(
        ApiEndpoint.getClient(companyId: companyId),
      );

      if (_disposed || fetchRevision != _clientFetchRevision) return;
      if (currentCompanyId != companyId) return;

      final dynamic data = response is Map
          ? (response['data'] ?? response)
          : response;

      final List<ClientAccount> fetched = [];
      if (data is List) {
        for (final item in data) {
          if (item is Map) {
            try {
              fetched.add(
                ClientAccount.fromJson(Map<String, dynamic>.from(item)),
              );
            } catch (_) {}
          }
        }
      } else if (data is Map) {
        try {
          fetched.add(ClientAccount.fromJson(Map<String, dynamic>.from(data)));
        } catch (_) {}
      }

      clients.assignAll(fetched);
      clientsError.value = '';
    } catch (error) {
      if (_disposed || fetchRevision != _clientFetchRevision) return;
      if (currentCompanyId != companyId) return;
      clientsError.value = error is ApiException
          ? error.message
          : 'Failed to load company clients. Please try again.';
    } finally {
      if (!_disposed && fetchRevision == _clientFetchRevision) {
        isLoadingClients.value = false;
      }
    }
  }

  Future<bool> createClient({
    required String name,
    required String email,
    required String loginID,
    required String password,
    String? phone,
    String? address,
    String? engineerId,
  }) async {
    if (_disposed || isCreatingClient.value || isAssigningEngineer.value) {
      return false;
    }

    final companyId = currentCompanyId.trim();
    final trimmedName = name.trim();
    final trimmedEmail = email.trim().toLowerCase();
    final trimmedLoginId = loginID.trim();
    final cleanEngineerId = engineerId?.trim();

    createClientError.value = '';
    assignEngineerError.value = '';
    lastCreatedClient.value = null;
    lastSelectedEngineerId.value =
        cleanEngineerId != null && cleanEngineerId.isNotEmpty
        ? cleanEngineerId
        : null;
    lastAssignment.value = null;

    if (companyId.isEmpty) {
      createClientError.value = 'Company session is unavailable. Please sign in as a company administrator.';
      clientCreationState.value =
          ClientCreationOperationState.clientCreationFailed;
      return false;
    }

    if (trimmedName.isEmpty) {
      createClientError.value = 'Client name is required.';
      clientCreationState.value =
          ClientCreationOperationState.clientCreationFailed;
      return false;
    }

    if (trimmedEmail.isEmpty) {
      createClientError.value = 'Email address is required.';
      clientCreationState.value =
          ClientCreationOperationState.clientCreationFailed;
      return false;
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmedEmail)) {
      createClientError.value = 'Please enter a valid email address.';
      clientCreationState.value =
          ClientCreationOperationState.clientCreationFailed;
      return false;
    }

    if (trimmedLoginId.isEmpty) {
      createClientError.value = 'Login ID is required.';
      clientCreationState.value =
          ClientCreationOperationState.clientCreationFailed;
      return false;
    }

    if (password.isEmpty) {
      createClientError.value = 'Password is required.';
      clientCreationState.value =
          ClientCreationOperationState.clientCreationFailed;
      return false;
    }

    if (password.length < 8) {
      createClientError.value = 'Password must contain at least 8 characters.';
      clientCreationState.value =
          ClientCreationOperationState.clientCreationFailed;
      return false;
    }

    // Prepare body for POST /v1/clients (never include engineerId)
    final body = <String, dynamic>{
      'name': trimmedName,
      'email': trimmedEmail,
      'loginId': trimmedLoginId,
      'loginID': trimmedLoginId,
      'password': password,
      'companyId': companyId,
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (address != null && address.trim().isNotEmpty)
        'address': address.trim(),
    };

    isCreatingClient.value = true;
    clientCreationState.value = ClientCreationOperationState.creatingClient;

    ClientAccount? newClient;

    try {
      final response = await _api.post(ApiEndpoint.createClients, body: body);

      if (_disposed || currentCompanyId.trim() != companyId) {
        clientCreationState.value =
            ClientCreationOperationState.clientCreationFailed;
        return false;
      }

      if (response is! Map) {
        throw const ApiException(
          'Invalid server response. Check the clients list before retrying.',
        );
      }

      if (response['success'] != true) {
        final message = response['message'];
        throw ApiException(
          message is String && message.trim().isNotEmpty
              ? message
              : 'The server did not confirm client creation.',
        );
      }

      // Prevent an earlier GET from overwriting this newly created client.
      ++_clientFetchRevision;

      final data = response['data'];
      if (data is! Map) {
        throw const FormatException('The response is missing client details.');
      }

      newClient = ClientAccount.fromJson(Map<String, dynamic>.from(data));
      if (newClient.id.trim().isEmpty) {
        throw const FormatException(
          'The server returned an empty client database ID.',
        );
      }

      final index = clients.indexWhere((client) => client.id == newClient!.id);
      if (index == -1) {
        clients.insert(0, newClient);
      } else {
        clients[index] = newClient;
      }

      lastCreatedClient.value = newClient;
      clientsError.value = '';
      createClientError.value = '';
    } catch (error) {
      if (_disposed || currentCompanyId.trim() != companyId) {
        return false;
      }
      createClientError.value = error is ApiException
          ? error.message
          : (error is FormatException
                ? error.message
                : 'Failed to create client. Please try again.');
      clientCreationState.value =
          ClientCreationOperationState.clientCreationFailed;
      return false;
    } finally {
      if (!_disposed) {
        isCreatingClient.value = false;
      }
    }

    // Client creation succeeded. Check if engineer assignment is requested:
    if (cleanEngineerId == null || cleanEngineerId.isEmpty) {
      clientCreationState.value = ClientCreationOperationState.completed;
      unawaited(fetchClients(force: true));
      return true;
    }

    // Orchestrate engineer assignment using the returned real client database ID
    clientCreationState.value = ClientCreationOperationState.assigningEngineer;
    final assignOk = await assignClientToEngineer(
      clientId: newClient.id,
      engineerId: cleanEngineerId,
    );

    if (assignOk) {
      clientCreationState.value = ClientCreationOperationState.completed;
      unawaited(fetchClients(force: true));
      return true;
    } else {
      clientCreationState.value =
          ClientCreationOperationState.clientCreatedAssignmentFailed;
      unawaited(fetchClients(force: true));
      return false;
    }
  }

  /// Retries engineer assignment for the newly created client without re-creating the client.
  Future<bool> retryAssignmentForCreatedClient() async {
    final client = lastCreatedClient.value;
    final engineerId = lastSelectedEngineerId.value;

    if (client == null || client.id.isEmpty) {
      assignEngineerError.value =
          'Client record is missing. Cannot retry assignment.';
      return false;
    }
    if (engineerId == null || engineerId.isEmpty) {
      assignEngineerError.value = 'No engineer selected for assignment.';
      return false;
    }

    clientCreationState.value = ClientCreationOperationState.assigningEngineer;
    final success = await assignClientToEngineer(
      clientId: client.id,
      engineerId: engineerId,
    );

    if (success) {
      clientCreationState.value = ClientCreationOperationState.completed;
      return true;
    } else {
      clientCreationState.value =
          ClientCreationOperationState.clientCreatedAssignmentFailed;
      return false;
    }
  }

  /// Assigns an existing client to an engineer using POST /v1/assin-client.
  Future<bool> assignClientToEngineer({
    required String clientId,
    required String engineerId,
  }) async {
    if (_disposed || isAssigningEngineer.value) return false;

    final companyId = currentCompanyId.trim();
    final cleanClientId = clientId.trim();
    final cleanEngineerId = engineerId.trim();

    assignEngineerError.value = '';

    if (companyId.isEmpty) {
      assignEngineerError.value = 'Company session is unavailable. Please sign in as a company administrator.';
      return false;
    }

    if (cleanClientId.isEmpty) {
      assignEngineerError.value = 'A valid client ID is required.';
      return false;
    }

    if (cleanEngineerId.isEmpty) {
      assignEngineerError.value = 'Please select an engineer to assign.';
      return false;
    }

    isAssigningEngineer.value = true;

    try {
      final response = await _api.post(
        ApiEndpoint.assignClientToEngineer,
        body: {'clientId': cleanClientId, 'engineerId': cleanEngineerId},
      );

      if (_disposed || currentCompanyId.trim() != companyId) {
        return false;
      }

      if (response is! Map) {
        throw const ApiException(
          'Invalid server response for client assignment.',
        );
      }

      if (response['success'] != true) {
        final message = response['message'];
        throw ApiException(
          message is String && message.trim().isNotEmpty
              ? message
              : 'The server did not confirm the client assignment.',
        );
      }

      final dynamic data = response['data'];
      if (data is! Map) {
        throw const FormatException(
          'The server response is missing assignment details.',
        );
      }

      final assignment = ClientAssignmentModel.fromJson(
        Map<String, dynamic>.from(data),
      );

      // Validate returned assignment IDs match requested IDs
      if (assignment.clientId != cleanClientId ||
          assignment.engineerId != cleanEngineerId) {
        throw const FormatException(
          'Assignment confirmation IDs do not match the requested client or engineer.',
        );
      }

      lastAssignment.value = assignment;
      clientAssignmentsByClientId[cleanClientId] = assignment;
      assignEngineerError.value = '';

      return true;
    } catch (error) {
      if (_disposed || currentCompanyId.trim() != companyId) {
        return false;
      }
      assignEngineerError.value = error is ApiException
          ? error.message
          : (error is FormatException
                ? error.message
                : 'Failed to assign client to engineer. Please try again.');
      return false;
    } finally {
      if (!_disposed) {
        isAssigningEngineer.value = false;
      }
    }
  }

  // ─── Overview Computed Metrics ─────────────────────────────────────────────
  int get totalEngineersCount => engineers.where((eng) => eng.isActive).length;

  int get activeProjectsCount => projects
      .where((p) => p.status == 'Active' || p.status == 'In Review')
      .length;

  int get completedAuditsCount => reports
      .where((r) => r.humanReviewStatus == HumanReviewStatus.reviewed)
      .length;

  int get awaitingReviewCount => reports
      .where((r) => r.humanReviewStatus == HumanReviewStatus.awaitingReview)
      .length;

  List<CompanyAuditReport> get recentReports {
    final list = reports.toList();
    list.sort((a, b) => b.generatedAt.compareTo(a.generatedAt));
    return list.take(4).toList();
  }

  List<CompanyProject> get projectsNeedingAttention {
    return projects
        .where((p) => p.status == 'In Review' || p.status == 'Draft')
        .take(3)
        .toList();
  }

  // ─── Filtered Lists ────────────────────────────────────────────────────────
  List<EngineerAccountModel> get filteredEngineers {
    final query = engineerSearchQuery.value.trim().toLowerCase();
    final status = engineerStatusFilter.value;

    return engineers.where((e) {
      final matchesSearch =
          query.isEmpty ||
          e.name.toLowerCase().contains(query) ||
          e.email.toLowerCase().contains(query) ||
          e.loginId.toLowerCase().contains(query);

      final matchesStatus =
          status == 'All' ||
          (status == 'Active' && e.isActive) ||
          (status == 'Inactive' && !e.isActive);

      return matchesSearch && matchesStatus;
    }).toList();
  }

  List<CompanyProject> get filteredProjects {
    final query = projectSearchQuery.value.trim().toLowerCase();
    final status = projectStatusFilter.value;

    return projects.where((p) {
      final matchesSearch =
          query.isEmpty ||
          p.name.toLowerCase().contains(query) ||
          p.description.toLowerCase().contains(query);

      final matchesStatus = status == 'All' || p.status == status;

      return matchesSearch && matchesStatus;
    }).toList();
  }

  List<CompanyAuditReport> get filteredReports {
    final query = reportSearchQuery.value.trim().toLowerCase();
    final status = reportStatusFilter.value;
    final ai = reportAiFilter.value;

    return reports.where((r) {
      final matchesSearch =
          query.isEmpty ||
          r.title.toLowerCase().contains(query) ||
          r.projectName.toLowerCase().contains(query) ||
          (r.assignedEngineerName ?? '').toLowerCase().contains(query);

      final matchesStatus =
          status == 'All' || r.humanReviewStatus.label == status;
      final matchesAi = ai == 'All' || r.aiOutcome.label == ai;

      return matchesSearch && matchesStatus && matchesAi;
    }).toList();
  }

  // Engineer accounts are backend records, separate from the existing demo data.
  final RxBool isLoadingEngineers = false.obs;
  final RxBool isCreatingEngineer = false.obs;
  final RxBool hasLoadedEngineers = false.obs;
  final RxString engineersError = ''.obs;
  final RxString createEngineerError = ''.obs;
  int _engineerFetchRevision = 0;
  int _engineerScopeRevision = 0;
  String _engineerCompanyId = '';

  void _resetEngineerScope() {
    ++_engineerScopeRevision;
    ++_engineerFetchRevision;
    _engineerCompanyId = currentCompanyId;
    engineers.clear();
    engineersError.value = '';
    createEngineerError.value = '';
    hasLoadedEngineers.value = false;
    isLoadingEngineers.value = false;
    isCreatingEngineer.value = false;
    engineerSearchQuery.value = '';
    engineerStatusFilter.value = 'All';
    clientAssignmentsByClientId.clear();
    assignEngineerError.value = '';
    lastCreatedClient.value = null;
    lastSelectedEngineerId.value = null;
    lastAssignment.value = null;
    clientCreationState.value = ClientCreationOperationState.idle;
  }

  bool _engineerContextIsCurrent(String companyId, int scope) =>
      !_disposed &&
      scope == _engineerScopeRevision &&
      currentCompanyId == companyId;

  String _engineerErrorMessage(Object error, String fallback) {
    if (error is ApiException) {
      return error.statusCode == null
          ? error.message
          : '${error.message} (HTTP ${error.statusCode})';
    }
    if (error is FormatException) return error.message.toString();
    return fallback;
  }

  Map<String, dynamic> _engineerResponse(dynamic response) {
    if (response is! Map) {
      throw const FormatException(
        'The server returned an invalid engineer response.',
      );
    }
    if (response['success'] != true) {
      final message = response['message'];
      throw ApiException(
        message is String && message.trim().isNotEmpty
            ? message
            : 'The server did not confirm the engineer request.',
      );
    }
    return Map<String, dynamic>.from(response);
  }

  Future<void> fetchEngineers({
    bool force = false,
    EngineerAccountModel? keepCreatedEngineer,
  }) async {
    if (_disposed) return;
    final companyId = currentCompanyId;
    if (_engineerCompanyId != companyId) _resetEngineerScope();
    if (companyId.isEmpty) {
      engineersError.value =
          'Sign in as a company administrator to load engineers.';
      return;
    }
    if (isLoadingEngineers.value && !force) return;

    final scope = _engineerScopeRevision;
    final revision = ++_engineerFetchRevision;
    isLoadingEngineers.value = true;
    engineersError.value = '';

    try {
      final response = await _api.get(
        ApiEndpoint.getEngineers(companyId: companyId),
      );
      if (!_engineerContextIsCurrent(companyId, scope) ||
          revision != _engineerFetchRevision) {
        return;
      }

      final envelope = _engineerResponse(response);
      final data = envelope['data'];
      if (data is! List) {
        throw const FormatException(
          'The server response must contain an engineer list in data.',
        );
      }
      final byId = <String, EngineerAccountModel>{};
      for (final item in data) {
        if (item is! Map) {
          throw const FormatException(
            'The engineer list contains an invalid entry.',
          );
        }
        final engineer = EngineerAccountModel.fromJson(
          Map<String, dynamic>.from(item),
        );
        if (engineer.companyId != companyId) {
          throw const FormatException(
            'The server returned an engineer from another company.',
          );
        }
        byId[engineer.id] = engineer;
      }
      final fetched = byId.values.toList();
      if (keepCreatedEngineer != null &&
          keepCreatedEngineer.companyId == companyId &&
          !byId.containsKey(keepCreatedEngineer.id)) {
        // The POST already confirmed this record; retain it if GET is a stale snapshot.
        fetched.insert(0, keepCreatedEngineer);
      }
      engineers.assignAll(fetched);
      hasLoadedEngineers.value = true;
    } catch (error) {
      if (!_engineerContextIsCurrent(companyId, scope) ||
          revision != _engineerFetchRevision) {
        return;
      }
      engineersError.value = _engineerErrorMessage(
        error,
        'Unable to load company engineers. Please try again.',
      );
      // Retain existing rows on errors, including route-not-found responses.
    } finally {
      if (!_disposed &&
          scope == _engineerScopeRevision &&
          revision == _engineerFetchRevision) {
        isLoadingEngineers.value = false;
      }
    }
  }

  Future<bool> createEngineer({
    required String name,
    required String email,
    required String loginId,
    required String password,
    String? phone,
  }) async {
    if (_disposed || isCreatingEngineer.value) return false;
    final companyId = currentCompanyId;
    if (_engineerCompanyId != companyId) _resetEngineerScope();
    final cleanName = name.trim();
    final cleanEmail = email.trim().toLowerCase();
    final cleanLoginId = loginId.trim();
    final cleanPhone = phone?.trim();

    String? validation;
    if (companyId.isEmpty) {
      validation =
          'Sign in as a company administrator before creating an engineer.';
    } else if (cleanName.isEmpty) {
      validation = 'Engineer name is required.';
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(cleanEmail)) {
      validation = 'Enter a valid email address.';
    } else if (cleanLoginId.isEmpty) {
      validation = 'Login ID is required.';
    } else if (password.isEmpty) {
      validation = 'Password is required.';
    }
    if (validation != null) {
      createEngineerError.value = validation;
      return false;
    }

    final scope = _engineerScopeRevision;
    isCreatingEngineer.value = true;
    createEngineerError.value = '';
    bool creationConfirmed = false;

    try {
      final response = await _api.post(
        ApiEndpoint.createEngineers,
        body: <String, dynamic>{
          'name': cleanName,
          'email': cleanEmail,
          'loginId': cleanLoginId,
          'password': password,
          'companyId': companyId,
          if (cleanPhone != null && cleanPhone.isNotEmpty) 'phone': cleanPhone,
        },
      );
      if (!_engineerContextIsCurrent(companyId, scope)) return false;
      final envelope = _engineerResponse(response);
      creationConfirmed = true;
      ++_engineerFetchRevision;

      final data = envelope['data'];
      if (data is! Map) {
        throw const FormatException(
          'The creation response is missing engineer details.',
        );
      }
      final engineer = EngineerAccountModel.fromJson(
        Map<String, dynamic>.from(data),
      );
      if (engineer.companyId != companyId) {
        throw const FormatException(
          'The created engineer belongs to another company.',
        );
      }

      final index = engineers.indexWhere((item) => item.id == engineer.id);
      if (index == -1) {
        engineers.insert(0, engineer);
      } else {
        engineers[index] = engineer;
      }
      engineersError.value = '';
      unawaited(fetchEngineers(force: true, keepCreatedEngineer: engineer));
      return true;
    } catch (error) {
      if (!_engineerContextIsCurrent(companyId, scope)) return false;
      if (creationConfirmed) {
        // A parsing problem after confirmed creation must not invite a second POST.
        engineersError.value = 'Engineer created, but its returned details could not be read. Refresh the list before creating it again.';
        unawaited(fetchEngineers(force: true));
        return true;
      }
      createEngineerError.value = _engineerErrorMessage(
        error,
        'Unable to create engineer. Check the engineers list before retrying.',
      );
      return false;
    } finally {
      if (!_disposed && scope == _engineerScopeRevision) {
        isCreatingEngineer.value = false;
      }
    }
  }

  // ─── Project Management Actions ────────────────────────────────────────────
  void createProject({
    required String name,
    required String description,
    required String status,
    List<String> assignedEngineerIds = const [],
  }) {
    final newProject = CompanyProject(
      id: 'proj_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      description: description.trim(),
      status: status,
      assignedEngineerIds: assignedEngineerIds,
      reportCount: 0,
      updatedAt: DateTime.now(),
    );

    projects.insert(0, newProject);

    // Update engineer project assignments
    for (final engId in assignedEngineerIds) {
      final idx = engineers.indexWhere((e) => e.id == engId);
      if (idx != -1) {
        final eng = engineers[idx];
        if (!eng.assignedProjectIds.contains(newProject.id)) {
          engineers[idx] = eng.copyWith(
            assignedProjectIds: [...eng.assignedProjectIds, newProject.id],
          );
        }
      }
    }
  }

  void updateProject({
    required String id,
    required String name,
    required String description,
    required String status,
    List<String> assignedEngineerIds = const [],
  }) {
    final index = projects.indexWhere((p) => p.id == id);
    if (index == -1) return;

    final updated = projects[index].copyWith(
      name: name.trim(),
      description: description.trim(),
      status: status,
      assignedEngineerIds: assignedEngineerIds,
      updatedAt: DateTime.now(),
    );

    projects[index] = updated;

    // Sync engineer assignments
    for (int i = 0; i < engineers.length; i++) {
      final eng = engineers[i];
      final isNowAssigned = assignedEngineerIds.contains(eng.id);
      final wasAssigned = eng.assignedProjectIds.contains(id);

      if (isNowAssigned && !wasAssigned) {
        engineers[i] = eng.copyWith(
          assignedProjectIds: [...eng.assignedProjectIds, id],
        );
      } else if (!isNowAssigned && wasAssigned) {
        engineers[i] = eng.copyWith(
          assignedProjectIds: eng.assignedProjectIds
              .where((pId) => pId != id)
              .toList(),
        );
      }
    }
  }

  void deleteProject(String id) {
    projects.removeWhere((p) => p.id == id);
    for (int i = 0; i < engineers.length; i++) {
      final eng = engineers[i];
      if (eng.assignedProjectIds.contains(id)) {
        engineers[i] = eng.copyWith(
          assignedProjectIds: eng.assignedProjectIds
              .where((pId) => pId != id)
              .toList(),
        );
      }
    }
  }

  // ─── Audit Report Management Actions ───────────────────────────────────────
  void updateReportReviewStatus(String reportId, HumanReviewStatus newStatus) {
    final index = reports.indexWhere((r) => r.id == reportId);
    if (index == -1) return;

    reports[index] = reports[index].copyWith(humanReviewStatus: newStatus);

    Get.snackbar(
      'Review Status Updated',
      'Report "${reports[index].title}" is now marked as ${newStatus.label}.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.white,
      colorText: const Color(0xFF111827),
      margin: const EdgeInsets.all(16),
      borderRadius: 12,
    );
  }

  void assignEngineerToReport(String reportId, String engineerId) {
    final rIndex = reports.indexWhere((r) => r.id == reportId);
    final eIndex = engineers.indexWhere((e) => e.id == engineerId);
    if (rIndex == -1 || eIndex == -1) return;

    final engineer = engineers[eIndex];
    reports[rIndex] = reports[rIndex].copyWith(
      assignedEngineerId: engineer.id,
      assignedEngineerName: engineer.name,
    );
  }

  // ─── Company Settings Actions ──────────────────────────────────────────────
  void updateCompanySettings({
    required String name,
    required String industry,
    required String email,
    required String phone,
    required String address,
    required String adminName,
  }) {
    profile.value = profile.value.copyWith(
      name: name.trim(),
      industry: industry.trim(),
      email: email.trim(),
      phone: phone.trim(),
      address: address.trim(),
      adminName: adminName.trim(),
    );

    Get.snackbar(
      'Settings Updated',
      'Demo settings updated for this session.',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: Colors.white,
      colorText: const Color(0xFF111827),
      margin: const EdgeInsets.all(16),
      borderRadius: 12,
    );
  }

  // ─── Sign Out ──────────────────────────────────────────────────────────────
  void signOut() {
    _resetEngineerScope();
    clients.clear();
    clientsError.value = '';
    clientAssignmentsByClientId.clear();
    assignEngineerError.value = '';
    lastCreatedClient.value = null;
    lastSelectedEngineerId.value = null;
    lastAssignment.value = null;
    clientCreationState.value = ClientCreationOperationState.idle;
    _loadInitialData(); // Reset in-memory changes
    if (Get.context != null) {
      Get.offAllNamed(AppRoutes.companyAuth);
      Get.snackbar(
        'Signed Out',
        'Demo session ended. Returned to company sign-in.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.white,
        colorText: const Color(0xFF111827),
        margin: const EdgeInsets.all(16),
        borderRadius: 12,
      );
    }
  }

  @override
  void onClose() {
    _disposed = true;
    ++_engineerScopeRevision;
    ++_engineerFetchRevision;
    _companyWorker?.dispose();
    super.onClose();
  }
}
