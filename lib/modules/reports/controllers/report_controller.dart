import 'dart:async';

import 'package:get/get.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/models/anaiyzed_report_model.dart';
import '../../../data/models/discussion_message.dart';
import '../../../data/services/api_endpoint.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/section_data.dart';
import '../../workspace/controllers/workspace_controller.dart';

/// Report interactions, engineer consultation and sharing saved reports.
class ReportController extends GetxController {
  final ApiService? _providedApi;
  final SectionData? _providedSession;

  // Optional arguments preserve existing ReportController() bindings.
  ReportController({ApiService? api, SectionData? session})
    : _providedApi = api,
      _providedSession = session;

  ApiService get _api => _providedApi ?? Get.find<ApiService>();
  SectionData get _session => _providedSession ?? Get.find<SectionData>();

  final RxBool isLoadingAssignedEngineer = false.obs;
  final RxString assignedEngineerId = ''.obs;
  final RxString assignedEngineerName = ''.obs;
  final RxString assignedEngineerEmail = ''.obs;
  final RxString assignedEngineerAssignmentStatus = ''.obs;
  final RxString assignedEngineerError = ''.obs;
  Future<bool>? _engineerLookupFuture;
  String _lookupClientId = '';
  String _loadedClientId = '';
  int _engineerRevision = 0;
  bool _recipientTrackingStarted = false;
  bool _recipientLoadScheduled = false;

  final RxBool isSharingReport = false.obs;
  final RxString shareErrorMessage = ''.obs;
  final RxString shareSuccessMessage = ''.obs;
  final RxString lastShareId = ''.obs;
  final RxString lastShareStatus = ''.obs;

  final RxList<DiscussionMessage> discussionMessages =
      <DiscussionMessage>[].obs;
  final RxBool showDiscussionHistory = false.obs;

  final List<Worker> _sessionWorkers = [];
  Timer? _replyTimer;
  int _shareRevision = 0;
  bool _disposed = false;

  @override
  void onInit() {
    super.onInit();
    discussionMessages.assignAll([
      DiscussionMessage(
        id: 'msg_1',
        senderName: 'Divya',
        senderRole: 'Senior Crane & Rigging Specialist',
        text: 'Hello! I reviewed the document findings. Let me know if you would like me to stamp the revised drawing.',
        timestamp: DateTime.now(),
        isFromEngineer: true,
      ),
    ]);
    _bindShareSession();
  }

  void _bindShareSession() {
    if (_sessionWorkers.isNotEmpty) return;
    if (_providedSession == null && !Get.isRegistered<SectionData>()) return;
    final session = _session;
    // Invalidate even a logout followed by another login of the same client.
    _sessionWorkers.addAll([
      ever(session.client, (_) => _invalidateShare()),
      ever(session.role, (_) => _invalidateShare()),
      ever(session.isLoggedIn, (_) => _invalidateShare()),
      ever(session.isDemo, (_) => _invalidateShare()),
    ]);
  }

  void _invalidateShare() {
    ++_shareRevision;
    if (_disposed || isClosed) return;
    isSharingReport.value = false;
    clearShareFeedback();
    ++_engineerRevision;
    _engineerLookupFuture = null;
    _lookupClientId = '';
    _loadedClientId = '';
    isLoadingAssignedEngineer.value = false;
    _clearAssignedEngineer();
    assignedEngineerError.value = '';
    _scheduleAssignedEngineerLoad();
  }

  void clearShareFeedback() {
    if (_disposed || isClosed || isSharingReport.value) return;
    shareErrorMessage.value = '';
    shareSuccessMessage.value = '';
    lastShareId.value = '';
    lastShareStatus.value = '';
  }

