import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../data/models/client_assignment_model.dart';
import '../../../data/models/engineer_account_model.dart';
import '../../../data/models/shared_report_model.dart';
import '../../../data/services/api_endpoint.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/client_session_service.dart';
import '../../../data/services/section_data.dart';
import '../models/engineer_dashboard_models.dart';

class EngineerDashboardController extends GetxController {
  final ApiService? _injectedApi;

  EngineerDashboardController({ApiService? apiService})
    : _injectedApi = apiService;

  ApiService get _api => _injectedApi ?? Get.find<ApiService>();

  EngineerAccountModel? get currentEngineer => Get.isRegistered<SectionData>()
      ? SectionData.instance.engineer.value
      : null;

  String get authenticatedEngineerId => currentEngineer?.id.trim() ?? '';

  bool get hasRealEngineerSession =>
      Get.isRegistered<SectionData>() &&
      SectionData.instance.isLoggedIn.value &&
      !SectionData.instance.isDemo.value &&
      SectionData.instance.role.value == AuthRole.engineer &&
      authenticatedEngineerId.isNotEmpty;

  bool get isRestoringSession =>
      Get.isRegistered<SectionData>() &&
      SectionData.instance.isRestoringSession.value;

  // ─── Navigation ────────────────────────────────────────────────────────────
  final Rx<EngineerTab> currentTab = EngineerTab.overview.obs;

  // ─── Assigned Clients (API-backed) ─────────────────────────────────────────
  final RxList<ClientAssignmentModel> assignedClients =
      <ClientAssignmentModel>[].obs;
  final RxBool isLoadingAssignedClients = false.obs;
  final RxBool isRefreshingAssignedClients = false.obs;
  final RxString assignedClientsError = ''.obs;
  final RxString assignedClientSearchQuery = ''.obs;
  final RxString assignedClientStatusFilter = 'All'.obs;

  // ─── Shared Reports (API-backed) ───────────────────────────────────────────
  final RxList<SharedReportModel> sharedReports = <SharedReportModel>[].obs;
  final RxBool isLoadingSharedReports = false.obs;
  final RxBool isRefreshingSharedReports = false.obs;
  final RxBool hasLoadedSharedReports = false.obs;
  final RxString sharedReportsError = ''.obs;
  final RxString sharedReportsRefreshError = ''.obs;
  final RxString sharedReportSearchQuery = ''.obs;
  final RxString sharedReportStatusFilter = 'All'.obs;
  final Rxn<SharedReportModel> selectedSharedReport = Rxn<SharedReportModel>();

  final RxBool isSavingSharedReportDecision = false.obs;
  final RxString savingSharedReportId = ''.obs;
  final RxString sharedReportDecisionError = ''.obs;
  final RxString sharedReportDecisionSuccess = ''.obs;
  final RxBool sharedReportDecisionNeedsRefresh = false.obs;
  final List<Worker> _decisionSessionWorkers = [];
  int _reportDecisionRevision = 0;

  Worker? _engineerSessionWorker;
  Worker? _restoringWorker;
  int _assignmentFetchRevision = 0;
  int _sharedReportsFetchRevision = 0;
  String _loadedEngineerId = '';
  bool _disposed = false;

  @override
  void onInit() {
    super.onInit();

    if (Get.isRegistered<SectionData>()) {
      final session = SectionData.instance;
      _decisionSessionWorkers.addAll([
        ever(session.role, (_) => _invalidateReportDecision()),
        ever(session.isLoggedIn, (_) => _invalidateReportDecision()),
        ever(session.isDemo, (_) => _invalidateReportDecision()),
      ]);
      _engineerSessionWorker = ever<EngineerAccountModel?>(
        SectionData.instance.engineer,
        (eng) {
          if (_disposed) return;
          _invalidateReportDecision();
          final nextId = eng?.id.trim() ?? '';
          if (nextId != _loadedEngineerId) {
            _resetEngineerData();
            _loadedEngineerId = nextId;
          }
          if (nextId.isNotEmpty && !isRestoringSession) {
            unawaited(fetchAssignedClients(force: true));
            unawaited(fetchSharedReports(force: true));
          }
        },
      );

      _restoringWorker = ever<bool>(SectionData.instance.isRestoringSession, (
        restoring,
      ) {
        if (_disposed) return;
        _invalidateReportDecision();
        if (restoring) return;
        final id = authenticatedEngineerId;
        if (id.isNotEmpty && id != _loadedEngineerId) {
          _loadedEngineerId = id;
          unawaited(fetchAssignedClients(force: true));
          unawaited(fetchSharedReports(force: true));
        } else if (id.isNotEmpty && !hasLoadedSharedReports.value) {
          unawaited(fetchAssignedClients());
          unawaited(fetchSharedReports());
        }
      });

      if (authenticatedEngineerId.isNotEmpty && !isRestoringSession) {
        _loadedEngineerId = authenticatedEngineerId;
        unawaited(fetchAssignedClients());
        unawaited(fetchSharedReports());
      }
    }
  }

