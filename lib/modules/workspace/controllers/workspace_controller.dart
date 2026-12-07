import 'dart:async';

import 'package:get/get.dart';
import 'package:project_tandem/data/services/section_data.dart';

import '../../../app/routes/app_routes.dart';
import '../../../data/models/anaiyzed_report_model.dart';
import '../../../data/models/client_account_model.dart';
import '../../../data/models/client_shared_report_model.dart';
import '../../../data/models/document_item.dart';
import '../../../data/models/project_model.dart';
import '../../../data/services/api_endpoint.dart';
import '../../../data/services/api_service.dart';
import '../../analysis/controllers/analysis_controller.dart';

enum WorkspaceView { wizard, report, sharedReports }

class WorkspaceController extends GetxController {
  final ApiService _api;
  final SectionData? _providedSession;
  final Duration _sharedReportsRefreshInterval;

  WorkspaceController({
    ApiService? api,
    SectionData? session,
    Duration? sharedReportsRefreshInterval,
  }) : _api = api ?? Get.find<ApiService>(),
       _providedSession = session,
       _sharedReportsRefreshInterval =
           sharedReportsRefreshInterval ?? const Duration(seconds: 20);

  // Projects
  final RxList<ProjectModel> projects = <ProjectModel>[].obs;
  final Rx<ProjectModel?> activeProject = Rx<ProjectModel?>(null);
  final RxBool isProjectsExpanded = true.obs;

  final RxSet<String> projectsWithReport = <String>{}.obs;

  final RxBool isCreatingProject = false.obs;
  final RxBool isLoadingProjects = false.obs;
  final RxString projectsError = ''.obs;

  // Workspace
  final Rx<WorkspaceView> workspaceView = WorkspaceView.wizard.obs;

  // Document review
  final RxBool isNewDocumentSelected = true.obs;
  final RxInt wizardStep = 1.obs;

  /// 0: Generated Reports, 1: Source Documents
  final RxInt overviewTabIndex = 0.obs;

  final RxList<AnalyzedReportModel> generatedReports =
      <AnalyzedReportModel>[].obs;

  // Document dropdown sources
  final RxList<DocumentItem> standardDocs = <DocumentItem>[].obs;
  final RxList<DocumentItem> liftPlanDocs = <DocumentItem>[].obs;

  // Client Shared Reports
  final RxList<ClientSharedReportModel> sharedReports =
      <ClientSharedReportModel>[].obs;
  final RxBool isLoadingSharedReports = false.obs;
  final RxBool isRefreshingSharedReports = false.obs;
  final RxBool hasLoadedSharedReports = false.obs;
  final RxString sharedReportsError = ''.obs;
  final RxString sharedReportsRefreshError = ''.obs;
  final RxString sharedReportSearchQuery = ''.obs;
  final RxString sharedReportStatusFilter = 'All'.obs;
  final Rxn<ClientSharedReportModel> selectedSharedReport =
      Rxn<ClientSharedReportModel>();

  final List<Worker> _sessionWorkers = [];
  Timer? _sharedReportsRefreshTimer;
  int _sharedReportsFetchRevision = 0;
  String _loadedSharedReportsClientId = '';
  bool _disposed = false;

  SectionData? get _session {
    if (_providedSession != null) return _providedSession;
    return Get.isRegistered<SectionData>() ? Get.find<SectionData>() : null;
  }

  bool get isRestoringClientSession =>
      _session?.isRestoringSession.value ?? false;

  @override
  void onInit() {
    super.onInit();
    initData();
    _bindClientSessionWorkers();
    loadProjects();
  }

  void _bindClientSessionWorkers() {
    if (_sessionWorkers.isNotEmpty) return;
    final session = _session;
    if (session == null) return;

    void handleSessionChange() {
      if (_disposed) return;
      final nextClientId = _authenticatedClientId;
      if (nextClientId != _loadedSharedReportsClientId ||
          !session.isLoggedIn.value ||
          session.isDemo.value ||
          session.role.value != AuthRole.client) {
        _resetSharedReportsState();
        _loadedSharedReportsClientId = nextClientId;
      }
      if (nextClientId.isNotEmpty &&
          !session.isRestoringSession.value &&
          workspaceView.value == WorkspaceView.sharedReports) {
        unawaited(fetchSharedReports(force: true));
      }
    }

    _sessionWorkers.addAll([
      ever<ClientAccount?>(session.client, (_) => handleSessionChange()),
      ever<AuthRole?>(session.role, (_) => handleSessionChange()),
      ever<bool>(session.isLoggedIn, (_) => handleSessionChange()),
      ever<bool>(session.isDemo, (_) => handleSessionChange()),
      ever<bool>(session.isRestoringSession, (restoring) {
        if (_disposed || restoring) return;
        if (_authenticatedClientId.isNotEmpty &&
            workspaceView.value == WorkspaceView.sharedReports &&
            !hasLoadedSharedReports.value) {
          unawaited(fetchSharedReports());
        }
      }),
    ]);

    _loadedSharedReportsClientId = _authenticatedClientId;
  }