  /// Read-only lookup uses POST with no body, as supplied by the backend.
  /// Selects exactly data.first; never skips or reorders assignments.
  Future<bool> loadAssignedEngineer({bool force = false}) {
    if (_disposed || isClosed) return Future<bool>.value(false);
    _recipientTrackingStarted = true;
    final ApiService api;
    final SectionData session;
    try {
      api = _api;
      session = _session;
      _bindShareSession();
    } catch (_) {
      assignedEngineerError.value = 'Assigned engineer lookup is unavailable. Check the API service and session.';
      return Future<bool>.value(false);
    }
    final clientId = session.currentClient.trim();
    if (!session.isLoggedIn.value ||
        session.isDemo.value ||
        session.role.value != AuthRole.client ||
        clientId.isEmpty ||
        !api.hasToken) {
      ++_engineerRevision;
      _engineerLookupFuture = null;
      _lookupClientId = '';
      _loadedClientId = '';
      isLoadingAssignedEngineer.value = false;
      _clearAssignedEngineer();
      assignedEngineerError.value =
          'Sign in with a client account to load your assigned engineer.';
      return Future<bool>.value(false);
    }
    // Page entry and dialog opening share the same in-flight request.
    if (_engineerLookupFuture != null && _lookupClientId == clientId) {
      return _engineerLookupFuture!;
    }
    if (isSharingReport.value) {
      return Future<bool>.value(
        _loadedClientId == clientId && assignedEngineerId.value.isNotEmpty,
      );
    }
    if (!force && _loadedClientId == clientId) {
      return Future<bool>.value(assignedEngineerId.value.isNotEmpty);
    }
    final revision = ++_engineerRevision;
    final authorization = api.authHeaders['Authorization'];
    _lookupClientId = clientId;
    _loadedClientId = '';
    _clearAssignedEngineer();
    assignedEngineerError.value = '';
    isLoadingAssignedEngineer.value = true;
    final future = _performEngineerLookup(
      api,
      session,
      clientId,
      authorization,
      revision,
    );
    _engineerLookupFuture = future;
    return future;
  }

  Future<bool> _performEngineerLookup(
    ApiService api,
    SectionData session,
    String clientId,
    String? authorization,
    int revision,
  ) async {
    bool isCurrent() =>
        !_disposed &&
        !isClosed &&
        revision == _engineerRevision &&
        session.isLoggedIn.value &&
        !session.isDemo.value &&
        session.role.value == AuthRole.client &&
        session.currentClient.trim() == clientId &&
        api.authHeaders['Authorization'] == authorization;
    try {
      final response = await api.get(
        ApiEndpoint.getAssignedEngineerInClient(clientId: clientId),
      ); // No body. Do not replace POST with GET based on the endpoint name.
      if (!isCurrent()) return false;
      if (response is! Map) {
        throw const FormatException(
          'The assigned engineer response must be an object.',
        );
      }
      if (response['success'] == false) {
        final message = response['message'];
        throw ApiException(
          message is String && message.trim().isNotEmpty
              ? message.trim()
              : 'Unable to load the assigned engineer.',
        );
      }
      if (response.containsKey('success') && response['success'] != true) {
        throw const FormatException('Invalid assigned engineer success flag.');
      }
      final data = response['data'];
      if (data is! List) {
        throw const FormatException(
          'The assigned engineer response must contain a list.',
        );
      }
      if (data.isEmpty) {
        _loadedClientId =
            clientId; // A successful empty response is not an API error.
        return false;
      }
      final first = data.first;
      if (first is! Map ||
          first['clientId'] != clientId ||
          first['engineer'] is! Map) {
        throw const FormatException(
          'The first assignment contains invalid client or engineer data.',
        );
      }
      final engineer = first['engineer'] as Map;
      final engineerId = first['engineerId'];
      if (engineerId is! String ||
          engineerId.trim().isEmpty ||
          engineer['id'] != engineerId) {
        throw const FormatException(
          'The first assignment is missing a matching engineer database ID.',
        );
      }
      final name = engineer['name'];
      final email = engineer['email'];
      final status = first['status'];
      if ((name != null && name is! String) ||
          (email != null && email is! String) ||
          (status != null && status is! String)) {
        throw const FormatException(
          'The first engineer has invalid display field types.',
        );
      }
      // Copy only required safe fields. Do not retain the nested raw response.
      assignedEngineerId.value = engineerId.trim();
      assignedEngineerName.value = name is String ? name.trim() : '';
      assignedEngineerEmail.value = email is String ? email.trim() : '';
      assignedEngineerAssignmentStatus.value = status is String
          ? status.trim()
          : '';
      _loadedClientId = clientId;
      return true;
    } on ApiException catch (error) {
      if (isCurrent()) assignedEngineerError.value = error.message;
      return false;
    } on FormatException catch (error) {
      if (isCurrent()) assignedEngineerError.value = error.message.toString();
      return false;
    } catch (_) {
      if (isCurrent())
        assignedEngineerError.value =
            'Unable to load your assigned engineer. Please retry.';
      return false;
    } finally {
      if (!_disposed && !isClosed && revision == _engineerRevision) {
        isLoadingAssignedEngineer.value = false;
        _engineerLookupFuture = null;
        _lookupClientId = '';
      }
    }
  }