  void _resetEngineerData() {
    _invalidateReportDecision();
    ++_assignmentFetchRevision;
    ++_sharedReportsFetchRevision;
    assignedClients.clear();
    assignedClientsError.value = '';
    assignedClientSearchQuery.value = '';
    assignedClientStatusFilter.value = 'All';
    isLoadingAssignedClients.value = false;
    isRefreshingAssignedClients.value = false;

    sharedReports.clear();
    sharedReportsError.value = '';
    sharedReportsRefreshError.value = '';
    sharedReportSearchQuery.value = '';
    sharedReportStatusFilter.value = 'All';
    selectedSharedReport.value = null;
    hasLoadedSharedReports.value = false;
    isLoadingSharedReports.value = false;
    isRefreshingSharedReports.value = false;
    currentTab.value = EngineerTab.overview;
  }

  void setTab(EngineerTab tab) {
    if (tab != EngineerTab.sharedReports) {
      selectedSharedReport.value = null;
    }
    currentTab.value = tab;
    if (tab == EngineerTab.sharedReports &&
        !hasLoadedSharedReports.value &&
        !isLoadingSharedReports.value &&
        authenticatedEngineerId.isNotEmpty &&
        !isRestoringSession) {
      unawaited(fetchSharedReports());
    }
  }

  // ─── Assigned Clients Computed & API ───────────────────────────────────────

  List<ClientAssignmentModel> get filteredAssignedClients {
    final query = assignedClientSearchQuery.value.trim().toLowerCase();
    final status = assignedClientStatusFilter.value.trim().toLowerCase();

    return assignedClients.where((assignment) {
      final client = assignment.client;
      final matchesQuery =
          query.isEmpty ||
          client.name.toLowerCase().contains(query) ||
          client.email.toLowerCase().contains(query) ||
          client.loginId.toLowerCase().contains(query) ||
          (client.phone?.toLowerCase().contains(query) ?? false) ||
          (client.address?.toLowerCase().contains(query) ?? false);

      final matchesStatus =
          status == 'all' ||
          assignment.status.toLowerCase() == status ||
          client.status.toLowerCase() == status;

      return matchesQuery && matchesStatus;
    }).toList();
  }

  Future<void> fetchAssignedClients({bool force = false}) async {
    if (_disposed || isRestoringSession) return;
    final id = authenticatedEngineerId;
    if (id.isEmpty) {
      assignedClientsError.value = 'Engineer session is required. Sign in as an engineer to view assigned clients.';
      isLoadingAssignedClients.value = false;
      isRefreshingAssignedClients.value = false;
      return;
    }

    if ((isLoadingAssignedClients.value || isRefreshingAssignedClients.value) &&
        !force) {
      return;
    }

    final fetchRevision = ++_assignmentFetchRevision;
    final isInitial = assignedClients.isEmpty;
    if (isInitial) {
      isLoadingAssignedClients.value = true;
      assignedClientsError.value = '';
    } else {
      isRefreshingAssignedClients.value = true;
    }

    try {
      final response = await _api.get(
        ApiEndpoint.getAssignedClientInEngineer(engineerId: id),
      );

      if (_disposed || fetchRevision != _assignmentFetchRevision) return;
      if (authenticatedEngineerId != id) return;

      if (response is! Map) {
        throw const FormatException(
          'The server returned an invalid assigned clients response.',
        );
      }

      if (response['success'] != true) {
        final message = response['message'];
        throw ApiException(
          message is String && message.trim().isNotEmpty
              ? message
              : 'The server did not confirm the assigned clients request.',
        );
      }

      final dynamic rawData = response['data'] ?? response;
      if (rawData is! List) {
        throw const FormatException(
          'The server response must contain an assignment list in data.',
        );
      }

      final byAssignmentId = <String, ClientAssignmentModel>{};
      for (final item in rawData) {
        if (item is! Map) {
          throw const FormatException(
            'The assigned clients list contains an invalid entry.',
          );
        }
        final assignment = ClientAssignmentModel.fromJson(
          Map<String, dynamic>.from(item),
        );
        byAssignmentId[assignment.id] = assignment;
      }

      assignedClients.assignAll(byAssignmentId.values.toList());
      assignedClientsError.value = '';
    } catch (error) {
      if (_disposed || fetchRevision != _assignmentFetchRevision) return;
      if (authenticatedEngineerId != id) return;

      final errorMessage = error is ApiException
          ? error.message
          : (error is FormatException
                ? error.message
                : 'Failed to load assigned clients. Please try again.');

      if (isInitial) {
        assignedClientsError.value = errorMessage;
      } else if (Get.context != null) {
        Get.snackbar(
          'Refresh Failed',
          errorMessage,
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.white,
          colorText: const Color(0xFFDC2626),
          margin: const EdgeInsets.all(16),
          borderRadius: 12,
        );
      }
    } finally {
      if (!_disposed && fetchRevision == _assignmentFetchRevision) {
        isLoadingAssignedClients.value = false;
        isRefreshingAssignedClients.value = false;
      }
    }
  }

