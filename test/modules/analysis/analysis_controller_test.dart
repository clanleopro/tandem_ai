import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:project_tandem/data/models/anaiyzed_report_model.dart';
import 'package:project_tandem/data/models/client_account_model.dart';
import 'package:project_tandem/data/models/document_item.dart';
import 'package:project_tandem/data/models/project_model.dart';
import 'package:project_tandem/data/services/api_service.dart';
import 'package:project_tandem/data/services/section_data.dart';
import 'package:project_tandem/modules/analysis/controllers/analysis_controller.dart';
import 'package:project_tandem/modules/reports/pages/report_page.dart';
import 'package:project_tandem/modules/workspace/controllers/workspace_controller.dart';
import 'package:project_tandem/modules/workspace/pages/workspace_page.dart';

class _FakeApiService extends ApiService {
  final List<String> getCalls = [];
  final List<String> postFormCalls = [];
  final List<Duration?> postFormTimeouts = [];

  Future<dynamic> Function(String endpoint, Duration? timeout)? onGet;
  Future<dynamic> Function(
    String endpoint,
    Map<String, dynamic> fields,
    Duration? timeout,
  )?
  onPostFormData;

  _FakeApiService() : super(baseUrl: 'https://example.test');

  @override
  Future<dynamic> get(
    String endpoint, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Duration? timeout,
  }) async {
    getCalls.add(endpoint);
    if (onGet != null) {
      return onGet!(endpoint, timeout);
    }
    return {'success': true, 'data': []};
  }

  @override
  Future<dynamic> postFormData(
    String endpoint, {
    required Map<String, dynamic> fields,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Duration? timeout,
  }) async {
    postFormCalls.add(endpoint);
    postFormTimeouts.add(timeout);
    if (onPostFormData != null) {
      return onPostFormData!(endpoint, fields, timeout);
    }
    throw const ApiException('No POST handler configured.');
  }
}

class _FakeGetConnect extends GetConnect {
  final Future<Response<dynamic>> Function(String url)? onPostUrl;
  bool disposed = false;

  _FakeGetConnect({this.onPostUrl});

  @override
  Future<Response<T>> get<T>(
    String url, {
    Map<String, String>? headers,
    String? contentType,
    Map<String, dynamic>? query,
    Decoder<T>? decoder,
  }) async {
    return Response<T>(statusCode: 200, body: {'ok': true} as T?);
  }