  void _clearAssignedEngineer() {
    assignedEngineerId.value = '';
    assignedEngineerName.value = '';
    assignedEngineerEmail.value = '';
    assignedEngineerAssignmentStatus.value = '';
  }

  void _scheduleAssignedEngineerLoad() {
    if (!_recipientTrackingStarted ||
        _recipientLoadScheduled ||
        _disposed ||
        isClosed)
      return;
    _recipientLoadScheduled = true;
    scheduleMicrotask(() {
      _recipientLoadScheduled = false;
      if (_disposed || isClosed) return;
      if (_providedSession == null && !Get.isRegistered<SectionData>()) return;
      final session = _session;
      if (session.isLoggedIn.value &&
          !session.isDemo.value &&
          session.role.value == AuthRole.client &&
          session.currentClient.trim().isNotEmpty) {
        unawaited(loadAssignedEngineer(force: true));
      }
    });
  }

  /// POST /v1/share-report using the saved report ID, never its project ID.
  Future<bool> shareReport({required AnalyzedReportModel? report}) async {
    if (_disposed || isClosed || isSharingReport.value) return false;
    clearShareFeedback();

    final reportId = report?.id?.trim() ?? '';
    if (reportId.isEmpty) {
      shareErrorMessage.value = 'This report has no saved report ID. Open the saved report from Generated Reports and try again.';
      return false;
    }

    final ApiService api;
    final SectionData session;
    try {
      api = _api;
      session = _session;
      _bindShareSession();
    } catch (_) {
      shareErrorMessage.value = 'Report sharing is unavailable. Check the registered API service and session.';
      return false;
    }

    final clientId = session.currentClient.trim();
    if (!session.isLoggedIn.value ||
        session.isDemo.value ||
        session.role.value != AuthRole.client ||
        clientId.isEmpty ||
        !api.hasToken) {
      shareErrorMessage.value =
          'Sign in with a client account before sharing a report.';
      return false;
    }

    if (isLoadingAssignedEngineer.value) {
      shareErrorMessage.value =
          'Please wait while your assigned engineer is loaded.';
      return false;
    }
    final receivedEngineerId = assignedEngineerId.value.trim();
    if (_loadedClientId != clientId ||
        assignedEngineerError.value.isNotEmpty ||
        receivedEngineerId.isEmpty) {
      shareErrorMessage.value =
          'Load an assigned engineer before sharing this report.';
      return false;
    }
    final authorization = api.authHeaders['Authorization'];
    final revision = ++_shareRevision;
    bool isCurrentRequest() =>
        !_disposed &&
        !isClosed &&
        revision == _shareRevision &&
        session.isLoggedIn.value &&
        !session.isDemo.value &&
        session.role.value == AuthRole.client &&
        session.currentClient.trim() == clientId &&
        api.authHeaders['Authorization'] == authorization;

    isSharingReport.value = true;
    try {
      final response = await api.post(
        ApiEndpoint.reportShare,
        body: <String, dynamic>{
          // These spellings are intentional: they match the backend contract.
          'analysisedReportId': reportId,
          'sharedClientId': clientId,
          'recivedEngineerId': receivedEngineerId,
        },
      );
      if (!isCurrentRequest()) return false;
      if (response is! Map) {
        throw const FormatException('Expected a share response object.');
      }
      if (response['success'] == false) {
        final message = response['message'];
        throw ApiException(
          message is String && message.trim().isNotEmpty
              ? message.trim()
              : 'The report could not be shared.',
        );
      }
      if (response.containsKey('success') && response['success'] != true) {
        throw const FormatException('Invalid share success flag.');
      }
      final data = response['data'];
      if (data is! Map) {
        throw const FormatException('Missing share confirmation.');
      }
      final shareId = data['id'];
      final status = data['status'];
      if (shareId is! String ||
          shareId.trim().isEmpty ||
          status is! String ||
          status.trim().isEmpty ||
          data['analysisedReportId'] != reportId ||
          data['sharedClientId'] != clientId ||
          data['recivedEngineerId'] != receivedEngineerId) {
        throw const FormatException('Invalid share confirmation fields.');
      }

      // Keep only the receipt, not the nested client/engineer password hashes.
      lastShareId.value = shareId.trim();
      lastShareStatus.value = status.trim();
      shareSuccessMessage.value = status.trim().toUpperCase() == 'PENDING'
          ? 'Report shared for engineer review. Status: Pending.'
          : 'Report shared for engineer review. Status: ${status.trim()}.';
      if (Get.isRegistered<WorkspaceController>()) {
        unawaited(
          Get.find<WorkspaceController>().refreshSharedReportsAfterShare(),
        );
      }
      return true;
    } on ApiException catch (error) {
      if (isCurrentRequest()) shareErrorMessage.value = error.message;
      return false;
    } on FormatException {
      if (isCurrentRequest()) {
        shareErrorMessage.value = 'The server returned an unexpected share confirmation. Sharing may have completed; verify before sending again.';
      }
      return false;
    } catch (_) {
      if (isCurrentRequest()) {
        shareErrorMessage.value = 'Unable to confirm report sharing. Check the report status before sending again.';
      }
      return false;
    } finally {
      if (!_disposed && !isClosed && revision == _shareRevision) {
        isSharingReport.value = false;
      }
    }
  }