  // ─── Shared Reports Computed & API ─────────────────────────────────────────

  List<String> get availableShareStatuses {
    final statuses = <String>{'All'};
    for (final item in sharedReports) {
      final s = item.status.trim();
      if (s.isNotEmpty) statuses.add(s);
    }
    return statuses.toList();
  }

  List<SharedReportModel> get filteredSharedReports {
    final query = sharedReportSearchQuery.value.trim().toLowerCase();
    final status = sharedReportStatusFilter.value.trim().toLowerCase();

    return sharedReports.where((item) {
      final report = item.analysisedReport;
      final client = item.client;

      final matchesQuery =
          query.isEmpty ||
          report.documentName.toLowerCase().contains(query) ||
          report.contentName.toLowerCase().contains(query) ||
          client.name.toLowerCase().contains(query) ||
          client.email.toLowerCase().contains(query);

      final matchesStatus =
          status == 'all' || item.status.trim().toLowerCase() == status;

      return matchesQuery && matchesStatus;
    }).toList();
  }

  void openSharedReport(SharedReportModel report) {
    if (isSavingSharedReportDecision.value) return;
    sharedReportDecisionError.value = '';
    sharedReportDecisionSuccess.value = '';
    selectedSharedReport.value = report;
  }

  void closeSharedReport() {
    if (isSavingSharedReportDecision.value) return;
    selectedSharedReport.value = null;
  }