  @override
  Future<Response<T>> post<T>(
    String? url,
    dynamic body, {
    String? contentType,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
    Decoder<T>? decoder,
    Progress? uploadProgress,
  }) async {
    if (onPostUrl != null) {
      final res = await onPostUrl!(url ?? '');
      return Response<T>(
        statusCode: res.statusCode,
        statusText: res.statusText,
        body: res.body as T?,
      );
    }
    return Response<T>(statusCode: 200, body: {'ok': true} as T?);
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}

void main() {
  late SectionData session;
  late _FakeApiService api;
  late WorkspaceController workspace;
  late ProjectModel project;

  AnalysisController createController({
    Duration? analyzeRequestTimeout,
    Duration? observationTimeout,
    Duration? pollInterval,
    Duration? pollGetTimeout,
  }) {
    final controller = AnalysisController(
      workspaceController: workspace,
      apiService: api,
      session: session,
      analyzeRequestTimeout: analyzeRequestTimeout,
      observationTimeout: observationTimeout,
      pollInterval: pollInterval ?? const Duration(milliseconds: 25),
      pollGetTimeout: pollGetTimeout ?? const Duration(seconds: 5),
    );
    Get.put<AnalysisController>(controller);
    return controller;
  }

  void seedReadyDocs(AnalysisController controller) {
    final source = DocumentItem(
      id: 'src-1',
      fileName: 'standard.pdf',
      extension: 'PDF',
      sizeString: '1.0 MB',
      description: 'Ref',
      isReferenceStandard: true,
      uploadedAt: DateTime(2026),
    );
    final review = DocumentItem(
      id: 'rev-1',
      fileName: 'lift-plan.pdf',
      extension: 'PDF',
      sizeString: '1.0 MB',
      description: 'Review',
      isReferenceStandard: false,
      uploadedAt: DateTime(2026),
    );
    workspace.standardDocs.add(source);
    controller.selectedSourceDocs.add(source);
    controller.sourceUploadStatuses[source.id] = SourceUploadStatus.uploaded;
    controller.selectedLiftPlanDoc.value = review;
    controller.seedDocumentBytesForTest(
      review.id,
      Uint8List.fromList([1, 2, 3, 4]),
    );
  }

  setUp(() {
    Get.testMode = true;
    Get.reset();
    session = Get.put<SectionData>(SectionData(), permanent: true);
    session.startClient(
      const ClientAccount(
        id: 'cli-1',
        name: 'Client One',
        email: 'c1@example.com',
        status: 'Active',
        loginId: 'CLI01',
      ),
    );
    final fakeApi = _FakeApiService();
    api = fakeApi;
    Get.put<ApiService>(fakeApi, permanent: true);
    api.setToken('token-1');
    project = ProjectModel(
      id: 'proj-1',
      name: 'Crane Lift A',
      category: 'Rigging',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    workspace = Get.put<WorkspaceController>(
      WorkspaceController(api: api, session: session),
    );
    workspace.projects.add(project);
    workspace.selectProject(project);
  });

  tearDown(() {
    Get.reset();
  });

  test('Analysis default request timeout exceeds 5 minutes (20 min) and navigates on immediate response', () async {
    final controller = createController();
    seedReadyDocs(controller);

    api.onPostFormData = (endpoint, fields, timeout) async {
      return {
        'success': true,
        'data': {
          'id': 'rep-100',
          'projectId': 'proj-1',
          'documentName': 'lift-plan.pdf',
          'reportMarkdown': '# Audit Report\n\nAll checks passed.',
        },
      };
    };

    final ok = await controller.analyze(
      projectId: project.id,
      projectName: project.name,
    );

    expect(ok, isTrue);
    expect(api.postFormTimeouts.single, const Duration(minutes: 20));
    expect(controller.currentReport.value?.id, 'rep-100');
    expect(controller.isSubmitting.value, isFalse);
    expect(workspace.workspaceView.value, WorkspaceView.report);
  });

  test('Nested POST parsing works without projectId injection and rejects conflicting projectId or title-only reports', () async {
    final controller = createController();
    seedReadyDocs(controller);

    api.onPostFormData = (endpoint, fields, timeout) async => {
      'success': true,
      'data': {
        'analysisId': 'job-999',
        'databaseAnalysisId': 'db-rep-55',
        'report': {
          'title': 'Nested Rigging Audit',
          'overall_status': 'compliant',
          'summary': 'Everything is compliant.',
          'findings': [
            {
              'severity': 'info',
              'title': 'Sling angle',
              'description': 'Within limits.',
            },
          ],
        },
        'documents': {'documentToReview': 'lift-plan.pdf'},
      },
    };

    final ok = await controller.analyze(
      projectId: project.id,
      projectName: project.name,
    );
    expect(ok, isTrue);
    expect(controller.currentReport.value?.id, 'db-rep-55');
    expect(controller.currentReport.value?.analysisId, 'job-999');
    expect(controller.currentReport.value?.projectId, 'proj-1');
    expect(
      controller.currentReport.value?.reportMarkdown,
      contains('Everything is compliant.'),
    );

    // Conflicting projectId must be rejected
    expect(
      () => AnalyzedReportModel.fromJson(const {
        'id': 'r1',
        'projectId': 'other-proj',
        'reportMarkdown': '# Hi\nBody',
      }, expectedProjectId: 'proj-1'),
      throwsFormatException,
    );

    // Title-only report is not substantive
    final titleOnly = AnalyzedReportModel.fromJson(const {
      'id': 'r2',
      'report': {'title': 'Pending Title Only'},
    }, expectedProjectId: 'proj-1');
    expect(titleOnly.hasSubstantiveContent, isFalse);
  });

  test('Timeout with known saved ID recovers via polling; unknown ID surfaces list without auto-opening', () async {
    // 1. Unknown ID after POST timeout -> refreshes list, switches to Generated Reports, does NOT auto-open
    final controller = createController(
      observationTimeout: const Duration(milliseconds: 140),
      pollInterval: const Duration(milliseconds: 20),
    );
    seedReadyDocs(controller);

    api.onPostFormData = (endpoint, fields, timeout) async {
      throw const ApiException('Timed out', errorType: ApiErrorType.timeout);
    };
    int getCount = 0;
    api.onGet = (endpoint, timeout) async {
      getCount++;
      if (getCount >= 3) {
        return {
          'success': true,
          'data': [
            {
              'id': 'rep-new-unknown',
              'projectId': 'proj-1',
              'documentName': 'Other Tab Report',
              'reportMarkdown': '# Report\n\nContent from server.',
            },
          ],
        };
      }
      return {'success': true, 'data': []};
    };

    final okUnknown = await controller.analyze(
      projectId: project.id,
      projectName: project.name,
    );

    expect(okUnknown, isFalse);
    expect(controller.isSubmitting.value, isFalse);
    expect(controller.isObservationDeadlineReached.value, isTrue);
    expect(controller.generatedReports.length, 1);
    expect(controller.generatedReports.first.id, 'rep-new-unknown');
    expect(workspace.overviewTabIndex.value, 0);
    // Must NOT guess and open the report automatically
    expect(controller.currentReport.value, isNull);
    expect(workspace.workspaceView.value, WorkspaceView.wizard);

    // 2. POST returns databaseAnalysisId without markdown -> polling confirms exact ID and opens
    final controller2 = createController(
      observationTimeout: const Duration(milliseconds: 250),
      pollInterval: const Duration(milliseconds: 20),
    );
    seedReadyDocs(controller2);
    int getCount2 = 0;
    api.onPostFormData = (endpoint, fields, timeout) async => {
      'success': true,
      'data': {'databaseAnalysisId': 'rep-exact-77'},
    };
    api.onGet = (endpoint, timeout) async {
      getCount2++;
      if (getCount2 >= 3) {
        return {
          'success': true,
          'data': [
            {
              'id': 'rep-exact-77',
              'projectId': 'proj-1',
              'documentName': 'Exact Report',
              'reportMarkdown': '# Exact Report\n\nConfirmed content.',
            },
          ],
        };
      }
      return {'success': true, 'data': []};
    };

    final okExact = await controller2.analyze(
      projectId: project.id,
      projectName: project.name,
    );
    expect(okExact, isTrue);
    expect(controller2.currentReport.value?.id, 'rep-exact-77');
    expect(workspace.workspaceView.value, WorkspaceView.report);
  });

  test('ApiService isolates custom timeouts and disposes owned clients without mutating default 30s timeout', () async {
    final defaultClient = _FakeGetConnect();
    final createdCustomClients = <_FakeGetConnect>[];
    final postCompleter = Completer<Response<dynamic>>();

    final isolatedApi = ApiService(
      baseUrl: 'https://example.test',
      client: defaultClient,
      customClientFactory: () {
        final c = _FakeGetConnect(onPostUrl: (_) => postCompleter.future);
        createdCustomClients.add(c);
        return c;
      },
    );

    final postFuture = isolatedApi.postFormData(
      '/v1/document-analysis/proj-1/analyze',
      fields: {'a': 'b'},
      timeout: const Duration(minutes: 20),
    );

    expect(defaultClient.httpClient.timeout, const Duration(seconds: 30));
    expect(createdCustomClients.length, 1);
    expect(
      createdCustomClients.single.httpClient.timeout,
      const Duration(minutes: 20),
    );
    expect(createdCustomClients.single.disposed, isFalse);

    final getResult = await isolatedApi.get('/v1/projects');
    expect(getResult, {'ok': true});
    expect(defaultClient.httpClient.timeout, const Duration(seconds: 30));

    postCompleter.complete(
      Response<dynamic>(statusCode: 200, body: {'success': true}),
    );
    await postFuture;
    expect(createdCustomClients.single.disposed, isTrue);

    isolatedApi.onClose();
  });

  test(
    'Refresh failure preserves existing visible reports and sets reportsError',
    () async {
      final controller = createController();
      const existing = AnalyzedReportModel(
        id: 'rep-existing',
        projectId: 'proj-1',
        documentName: 'Existing Report',
        contentName: 'Summary',
        reportMarkdown: '# Existing\n\nBody',
        model: 'gemini',
        usage: AnalyzedReportUsageModel(
          promptTokenCount: 0,
          candidatesTokenCount: 0,
          totalTokenCount: 0,
          promptTokensDetails: [],
          thoughtsTokenCount: 0,
          serviceTier: '',
        ),
      );
      controller.generatedReports.add(existing);

      api.onGet = (endpoint, timeout) async {
        throw const ApiException('Server unavailable', statusCode: 503);
      };

      await controller.fetchGeneratedReports(project.id, force: true);
      expect(controller.generatedReports.length, 1);
      expect(controller.generatedReports.first.id, 'rep-existing');
      expect(controller.reportsError.value, 'Server unavailable');
    },
  );

  test('Normal access-token refresh does not cancel active analysis; account/project change does', () async {
    final controller = createController();
    seedReadyDocs(controller);

    final postCompleter = Completer<dynamic>();
    api.onPostFormData = (endpoint, fields, timeout) => postCompleter.future;

    final future = controller.analyze(
      projectId: project.id,
      projectName: project.name,
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));

    api.setToken('refreshed-token-2');
    session.startClient(
      const ClientAccount(
        id: 'cli-1',
        name: 'Client One',
        email: 'c1@example.com',
        status: 'Active',
        loginId: 'CLI01',
      ),
      refreshToken: 'ref-2',
    );

    postCompleter.complete({
      'success': true,
      'data': {
        'id': 'rep-after-refresh',
        'projectId': 'proj-1',
        'documentName': 'After Refresh',
        'reportMarkdown': '# Done\n\nBody',
      },
    });

    expect(await future, isTrue);
    expect(controller.currentReport.value?.id, 'rep-after-refresh');

    final controller2 = createController();
    seedReadyDocs(controller2);
    final postCompleter2 = Completer<dynamic>();
    api.onPostFormData = (endpoint, fields, timeout) => postCompleter2.future;

    final future2 = controller2.analyze(
      projectId: project.id,
      projectName: project.name,
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));

    session.clear();
    postCompleter2.complete({
      'success': true,
      'data': {
        'id': 'rep-stale',
        'projectId': 'proj-1',
        'documentName': 'Stale',
        'reportMarkdown': '# Stale\n\nBody',
      },
    });

    expect(await future2, isFalse);
    expect(controller2.currentReport.value, isNull);
  });