  void toggleDiscussionHistory() {
    showDiscussionHistory.value = !showDiscussionHistory.value;
  }

  void setDiscussionHistoryVisible(bool visible) {
    showDiscussionHistory.value = visible;
  }

  void addDiscussionMessage(String text, {String senderName = 'Divya'}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    discussionMessages.add(
      DiscussionMessage(
        id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
        senderName: senderName,
        senderRole: 'Reviewing Engineer',
        text: trimmed,
        timestamp: DateTime.now(),
        isFromEngineer: false,
      ),
    );
    showDiscussionHistory.value = true;
    _replyTimer?.cancel();
    _replyTimer = Timer(AppConstants.engineerReplyDelay, () {
      if (!isClosed) {
        discussionMessages.add(
          DiscussionMessage(
            id: 'msg_reply_${DateTime.now().millisecondsSinceEpoch}',
            senderName: 'Divya',
            senderRole: 'Senior Crane & Rigging Specialist',
            text:
                'Received your note regarding "$trimmed". I have flagged this item on Sheet 3 of the lift plan package and notified the site lift supervisor.',
            timestamp: DateTime.now(),
            isFromEngineer: true,
          ),
        );
      }
    });
  }

  @override
  void onClose() {
    _disposed = true;
    ++_shareRevision;
    ++_engineerRevision;
    _engineerLookupFuture = null;
    for (final worker in _sessionWorkers) {
      worker.dispose();
    }
    _sessionWorkers.clear();
    _replyTimer?.cancel();
    super.onClose();
  }
}