  Future<void> fetchSharedReports({bool force = false}) async {
    if (_disposed || isRestoringSession || isSavingSharedReportDecision.value) return;
    final id = authenticatedEngineerId;
    if (id.isEmpty) {
      sharedReportsError.value = 'Engineer session is required. Sign in as an engineer to view shared reports.';
      isLoadingSharedReports.value = false;
      isRefreshingSharedReports.value = false;
      return;
    }

    if ((isLoadingSharedReports.value || isRefreshingSharedReports.value) &&
        !force) {
      return;
    }

    final fetchRevision = ++_sharedReportsFetchRevision;
    final isInitial = sharedReports.isEmpty;
    sharedReportsRefreshError.value = '';

    if (isInitial) {
      isLoadingSharedReports.value = true;
      sharedReportsError.value = '';
    } else {
      isRefreshingSharedReports.value = true;
    }

    try {
      final response = await _api.get(
        ApiEndpoint.getSharedReportByClient(engineerId: id),
      );

      if (_disposed || fetchRevision != _sharedReportsFetchRevision) return;
      if (authenticatedEngineerId != id) return;

      if (response is! Map) {
        throw const FormatException(
          'The server returned an invalid shared reports response.',
        );
      }

      if (response.containsKey('success') && response['success'] != true) {
        final message = response['message'];
        throw ApiException(
          message is String && message.trim().isNotEmpty
              ? message
              : 'The server did not confirm the shared reports request.',
        );
      }

      final dynamic rawData = response['data'];
      if (rawData is! List) {
        throw const FormatException(
          'The server response must contain a shared report list in data.',
        );
      }

      // Deduplicate strictly by SHARE RECORD ID, never by reportId or projectId.
      final byShareId = <String, SharedReportModel>{};
      for (final item in rawData) {
        if (item is! Map) {
          throw const FormatException(
            'The shared reports list contains an invalid entry.',
          );
        }
        final parsed = SharedReportModel.fromJson(
          Map<String, dynamic>.from(item),
          expectedEngineerId: id,
        );
        byShareId[parsed.id] = parsed;
      }

      sharedReports.assignAll(byShareId.values.toList());
      sharedReportDecisionNeedsRefresh.value = false;
      sharedReportDecisionError.value = '';
      if (!availableShareStatuses.contains(sharedReportStatusFilter.value)) {
        sharedReportStatusFilter.value = 'All';
      }
      hasLoadedSharedReports.value = true;
      sharedReportsError.value = '';
      sharedReportsRefreshError.value = '';

      // Refresh selected report reference if still open
      final currentSelected = selectedSharedReport.value;
      if (currentSelected != null) {
        selectedSharedReport.value = byShareId[currentSelected.id];
      }
    } catch (error) {
      if (_disposed || fetchRevision != _sharedReportsFetchRevision) return;
      if (authenticatedEngineerId != id) return;

      final errorMessage = error is ApiException
          ? error.message
          : (error is FormatException
                ? error.message
                : 'Failed to load shared reports. Please try again.');

      if (isInitial) {
        sharedReportsError.value = errorMessage;
      } else {
        sharedReportsRefreshError.value = errorMessage;
      }
    } finally {
      if (!_disposed && fetchRevision == _sharedReportsFetchRevision) {
        isLoadingSharedReports.value = false;
        isRefreshingSharedReports.value = false;
      }
    }
  }

  void _invalidateReportDecision() {
    ++_reportDecisionRevision;
    if (_disposed || isClosed) return;
    isSavingSharedReportDecision.value = false;
    savingSharedReportId.value = '';
    sharedReportDecisionError.value = '';
    sharedReportDecisionSuccess.value = '';
    sharedReportDecisionNeedsRefresh.value = false;
  }

  Future<bool> acceptSharedReport(SharedReportModel item, {String message = ''}) =>
      submitSharedReportDecision(item: item, status: 'ACCEPT', message: message);

  Future<bool> rejectSharedReport(SharedReportModel item, {required String message}) =>
      submitSharedReportDecision(item: item, status: 'REJECT', message: message);