  test('Manual report selection during active request is not overwritten by later POST completion; duplicate submit is prevented', () async {
    final controller = createController();
    seedReadyDocs(controller);

    const manualReport = AnalyzedReportModel(
      id: 'rep-manual',
      projectId: 'proj-1',
      documentName: 'Manual Saved Report',
      contentName: 'Summary',
      reportMarkdown: '# Manual\n\nUser chose this.',
      model: 'gemini',
      usage: AnalyzedReportUsageModel(
        promptTokenCount: 0,
        candidatesTokenCount: 0,
        totalTokenCount: 0,
        promptTokensDetails: [],
        thoughtsTokenCount: 0,
        serviceTier: '',
      ),
    );

    final postCompleter = Completer<dynamic>();
    api.onPostFormData = (endpoint, fields, timeout) => postCompleter.future;

    final first = controller.analyze(
      projectId: project.id,
      projectName: project.name,
    );
    final duplicate = await controller.analyze(
      projectId: project.id,
      projectName: project.name,
    );
    expect(duplicate, isFalse);

    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(api.postFormCalls.length, 1);

    controller.openReport(manualReport);
    expect(controller.currentReport.value?.id, 'rep-manual');
    expect(workspace.workspaceView.value, WorkspaceView.report);

    postCompleter.complete({
      'success': true,
      'data': {
        'id': 'rep-late-post',
        'projectId': 'proj-1',
        'documentName': 'Late Post',
        'reportMarkdown': '# Late\n\nShould not replace manual report.',
      },
    });

    expect(await first, isTrue);
    expect(controller.isSubmitting.value, isFalse);
    expect(controller.currentReport.value?.id, 'rep-manual');
    expect(
      controller.generatedReports.any((r) => r.id == 'rep-late-post'),
      isTrue,
    );
  });