  String get _authenticatedClientId {
    final session = _session;
    if (session == null) return '';
    if (!session.isLoggedIn.value ||
        session.isDemo.value ||
        session.role.value != AuthRole.client) {
      return '';
    }
    return session.currentClient.trim();
  }

  void _resetSharedReportsState() {
    ++_sharedReportsFetchRevision;
    _stopSharedReportsRefreshTimer();
    sharedReports.clear();
    isLoadingSharedReports.value = false;
    isRefreshingSharedReports.value = false;
    hasLoadedSharedReports.value = false;
    sharedReportsError.value = '';
    sharedReportsRefreshError.value = '';
    sharedReportSearchQuery.value = '';
    sharedReportStatusFilter.value = 'All';
    selectedSharedReport.value = null;
  }

  void initData() {
    activeProject.value = null;

    liftPlanDocs.clear();

    isNewDocumentSelected.value = true;
    wizardStep.value = 1;
    overviewTabIndex.value = 1;
    standardDocs.clear();
    generatedReports.clear();
    workspaceView.value = WorkspaceView.wizard;
  }

  Future<void> loadProjects() async {
    if (isLoadingProjects.value) return;

    isLoadingProjects.value = true;
    projectsError.value = '';

    try {
      final response = await _api.get(ApiEndpoint.getClientProjet);

      final dynamic data = response is Map ? response['data'] : response;

      if (data is! List) {
        throw const ApiException(
          'The server returned an invalid projects list.',
        );
      }

      final fetchedProjects = data.map<ProjectModel>(_parseProject).toList();

      projects.assignAll(fetchedProjects);
    } catch (error) {
      projectsError.value = error.toString();

      if (Get.context != null) {
        Get.snackbar(
          'Unable to load projects',
          projectsError.value,
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } finally {
      isLoadingProjects.value = false;
    }
  }

  ProjectModel _parseProject(dynamic data) {
    if (data is! Map) {
      throw const ApiException('The server returned invalid project data.');
    }

    try {
      return ProjectModel.fromJson(Map<String, dynamic>.from(data));
    } on FormatException catch (error) {
      throw ApiException('Invalid project data: ${error.message}');
    } on TypeError {
      throw const ApiException(
        'The server returned invalid project field types.',
      );
    }
  }

  void toggleProjectsExpanded() {
    isProjectsExpanded.toggle();
  }

  void setOverviewTab(int index) {
    overviewTabIndex.value = index;
  }

  void setWorkspaceView(WorkspaceView view) {
    workspaceView.value = view;
    if (view == WorkspaceView.sharedReports) {
      _startSharedReportsRefreshTimer();
    } else {
      _stopSharedReportsRefreshTimer();
      selectedSharedReport.value = null;
    }
  }

  bool selectProject(ProjectModel project) {
    activeProject.value = project;
    isNewDocumentSelected.value = false;

    generatedReports.clear();

    var hasCommittedReport = projectsWithReport.contains(project.id);
    if (hasCommittedReport && Get.isRegistered<AnalysisController>()) {
      final cachedReport =
          Get.find<AnalysisController>().reportsByProject[project.id];
      hasCommittedReport =
          cachedReport != null && cachedReport.reportMarkdown.trim().isNotEmpty;
    }

    if (hasCommittedReport) {
      workspaceView.value = WorkspaceView.report;
    } else {
      workspaceView.value = WorkspaceView.wizard;
      wizardStep.value = 1;
    }

    return hasCommittedReport;
  }

  Future<ProjectModel> createProjectAndReturn(
    String name,
    String category,
  ) async {
    final trimmedName = name.trim();

    if (trimmedName.isEmpty) {
      throw const ApiException('Project name is required.');
    }

    if (isCreatingProject.value) {
      throw const ApiException('Project creation is already in progress.');
    }

    // Read the current client from the registered shared session.
    final session = SectionData.instance;
    final clientId = session.currentClient.trim();

    if (!session.isLoggedIn.value || clientId.isEmpty) {
      throw const ApiException(
        'Your client session is unavailable. Please log in again.',
      );
    }

    isCreatingProject.value = true;

    try {
      final response = await _api.post(
        'v1/projects',
        body: {
          'name': trimmedName,
          'description': category.trim(),
          'clientId': clientId,
        },
      );

      if (response is! Map) {
        throw const ApiException(
          'The server returned an invalid project response.',
        );
      }

      if (response['success'] == false) {
        throw ApiException(
          response['message']?.toString() ?? 'Project creation failed.',
        );
      }

      dynamic data = response['data'];

      if (data is List) {
        if (data.length != 1) {
          throw const ApiException('Expected exactly one created project.');
        }
        data = data.single;
      }

      final project = _parseProject(data);

      // Ignore the result if the client logged out or changed accounts.
      if (!session.isLoggedIn.value || session.currentClient != clientId) {
        throw const ApiException(
          'Your session changed while creating the project. Please sign in '
          'and reload your projects before retrying.',
        );
      }

      projects.insert(0, project);
      activeProject.value = project;
      isNewDocumentSelected.value = false;
      generatedReports.clear();
      workspaceView.value = WorkspaceView.wizard;
      wizardStep.value = 1;
      overviewTabIndex.value = 0;

      return project;
    } finally {
      isCreatingProject.value = false;
    }
  }

  Future<ProjectModel> createNewProject(String name, String category) {
    return createProjectAndReturn(name, category);
  }

  Future<ProjectModel> createProjectAndAnalyze(String name, String category) {
    return createProjectAndReturn(name, category);
  }

  void startNewDocumentReview() {
    activeProject.value = null;
    isNewDocumentSelected.value = true;
    wizardStep.value = 1;
    overviewTabIndex.value = 1;
    standardDocs.clear();
    generatedReports.clear();
    workspaceView.value = WorkspaceView.wizard;

    if (Get.isRegistered<AnalysisController>()) {
      Get.find<AnalysisController>().clearForNewReview(notifyWorkspace: false);
    }

    if (Get.currentRoute.isNotEmpty &&
        Get.currentRoute != AppRoutes.workspace) {
      Get.toNamed(AppRoutes.workspace);
    }
  }

  void openSharedReports() {
    isNewDocumentSelected.value = false;
    setWorkspaceView(WorkspaceView.sharedReports);
    if (Get.currentRoute.isNotEmpty &&
        Get.currentRoute != AppRoutes.workspace) {
      Get.toNamed(AppRoutes.workspace);
    }
    if (!isRestoringClientSession && _authenticatedClientId.isNotEmpty) {
      unawaited(fetchSharedReports());
    }
  }

  void openSharedReport(ClientSharedReportModel report) {
    selectedSharedReport.value = report;
  }

  void closeSharedReport() {
    selectedSharedReport.value = null;
  }

  List<ClientSharedReportModel> get filteredSharedReports {
    final query = sharedReportSearchQuery.value.trim().toLowerCase();
    final filter = sharedReportStatusFilter.value.trim().toLowerCase();

    return sharedReports.where((record) {
      final report = record.analysisedReport;
      final engineer = record.engineer;

      final matchesQuery =
          query.isEmpty ||
          report.documentName.toLowerCase().contains(query) ||
          report.contentName.toLowerCase().contains(query) ||
          engineer.name.toLowerCase().contains(query) ||
          engineer.email.toLowerCase().contains(query);

      final bool matchesStatus;
      switch (filter) {
        case 'pending':
          matchesStatus =
              record.normalizedStatus == ClientShareReviewStatus.pending;
          break;
        case 'accepted':
          matchesStatus =
              record.normalizedStatus == ClientShareReviewStatus.accepted;
          break;
        case 'declined':
          matchesStatus =
              record.normalizedStatus == ClientShareReviewStatus.declined;
          break;
        default:
          matchesStatus = true;
      }

      return matchesQuery && matchesStatus;
    }).toList();
  }

  void _startSharedReportsRefreshTimer() {
    _stopSharedReportsRefreshTimer();
    if (_disposed || _sharedReportsRefreshInterval <= Duration.zero) return;
    _sharedReportsRefreshTimer = Timer.periodic(_sharedReportsRefreshInterval, (
      _,
    ) {
      if (_disposed || workspaceView.value != WorkspaceView.sharedReports) {
        _stopSharedReportsRefreshTimer();
        return;
      }
      if (!isRestoringClientSession &&
          _authenticatedClientId.isNotEmpty &&
          !isLoadingSharedReports.value &&
          !isRefreshingSharedReports.value) {
        unawaited(fetchSharedReports());
      }
    });
  }

  void _stopSharedReportsRefreshTimer() {
    _sharedReportsRefreshTimer?.cancel();
    _sharedReportsRefreshTimer = null;
  }

  Future<void> refreshSharedReportsAfterShare() async {
    if (_disposed || isRestoringClientSession) return;
    if (_authenticatedClientId.isEmpty) return;
    await fetchSharedReports(force: true);
  }

  Future<void> fetchSharedReports({bool force = false}) async {
    if (_disposed || isRestoringClientSession) return;
    final session = _session;
    final clientId = _authenticatedClientId;
    if (session == null || clientId.isEmpty || !_api.hasToken) {
      if (sharedReports.isEmpty) {
        sharedReportsError.value =
            'Sign in with a client account to view your shared reports.';
      } else {
        sharedReportsRefreshError.value =
            'Your client session has expired. Please sign in again.';
      }
      isLoadingSharedReports.value = false;
      isRefreshingSharedReports.value = false;
      return;
    }

    if ((isLoadingSharedReports.value || isRefreshingSharedReports.value) &&
        !force) {
      return;
    }

    final fetchRevision = ++_sharedReportsFetchRevision;
    final authorization = _api.authHeaders['Authorization'];
    final isInitial = sharedReports.isEmpty && !hasLoadedSharedReports.value;
    sharedReportsRefreshError.value = '';

    if (isInitial) {
      isLoadingSharedReports.value = true;
      sharedReportsError.value = '';
    } else {
      isRefreshingSharedReports.value = true;
    }

    bool isCurrentRequest() =>
        !_disposed &&
        fetchRevision == _sharedReportsFetchRevision &&
        _authenticatedClientId == clientId &&
        _api.authHeaders['Authorization'] == authorization;

    try {
      final response = await _api.get(
        ApiEndpoint.getSharedReportsOFClient(clientId: clientId),
      );
      if (!isCurrentRequest()) return;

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
      final byShareId = <String, ClientSharedReportModel>{};
      for (final item in rawData) {
        if (item is! Map) {
          throw const FormatException(
            'The shared reports list contains an invalid entry.',
          );
        }
        final parsed = ClientSharedReportModel.fromJson(
          Map<String, dynamic>.from(item),
          expectedClientId: clientId,
        );
        byShareId[parsed.id] = parsed;
      }

      _loadedSharedReportsClientId = clientId;
      sharedReports.assignAll(byShareId.values.toList());
      hasLoadedSharedReports.value = true;
      sharedReportsError.value = '';
      sharedReportsRefreshError.value = '';

      final currentSelected = selectedSharedReport.value;
      if (currentSelected != null) {
        final updated = byShareId[currentSelected.id];
        if (updated != null) {
          selectedSharedReport.value = updated;
        }
      }
    } catch (error) {
      if (!isCurrentRequest()) return;

      final errorMessage = error is ApiException
          ? error.message
          : (error is FormatException
                ? error.message
                : 'Failed to load shared reports. Please try again.');

      if (sharedReports.isEmpty) {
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

  // Wizard step tracking
  void onSourceDocSelected() => wizardStep.value = 2;

  void onSourceDocRemoved() => wizardStep.value = 1;

  void onLiftPlanDocSelected() => wizardStep.value = 2;

  void onLiftPlanDocRemoved() => wizardStep.value = 1;

  void onReportReceived(AnalyzedReportModel report) {
    if (report.reportMarkdown.trim().isEmpty) return;
    projectsWithReport.add(report.projectId);
    final reportId = report.id?.trim() ?? '';
    final alreadyPresent = reportId.isNotEmpty
        ? generatedReports.any((r) => (r.id?.trim() ?? '') == reportId)
        : generatedReports.any(
            (r) =>
                r.id == null &&
                r.projectId == report.projectId &&
                r.documentName == report.documentName &&
                r.contentName == report.contentName &&
                r.reportMarkdown == report.reportMarkdown,
          );
    if (!alreadyPresent) {
      generatedReports.insert(0, report);
    }

    final index = projects.indexWhere(
      (project) => project.id == report.projectId,
    );

    if (index != -1) {
      projects[index] = projects[index].copyWith(hasReport: true);

      activeProject.value = projects[index];
    }

    isNewDocumentSelected.value = false;
    workspaceView.value = WorkspaceView.report;
  }

  // Dropdown list mutations
  void addCustomStandardDoc(DocumentItem doc) {
    standardDocs.insert(0, doc);
  }

  void removeStandardDoc(DocumentItem doc) {
    standardDocs.remove(doc);
  }

  void addCustomLiftPlanDoc(DocumentItem doc) {
    liftPlanDocs.insert(0, doc);
  }

  @override
  void onClose() {
    _disposed = true;
    ++_sharedReportsFetchRevision;
    _stopSharedReportsRefreshTimer();
    for (final worker in _sessionWorkers) {
      worker.dispose();
    }
    _sessionWorkers.clear();
    super.onClose();
  }
}