  /// Update the share record, not the nested analysis report.
  Future<bool> submitSharedReportDecision({required SharedReportModel item,
    required String status, String message = '',
  }) async {
    if (_disposed || isClosed || isSavingSharedReportDecision.value) return false;
    sharedReportDecisionError.value = '';
    sharedReportDecisionSuccess.value = '';
    final decisionStatus = status.trim().toUpperCase();
    final decisionMessage = message.trim();
    if (decisionStatus != 'ACCEPT' && decisionStatus != 'REJECT') {
      sharedReportDecisionError.value = 'Choose Accept or Reject.';
      return false;
    }
    if (decisionStatus == 'REJECT' && decisionMessage.isEmpty) {
      sharedReportDecisionError.value = 'Enter a reason before rejecting this report.';
      return false;
    }
    if (isRestoringSession || !hasRealEngineerSession || !_api.hasToken) {
      sharedReportDecisionError.value = 'Sign in as the receiving engineer before recording a report decision.';
      return false;
    }
    final engineerId = authenticatedEngineerId;
    if (item.id.trim().isEmpty || item.recivedEngineerId != engineerId) {
      sharedReportDecisionError.value = 'This share does not belong to the signed-in engineer.';
      return false;
    }
    final index = sharedReports.indexWhere((row) => row.id == item.id);
    final current = index >= 0 ? sharedReports[index] : item;
    if (current.status.trim().toUpperCase() != 'PENDING') {
      sharedReportDecisionError.value = 'This report is no longer pending. Refresh its status.';
      return false;
    }
    if (sharedReportDecisionNeedsRefresh.value) {
      sharedReportDecisionError.value = 'Refresh the report status before submitting another decision.';
      return false;
    }

    final revision = ++_reportDecisionRevision;
    final api = _api;
    final authorization = api.authHeaders['Authorization'];
    bool isCurrentRequest() => !_disposed && !isClosed &&
        revision == _reportDecisionRevision && !isRestoringSession &&
        hasRealEngineerSession && authenticatedEngineerId == engineerId &&
        api.authHeaders['Authorization'] == authorization;

    // An older list fetch must not overwrite the PATCH's canonical result.
    ++_sharedReportsFetchRevision;
    isLoadingSharedReports.value = false;
    isRefreshingSharedReports.value = false;
    isSavingSharedReportDecision.value = true;
    savingSharedReportId.value = item.id;
    try {
      final response = await api.patch(
        ApiEndpoint.verifySharedReport(sharedReportID: item.id),
        body: <String, dynamic>{
          'engineerId': engineerId, 'status': decisionStatus, 'message': decisionMessage,
        },
      );
      if (!isCurrentRequest()) return false;
      if (response is! Map) {
        throw const FormatException('The server returned an invalid decision confirmation.');
      }
      if (response['success'] == false) {
        final message = response['message'];
        throw ApiException(message is String && message.trim().isNotEmpty
          ? message.trim() : 'The report decision could not be saved.', statusCode: 400);
      }
      if (response.containsKey('success') && response['success'] != true) {
        throw const FormatException('Invalid decision confirmation flag.');
      }
      final data = response['data'];
      if (data is! Map || data['status'] is! String) {
        throw const FormatException('Missing confirmed report decision.');
      }
      final confirmed = SharedReportModel.fromJson(
        Map<String, dynamic>.from(data), expectedEngineerId: engineerId);
      if (confirmed.id != item.id || confirmed.analysisedReportId != item.analysisedReportId ||
          confirmed.sharedClientId != item.sharedClientId ||
          confirmed.status.trim().toUpperCase() != decisionStatus) {
        throw const FormatException('The confirmation does not match this report decision.');
      }
      final targetIndex = sharedReports.indexWhere((row) => row.id == confirmed.id);
      if (targetIndex >= 0) {
        sharedReports[targetIndex] = confirmed;
      } else {
        sharedReports.insert(0, confirmed);
      }
      if (selectedSharedReport.value?.id == confirmed.id) {
        selectedSharedReport.value = confirmed;
      }
      if (!availableShareStatuses.contains(sharedReportStatusFilter.value)) {
        sharedReportStatusFilter.value = 'All';
      }
      sharedReportDecisionSuccess.value = decisionStatus == 'ACCEPT'
        ? 'Report accepted.' : 'Report rejected.';
      sharedReportDecisionNeedsRefresh.value = false;
      return true;
    } on ApiException catch (error) {
      if (isCurrentRequest()) {
        final ambiguous = error.statusCode == null || error.statusCode! >= 500;
        sharedReportDecisionNeedsRefresh.value = ambiguous;
        sharedReportDecisionError.value = ambiguous
          ? '${error.message} Refresh the report status before sending again.' : error.message;
      }
      return false;
    } catch (_) {
      if (isCurrentRequest()) {
        sharedReportDecisionNeedsRefresh.value = true;
        sharedReportDecisionError.value =
          'The decision could not be confirmed. Refresh the report status before sending again.';
      }
      return false;
    } finally {
      if (!_disposed && !isClosed && revision == _reportDecisionRevision) {
        isSavingSharedReportDecision.value = false;
        savingSharedReportId.value = '';
      }
    }
  }

  // ─── Sign Out ──────────────────────────────────────────────────────────────

  Future<void> signOut() async {
    _resetEngineerData();
    _loadedEngineerId = '';

    if (Get.isRegistered<ClientSessionService>()) {
      await Get.find<ClientSessionService>().clearClientSession();
    } else {
      if (Get.isRegistered<ApiService>()) {
        Get.find<ApiService>().clearToken();
      }
      if (Get.isRegistered<SectionData>()) {
        SectionData.instance.clear();
      }
    }

    if (Get.context != null) {
      Get.offAllNamed(AppRoutes.login);
    }
  }

  @override
  void onClose() {
    _disposed = true;
    ++_reportDecisionRevision;
    for (final worker in _decisionSessionWorkers) { worker.dispose(); }
    _decisionSessionWorkers.clear();
    ++_assignmentFetchRevision;
    ++_sharedReportsFetchRevision;
    _engineerSessionWorker?.dispose();
    _restoringWorker?.dispose();
    super.onClose();
  }
}