  test('Completion while list refresh is in flight and project metadata updates without ID change still commits and opens report', () async {
    final controller = createController();
    seedReadyDocs(controller);

    final listRefreshCompleter = Completer<dynamic>();
    final postCompleter = Completer<dynamic>();
    int getCalls = 0;
    api.onGet = (endpoint, timeout) {
      getCalls++;
      if (getCalls == 1) {
        return listRefreshCompleter.future;
      }
      return Future<dynamic>.value({'success': true, 'data': []});
    };
    api.onPostFormData = (endpoint, fields, timeout) => postCompleter.future;

    final refreshFuture = controller.fetchGeneratedReports(
      project.id,
      force: true,
    );
    final analyzeFuture = controller.analyze(
      projectId: project.id,
      projectName: project.name,
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Update project metadata without changing project ID
    workspace.activeProject.value = project.copyWith(
      name: 'Crane Lift A (Updated)',
      hasReport: false,
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));

    postCompleter.complete({
      'success': true,
      'data': {
        'id': 'rep-inflight-1',
        'projectId': 'proj-1',
        'documentName': 'InFlight Report',
        'reportMarkdown': '# InFlight\n\nConfirmed report.',
      },
    });

    expect(await analyzeFuture, isTrue);
    expect(controller.currentReport.value?.id, 'rep-inflight-1');
    expect(workspace.workspaceView.value, WorkspaceView.report);

    listRefreshCompleter.complete({'success': true, 'data': []});
    await refreshFuture;
    expect(controller.currentReport.value?.id, 'rep-inflight-1');
    expect(
      controller.generatedReports.any((r) => r.id == 'rep-inflight-1'),
      isTrue,
    );
  });

  testWidgets(
    'WorkspacePage transitions from loading to ReportPage automatically without refresh',
    (tester) async {
      final controller = createController();
      seedReadyDocs(controller);

      final postCompleter = Completer<dynamic>();
      api.onPostFormData = (endpoint, fields, timeout) => postCompleter.future;

      await tester.pumpWidget(
        GetMaterialApp(
          home: WorkspacePage(
            workspaceCtrl: workspace,
            analysisCtrl: controller,
          ),
        ),
      );
      await tester.pump();

      final analyzeFuture = controller.analyze(
        projectId: project.id,
        projectName: project.name,
      );
      await tester.pump(const Duration(milliseconds: 20));

      expect(controller.isSubmitting.value, isTrue);
      expect(find.text('Check saved reports'), findsOneWidget);

      postCompleter.complete({
        'success': true,
        'data': {
          'id': 'rep-ui-1',
          'projectId': 'proj-1',
          'documentName': 'UI Transition Report',
          'reportMarkdown':
              '# UI Report\n\nRendered immediately without refresh.',
        },
      });

      expect(await analyzeFuture, isTrue);
      await tester.pumpAndSettle();

      expect(controller.isSubmitting.value, isFalse);
      expect(workspace.workspaceView.value, WorkspaceView.report);
      expect(find.byType(ReportPage), findsOneWidget);
      expect(find.text('UI Transition Report'), findsWidgets);
    },
  );
}
