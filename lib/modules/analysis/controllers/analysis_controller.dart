import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import '../../../core/constants/app_constants.dart';
import '../../../data/models/anaiyzed_report_model.dart';
import '../../../data/models/document_item.dart';
import '../../../data/models/project_model.dart';
import '../../../data/models/source_document_model.dart';
import '../../../data/services/api_endpoint.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/section_data.dart';
import '../../workspace/controllers/workspace_controller.dart';

enum SourceUploadStatus { waitingForProject, uploading, uploaded, failed }

class AnalysisController extends GetxController {
  final WorkspaceController? _injectedWorkspace;
  final ApiService? _injectedApi;
  final SectionData? _injectedSession;
  final Duration _analyzeRequestTimeout;
  final Duration _observationTimeout;
  final Duration _pollInterval;
  final Duration _pollGetTimeout;

  AnalysisController({
    WorkspaceController? workspaceController,
    ApiService? apiService,
    SectionData? session,
    Duration? analyzeRequestTimeout,
    Duration? observationTimeout,
    Duration? pollInterval,
    Duration? pollGetTimeout,
    // Kept for constructor compatibility with any existing callers.
    List<Duration>? recoveryPollDelays,
  }) : _injectedWorkspace = workspaceController,
       _injectedApi = apiService,
       _injectedSession = session,
       _analyzeRequestTimeout =
           analyzeRequestTimeout ?? const Duration(minutes: 20),
       _observationTimeout = observationTimeout ?? const Duration(minutes: 25),
       _pollInterval = pollInterval ?? const Duration(seconds: 5),
       _pollGetTimeout = pollGetTimeout ?? const Duration(seconds: 20);

  final RxList<DocumentItem> selectedSourceDocs = <DocumentItem>[].obs;
  final Rx<DocumentItem?> selectedLiftPlanDoc = Rx<DocumentItem?>(null);
  final RxBool isPickingDocument = false.obs;
  final RxBool isSubmitting = false.obs;
  final RxBool isLoadingSources = false.obs;
  final RxString errorMessage = ''.obs;

  final RxDouble analysisProgress = 0.0.obs;
  final RxString analysisStatusMessage = 'Ready to analyze.'.obs;
  final RxInt elapsedSeconds = 0.obs;
  final RxBool isObservationDeadlineReached = false.obs;
  final RxBool hasNewReportsDuringWait = false.obs;

  final Map<String, AnalyzedReportModel> reportsByProject = {};
  final Rx<AnalyzedReportModel?> currentReport = Rx<AnalyzedReportModel?>(null);
  final Map<String, Uint8List> _fileBytes = {};

  // ── Generated Reports ────────────────────────────────────────────────────
  final RxList<AnalyzedReportModel> generatedReports =
      <AnalyzedReportModel>[].obs;
  final RxBool isLoadingReports = false.obs;
  final RxString reportsError = ''.obs;

  /// Per-project cache: projectId → list of reports (most-recent first).
  final Map<String, List<AnalyzedReportModel>> _reportsByProject = {};
  String? _lastFetchedReportsProjectId;
  bool _isFetchingReports = false;

  final RxMap<String, SourceUploadStatus> sourceUploadStatuses =
      <String, SourceUploadStatus>{}.obs;
  final RxMap<String, String> sourceUploadErrors = <String, String>{}.obs;
  final Set<String> _uploadingDocIds = <String>{};
  final RxSet<String> deletingSourceIds = <String>{}.obs;

  Worker? _activeProjectWorker;
  Worker? _newDocWorker;
  Timer? _elapsedTimer;
  Timer? _pollTimer;
  VoidCallback? _cancelActiveObservation;
  String? _lastFetchedProjectId;
  String? _currentFetchProjectId;

  bool _disposed = false;
  int _documentSequence = 0;
  int _reviewRevision = 0;
  int _activeAnalysisToken = 0;
  int _reportsFetchSeq = 0;
  int? _manualReportOpenedForToken;

  WorkspaceController? get _workspace {
    if (_injectedWorkspace != null) return _injectedWorkspace;
    return Get.isRegistered<WorkspaceController>()
        ? Get.find<WorkspaceController>()
        : null;
  }

  ApiService get _api {
    if (_injectedApi != null) return _injectedApi;
    return Get.find<ApiService>();
  }

  SectionData? get _session {
    if (_injectedSession != null) return _injectedSession;
    return Get.isRegistered<SectionData>() ? Get.find<SectionData>() : null;
  }

  /// Stable account/session key that ignores ordinary access-token refreshes.
  String _sessionIdentityKey() {
    final session = _session;
    if (session == null) return '';
    if (!session.isLoggedIn.value) return 'logged_out';
    return '${session.role.value?.name ?? ''}:'
        '${session.currentClient}:'
        '${session.currentEngineer}:'
        '${session.currentCompany}';
  }

  bool get isBusy => isPickingDocument.value || isSubmitting.value;

  String? get currentValidProjectId {
    final workspace = _workspace;
    if (workspace == null) return null;
    if (workspace.isNewDocumentSelected.value) return null;
    final id = workspace.activeProject.value?.id.trim();
    if (id == null || id.isEmpty) return null;
    return id;
  }

  SourceUploadStatus getSourceUploadStatus(String docId) {
    return sourceUploadStatuses[docId] ?? SourceUploadStatus.uploaded;
  }

  String? getSourceUploadError(String docId) {
    return sourceUploadErrors[docId];
  }

  bool isSourceDeleting(String docId) => deletingSourceIds.contains(docId);

  @override
  void onInit() {
    super.onInit();
    _setupProjectListeners();
  }

  void _setupProjectListeners() {
    final workspace = _workspace;
    if (workspace == null) return;
    _activeProjectWorker?.dispose();
    _newDocWorker?.dispose();

    _activeProjectWorker = ever<ProjectModel?>(
      workspace.activeProject,
      (_) => _onProjectOrReviewStateChanged(),
    );
    _newDocWorker = ever<bool>(
      workspace.isNewDocumentSelected,
      (_) => _onProjectOrReviewStateChanged(),
    );
  }

  void _onProjectOrReviewStateChanged() {
    if (_disposed) return;
    final projectId = currentValidProjectId;
    if (projectId != null && projectId.isNotEmpty) {
      // Auto-upload any waiting sources to the now active project
      uploadPendingSources(projectId: projectId);

      if (_lastFetchedProjectId != projectId) {
        _lastFetchedProjectId = projectId;
        fetchSources(projectId);
      }

      // Fetch reports for the newly active project (guard against redundant calls)
      if (_lastFetchedReportsProjectId != projectId) {
        // Show cached list immediately while fetching
        final cached = _reportsByProject[projectId];
        if (cached != null) {
          generatedReports.assignAll(cached);
        } else {
          generatedReports.clear();
        }
        unawaited(fetchGeneratedReports(projectId));
      }
    } else {
      _lastFetchedProjectId = null;
    }
  }

  /// Choose the initial tab once when the wizard mounts.
  /// Later manual tab selections remain under the user's control.
  void initializeOverviewTab({WorkspaceController? workspaceController}) {
    final workspace = workspaceController ?? _workspace;
    if (workspace == null) return;
    _setupProjectListeners();

    if (workspace.isNewDocumentSelected.value ||
        currentValidProjectId == null) {
      workspace.setOverviewTab(1); // 1: Source Documents
    } else {
      workspace.setOverviewTab(workspace.standardDocs.isEmpty ? 1 : 0);
    }

    final projectId = currentValidProjectId;
    if (projectId != null &&
        projectId.isNotEmpty &&
        _lastFetchedProjectId != projectId) {
      _lastFetchedProjectId = projectId;
      fetchSources(projectId);
    }
  }

  /// All selection changes are explicit; deselecting all never falls back
  /// silently to a different source.
  DocumentItem? get effectiveSourceDoc =>
      selectedSourceDocs.isEmpty ? null : selectedSourceDocs.first;

  Set<String> get selectedSourceIds =>
      selectedSourceDocs.map((document) => document.id).toSet();

  bool hasDocumentBytes(DocumentItem document) =>
      _fileBytes.containsKey(document.id);

  @visibleForTesting
  void seedDocumentBytesForTest(String docId, Uint8List bytes) {
    _fileBytes[docId] = bytes;
  }

  String? get analysisValidationError {
    if (selectedSourceDocs.isEmpty) return 'Select at least one reference PDF.';
    if (selectedSourceDocs.length > 10) {
      return 'Select at most 10 source PDFs per analysis.';
    }
    final plan = selectedLiftPlanDoc.value;
    if (plan == null) return 'Upload the document to review.';

    final hasUploading = selectedSourceDocs.any(
      (doc) => sourceUploadStatuses[doc.id] == SourceUploadStatus.uploading,
    );
    if (hasUploading) {
      return 'Please wait for source documents to finish uploading.';
    }

    final hasDeleting = selectedSourceDocs.any(
      (doc) => deletingSourceIds.contains(doc.id),
    );
    if (hasDeleting) {
      return 'Please wait for source document deletion to finish.';
    }

    final hasFailed = selectedSourceDocs.any(
      (doc) => sourceUploadStatuses[doc.id] == SourceUploadStatus.failed,
    );
    if (hasFailed) {
      return 'Some selected source documents failed to upload. Please retry or deselect them.';
    }

    if (!hasDocumentBytes(plan)) {
      return 'The document to review has no PDF contents. Please re-upload it.';
    }
    final planBytesLength = _fileBytes[plan.id]?.length ?? 0;
    if (planBytesLength > 25 * 1024 * 1024) {
      return 'The review PDF must be 25 MB or smaller.';
    }
    return null;
  }

  bool get canAnalyze =>
      !_disposed && !isBusy && analysisValidationError == null;

  void selectSourceDocument(DocumentItem document) {
    if (_disposed || isBusy) return;
    _selectDocument(document, isStandard: true);
  }

  void toggleSourceDocument(DocumentItem document) {
    if (_disposed || isBusy) return;
    if (selectedSourceDocs.any((doc) => doc.id == document.id)) {
      selectedSourceDocs.removeWhere((doc) => doc.id == document.id);
      _notifySourceSelection();
    } else {
      _selectDocument(document, isStandard: true);
    }
    errorMessage.value = '';
  }

  void selectAllSources() {
    if (_disposed || isBusy) return;
    selectedSourceDocs.assignAll(
      _workspace?.standardDocs.toList() ?? <DocumentItem>[],
    );
    errorMessage.value = '';
    _notifySourceSelection();
  }

  void _notifySourceSelection() {
    if (selectedSourceDocs.isEmpty) {
      _workspace?.onSourceDocRemoved();
    } else {
      _workspace?.onSourceDocSelected();
    }
  }

  void selectLiftPlanDocument(DocumentItem document) {
    if (_disposed || isBusy) return;
    _selectDocument(document, isStandard: false);
  }

  void _selectDocument(DocumentItem document, {required bool isStandard}) {
    errorMessage.value = '';
    if (isStandard) {
      if (!selectedSourceDocs.any((doc) => doc.id == document.id)) {
        selectedSourceDocs.add(document);
      }
      _notifySourceSelection();
    } else {
      selectedLiftPlanDoc.value = document;
      _workspace?.onLiftPlanDocSelected();
    }
  }

  void removeSourceDocument() {
    if (_disposed || isBusy) return;
    selectedSourceDocs.clear();
    errorMessage.value = '';
    _workspace?.onSourceDocRemoved();
  }

  void removeLiftPlanDocument() {
    if (_disposed || isBusy) return;
    selectedLiftPlanDoc.value = null;
    errorMessage.value = '';
    _workspace?.onLiftPlanDocRemoved();
  }

  /// Deletes a source from the list, byte cache and explicit selection together.
  void removeStandardDocument(DocumentItem document) {
    if (_disposed || isBusy) return;
    _fileBytes.remove(document.id);
    sourceUploadStatuses.remove(document.id);
    sourceUploadErrors.remove(document.id);
    _uploadingDocIds.remove(document.id);
    deletingSourceIds.remove(document.id);
    selectedSourceDocs.removeWhere((doc) => doc.id == document.id);
    _workspace?.removeStandardDoc(document);
    errorMessage.value = '';
    _notifySourceSelection();
  }

  Future<bool> deleteSourceDocument(DocumentItem doc) async {
    if (_disposed) return false;
    final status = getSourceUploadStatus(doc.id);
    final projectId = currentValidProjectId;

    // Local files or files waiting for project: remove locally without calling server DELETE.
    if (status == SourceUploadStatus.waitingForProject ||
        projectId == null ||
        projectId.isEmpty ||
        doc.id.startsWith('doc_picked_') ||
        doc.id.startsWith('doc_source_') ||
        doc.id.startsWith('doc_temp_')) {
      removeStandardDocument(doc);
      return true;
    }

    if (deletingSourceIds.contains(doc.id)) return false;
    deletingSourceIds.add(doc.id);
    errorMessage.value = '';

    try {
      await _api.delete(
        ApiEndpoint.deleteSourceDocumet(id: doc.id, projectId: projectId),
      );
      if (_disposed) return false;
      removeStandardDocument(doc);
      return true;
    } catch (error) {
      if (!_disposed) {
        errorMessage.value = error is ApiException
            ? error.message
            : 'Failed to delete the source document.';
      }
      return false;
    } finally {
      deletingSourceIds.remove(doc.id);
    }
  }

  /// Returns an error for the UI to display. Cancellation returns null.
  Future<String?> pickDocument({required bool isStandard}) async {
    if (_disposed) return 'The analysis controller is no longer available.';
    if (isBusy) return 'Please wait until the current operation finishes.';
    final revision = _reviewRevision;
    isPickingDocument.value = true;
    errorMessage.value = '';
    try {
      // file_picker v13: pickFiles() is multi-select; pickFile() is single.
      final List<PlatformFile> files;
      if (isStandard) {
        files = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf'],
        );
      } else {
        final file = await FilePicker.pickFile(
          type: FileType.custom,
          allowedExtensions: ['pdf'],
        );
        files = file == null ? <PlatformFile>[] : [file];
      }
      if (_disposed || revision != _reviewRevision || files.isEmpty) {
        return null;
      }
      final pending = <({DocumentItem document, Uint8List bytes})>[];
      final errors = <String>[];
      for (final file in files) {
        try {
          if (!file.name.toLowerCase().endsWith('.pdf')) {
            errors.add('${file.name}: PDF files only.');
            continue;
          }
          final size = await file.xFile.length();
          if (size > AppConstants.maxFileSizeBytes) {
            errors.add('${file.name}: $_sizeLimitMessage');
            continue;
          }
          final bytes = await file.xFile.readAsBytes();
          if (_disposed || revision != _reviewRevision) return null;
          if (bytes.isEmpty || bytes.length > AppConstants.maxFileSizeBytes) {
            errors.add('${file.name}: empty or exceeds the file-size limit.');
            continue;
          }
          final now = DateTime.now();
          pending.add((
            document: DocumentItem(
              id: 'doc_picked_${now.microsecondsSinceEpoch}_${_documentSequence++}',
              fileName: file.name,
              extension: 'PDF',
              sizeString: _formatFileSize(bytes.length),
              description: isStandard
                  ? 'Reference PDF uploaded by user'
                  : 'Document to review',
              isReferenceStandard: isStandard,
              uploadedAt: now,
            ),
            bytes: bytes,
          ));
        } catch (_) {
          errors.add('${file.name}: could not read this PDF.');
        }
      }
      if (_disposed || revision != _reviewRevision) return null;
      final addedDocIds = <String>[];
      for (final input in pending) {
        final document = input.document;
        _fileBytes[document.id] = input.bytes;
        if (isStandard) {
          _workspace?.addCustomStandardDoc(document);
          addedDocIds.add(document.id);
        } else {
          _workspace?.addCustomLiftPlanDoc(document);
        }
        // Every successfully uploaded source is selected by default.
        _selectDocument(document, isStandard: isStandard);
      }

      if (isStandard && addedDocIds.isNotEmpty) {
        final projectId = currentValidProjectId;
        if (projectId != null && projectId.isNotEmpty) {
          for (final id in addedDocIds) {
            sourceUploadStatuses[id] = SourceUploadStatus.uploading;
          }
          unawaited(
            uploadSources(projectId: projectId, specificDocIds: addedDocIds),
          );
        } else {
          for (final id in addedDocIds) {
            sourceUploadStatuses[id] = SourceUploadStatus.waitingForProject;
          }
        }
      }

      return errors.isEmpty ? null : _pickError(errors.join('\n'));
    } catch (_) {
      if (_disposed || revision != _reviewRevision) return null;
      return _pickError('Could not select the document. Please try again.');
    } finally {
      if (!_disposed) isPickingDocument.value = false;
    }
  }

  Future<bool> uploadPendingSources({required String projectId}) {
    return uploadSources(projectId: projectId);
  }

  Future<bool> uploadSources({
    required String projectId,
    List<String>? specificDocIds,
  }) async {
    if (_disposed || projectId.trim().isEmpty) return false;
    final workspace = _workspace;
    if (workspace == null) return false;
    final revision = _reviewRevision;

    final candidates = workspace.standardDocs.where((doc) {
      if (!_fileBytes.containsKey(doc.id)) return false;
      if (_uploadingDocIds.contains(doc.id)) return false;
      if (specificDocIds != null) {
        return specificDocIds.contains(doc.id);
      }
      final status = getSourceUploadStatus(doc.id);
      return status == SourceUploadStatus.waitingForProject ||
          status == SourceUploadStatus.failed;
    }).toList();

    if (candidates.isEmpty) return true;

    final uploadBatch = <DocumentItem>[];
    final multipartFiles = <MultipartFile>[];

    for (final doc in candidates) {
      final bytes = _fileBytes[doc.id];
      if (bytes == null || bytes.isEmpty) continue;
      _uploadingDocIds.add(doc.id);
      sourceUploadStatuses[doc.id] = SourceUploadStatus.uploading;
      sourceUploadErrors.remove(doc.id);

      multipartFiles.add(
        MultipartFile(
          bytes,
          filename: doc.fileName,
          contentType: 'application/pdf',
        ),
      );
      uploadBatch.add(doc);
    }

    if (uploadBatch.isEmpty) return true;

    try {
      final response = await _api.postFormData(
        ApiEndpoint.postSourceDocumet,
        fields: {'projectId': projectId, 'documents': multipartFiles},
      );

      // If review reset or project changed or disposed while uploading, ignore stale response
      if (_disposed ||
          _reviewRevision != revision ||
          currentValidProjectId != projectId) {
        return false;
      }

      dynamic data = response is Map ? response['data'] : response;
      final returnedModels = <SourceDocumentModel>[];
      if (data is List) {
        for (final item in data) {
          if (item is Map) {
            try {
              returnedModels.add(
                SourceDocumentModel.fromJson(Map<String, dynamic>.from(item)),
              );
            } catch (_) {}
          }
        }
      }

      final remainingModels = List<SourceDocumentModel>.from(returnedModels);

      for (final localDoc in uploadBatch) {
        final localBytes = _fileBytes[localDoc.id];
        int modelIdx = remainingModels.indexWhere(
          (m) =>
              m.name == localDoc.fileName &&
              (localBytes != null && m.fileSize == localBytes.length),
        );
        if (modelIdx == -1) {
          modelIdx = remainingModels.indexWhere(
            (m) => m.name == localDoc.fileName,
          );
        }

        if (modelIdx != -1) {
          final serverModel = remainingModels.removeAt(modelIdx);
          final oldId = localDoc.id;
          final newId = serverModel.id;

          if (oldId != newId) {
            final bytes = _fileBytes.remove(oldId);
            if (bytes != null) _fileBytes[newId] = bytes;
            sourceUploadStatuses.remove(oldId);
            sourceUploadErrors.remove(oldId);
          }
          sourceUploadStatuses[newId] = SourceUploadStatus.uploaded;
          sourceUploadErrors.remove(newId);

          final reconciled = localDoc.copyWith(
            id: newId,
            fileName: serverModel.name,
            extension: serverModel.documentType,
            sizeString: serverModel.formattedFileSize,
            uploadedAt: serverModel.uploadedAt,
          );

          final wsIdx = workspace.standardDocs.indexWhere((d) => d.id == oldId);
          if (wsIdx != -1) {
            workspace.standardDocs[wsIdx] = reconciled;
          }

          final selIdx = selectedSourceDocs.indexWhere((d) => d.id == oldId);
          if (selIdx != -1) {
            selectedSourceDocs[selIdx] = reconciled;
          }
        } else {
          sourceUploadStatuses[localDoc.id] = SourceUploadStatus.uploaded;
          sourceUploadErrors.remove(localDoc.id);
        }
      }

      _notifySourceSelection();
      return true;
    } catch (error) {
      if (_disposed || _reviewRevision != revision) return false;
      final errorMsg = error is ApiException
          ? error.message
          : 'Upload failed. Please retry.';
      for (final doc in uploadBatch) {
        sourceUploadStatuses[doc.id] = SourceUploadStatus.failed;
        sourceUploadErrors[doc.id] = errorMsg;
      }
      return false;
    } finally {
      for (final doc in uploadBatch) {
        _uploadingDocIds.remove(doc.id);
      }
    }
  }

  Future<void> retrySourceUpload(DocumentItem doc) async {
    final projectId = currentValidProjectId;
    if (projectId == null || projectId.isEmpty) {
      sourceUploadStatuses[doc.id] = SourceUploadStatus.waitingForProject;
      sourceUploadErrors.remove(doc.id);
      return;
    }
    await uploadSources(projectId: projectId, specificDocIds: [doc.id]);
  }

  Future<void> fetchSources(String projectId) async {
    if (_disposed || projectId.trim().isEmpty) return;
    final revision = _reviewRevision;
    _currentFetchProjectId = projectId;
    isLoadingSources.value = true;

    try {
      final response = await _api.get(
        ApiEndpoint.getSourceDocumet(id: projectId),
      );
      if (_disposed ||
          _reviewRevision != revision ||
          _currentFetchProjectId != projectId ||
          currentValidProjectId != projectId) {
        return;
      }

      dynamic data = response is Map ? response['data'] : response;
      final fetchedModels = <SourceDocumentModel>[];
      if (data is List) {
        for (final item in data) {
          if (item is Map) {
            try {
              fetchedModels.add(
                SourceDocumentModel.fromJson(Map<String, dynamic>.from(item)),
              );
            } catch (_) {}
          }
        }
      }

      if (_disposed ||
          _reviewRevision != revision ||
          _currentFetchProjectId != projectId ||
          currentValidProjectId != projectId) {
        return;
      }

      final serverDocs = fetchedModels.map((model) {
        sourceUploadStatuses[model.id] = SourceUploadStatus.uploaded;
        sourceUploadErrors.remove(model.id);

        if (model.documentURL.isNotEmpty && !_fileBytes.containsKey(model.id)) {
          unawaited(
            _fetchDocumentBytesIfPossible(
              model.id,
              model.documentURL,
              revision: revision,
              targetProjectId: projectId,
            ),
          );
        }

        return DocumentItem(
          id: model.id,
          fileName: model.name,
          extension: model.documentType,
          sizeString: model.formattedFileSize,
          description: 'Reference PDF for ${model.projectId}',
          isReferenceStandard: true,
          uploadedAt: model.uploadedAt,
        );
      }).toList();

      final workspace = _workspace;
      if (workspace != null) {
        // Retain pending local items (in-progress uploads or waiting/failed)
        final pending = workspace.standardDocs.where((doc) {
          final st = getSourceUploadStatus(doc.id);
          return st == SourceUploadStatus.uploading ||
              st == SourceUploadStatus.waitingForProject ||
              st == SourceUploadStatus.failed;
        }).toList();

        final combined = <DocumentItem>[...pending];
        for (final doc in serverDocs) {
          if (!combined.any((d) => d.id == doc.id)) {
            combined.add(doc);
          }
        }

        workspace.standardDocs.assignAll(combined);

        for (final doc in serverDocs) {
          if (!selectedSourceDocs.any((d) => d.id == doc.id)) {
            selectedSourceDocs.add(doc);
          }
        }
        _notifySourceSelection();
      }
    } catch (_) {
      // Gracefully ignore fetch errors
    } finally {
      if (!_disposed &&
          _reviewRevision == revision &&
          _currentFetchProjectId == projectId) {
        isLoadingSources.value = false;
      }
    }
  }

  // ── Generated Reports ────────────────────────────────────────────────────

  bool _isSameReport(AnalyzedReportModel a, AnalyzedReportModel b) {
    final aId = a.id?.trim() ?? '';
    final bId = b.id?.trim() ?? '';
    if (aId.isNotEmpty && bId.isNotEmpty) {
      return aId == bId;
    }
    if (aId.isNotEmpty || bId.isNotEmpty) {
      return false;
    }
    return a.projectId == b.projectId &&
        a.documentName == b.documentName &&
        a.contentName == b.contentName &&
        a.reportMarkdown == b.reportMarkdown;
  }

  List<AnalyzedReportModel> _parseSavedReportsList(
    dynamic response, {
    required String projectId,
  }) {
    if (response is Map && response['success'] == false) {
      final msg = response['message']?.toString().trim() ?? '';
      throw ApiException(
        msg.isNotEmpty ? msg : 'Failed to load saved reports.',
      );
    }

    final dynamic rawData = response is Map
        ? (response['data'] ?? response)
        : response;
    if (rawData is! List) {
      throw const FormatException(
        'Saved reports response did not contain a list of reports.',
      );
    }

    final items = <AnalyzedReportModel>[];
    int parseFailures = 0;
    for (final item in rawData) {
      if (item is! Map) {
        parseFailures++;
        continue;
      }
      try {
        final parsed = AnalyzedReportModel.fromJson(
          Map<String, dynamic>.from(item),
          expectedProjectId: projectId,
        );
        if (!items.any((existing) => _isSameReport(existing, parsed))) {
          items.add(parsed);
        }
      } catch (_) {
        parseFailures++;
      }
    }

    if (parseFailures > 0 && items.isEmpty && rawData.isNotEmpty) {
      throw const FormatException(
        'Saved reports could not be parsed from the server response.',
      );
    }
    return items;
  }

  List<AnalyzedReportModel> _mergeWithCachedReports(
    String projectId,
    List<AnalyzedReportModel> serverItems,
  ) {
    final merged = List<AnalyzedReportModel>.from(serverItems);
    final existing = <AnalyzedReportModel>[
      ...?_reportsByProject[projectId],
      if (reportsByProject[projectId] != null) reportsByProject[projectId]!,
    ];
    for (final local in existing) {
      final alreadyPresent = merged.any((r) => _isSameReport(r, local));
      if (!alreadyPresent) {
        merged.insert(0, local);
      }
    }
    return merged;
  }

  Future<void> fetchGeneratedReports(
    String projectId, {
    bool force = false,
  }) async {
    if (_disposed || projectId.trim().isEmpty) return;
    if (!force &&
        _isFetchingReports &&
        _lastFetchedReportsProjectId == projectId) {
      return;
    }

    final revision = _reviewRevision;
    final sessionKey = _sessionIdentityKey();
    final fetchSeq = ++_reportsFetchSeq;
    _lastFetchedReportsProjectId = projectId;
    _isFetchingReports = true;
    isLoadingReports.value = true;
    reportsError.value = '';

    try {
      final response = await _api.get(
        ApiEndpoint.getGeneratedReport(projectId: projectId),
        timeout: _pollGetTimeout,
      );

      if (_disposed ||
          fetchSeq != _reportsFetchSeq ||
          _reviewRevision != revision ||
          currentValidProjectId != projectId ||
          _sessionIdentityKey() != sessionKey) {
        return;
      }

      final items = _parseSavedReportsList(response, projectId: projectId);
      final merged = _mergeWithCachedReports(projectId, items);

      _reportsByProject[projectId] = merged;
      generatedReports.assignAll(merged);
      _workspace?.generatedReports.assignAll(merged);
      reportsError.value = '';
    } catch (error) {
      if (!_disposed &&
          fetchSeq == _reportsFetchSeq &&
          _reviewRevision == revision &&
          currentValidProjectId == projectId &&
          _sessionIdentityKey() == sessionKey) {
        reportsError.value = error is ApiException
            ? error.message
            : error
                  .toString()
                  .replaceFirst('Exception: ', '')
                  .replaceFirst('FormatException: ', '');
      }
    } finally {
      if (!_disposed &&
          fetchSeq == _reportsFetchSeq &&
          _reviewRevision == revision &&
          _lastFetchedReportsProjectId == projectId) {
        isLoadingReports.value = false;
        _isFetchingReports = false;
      }
    }
  }

  Future<void> _fetchDocumentBytesIfPossible(
    String docId,
    String url, {
    int? revision,
    String? targetProjectId,
  }) async {
    final opRevision = revision ?? _reviewRevision;
    if (_disposed || _fileBytes.containsKey(docId) || url.trim().isEmpty) {
      return;
    }
    try {
      final uri = Uri.tryParse(url.trim());
      if (uri != null && uri.hasScheme) {
        final res = await http.get(uri).timeout(const Duration(seconds: 15));
        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          if (!_disposed &&
              _reviewRevision == opRevision &&
              (targetProjectId == null ||
                  currentValidProjectId == targetProjectId)) {
            _fileBytes[docId] = res.bodyBytes;
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _refreshBaselineBeforeSubmit({
    required String projectId,
    required bool Function() isCurrent,
  }) async {
    try {
      final response = await _api.get(
        ApiEndpoint.getGeneratedReport(projectId: projectId),
        timeout: _pollGetTimeout,
      );
      if (!isCurrent()) return;
      final items = _parseSavedReportsList(response, projectId: projectId);
      final merged = _mergeWithCachedReports(projectId, items);
      _reportsByProject[projectId] = merged;
      generatedReports.assignAll(merged);
      _workspace?.generatedReports.assignAll(merged);
    } catch (_) {
      // Non-fatal: fall back to existing local known IDs if baseline GET fails.
    }
  }

  void _stopObservationTimers() {
    _elapsedTimer?.cancel();
    _elapsedTimer = null;
    _pollTimer?.cancel();
    _pollTimer = null;
    final cancel = _cancelActiveObservation;
    _cancelActiveObservation = null;
    cancel?.call();
  }

  Future<bool> analyze({
    required String projectId,
    required String projectName,
  }) async {
    if (_disposed || isBusy) return false;
    final revision = _reviewRevision;
    final analysisToken = ++_activeAnalysisToken;
    final sessionKey = _sessionIdentityKey();

    bool isOperationCurrent() =>
        !_disposed &&
        _activeAnalysisToken == analysisToken &&
        _reviewRevision == revision &&
        currentValidProjectId == projectId &&
        _sessionIdentityKey() == sessionKey;

    _stopObservationTimers();
    isSubmitting.value = true;
    isObservationDeadlineReached.value = false;
    hasNewReportsDuringWait.value = false;
    elapsedSeconds.value = 0;
    errorMessage.value = '';

    try {
      // If there are documents waiting for project or uploading, ensure they are uploaded
      final pendingToUpload = selectedSourceDocs.where((doc) {
        final st = getSourceUploadStatus(doc.id);
        return st == SourceUploadStatus.waitingForProject ||
            st == SourceUploadStatus.uploading;
      }).toList();

      if (pendingToUpload.isNotEmpty) {
        analysisProgress.value = 0.0;
        analysisStatusMessage.value = 'Uploading pending source documents...';
        final ok = await uploadPendingSources(projectId: projectId);
        if (!ok || !isOperationCurrent()) {
          if (!_disposed && _activeAnalysisToken == analysisToken) {
            errorMessage.value = 'Some source documents failed to upload. Please retry or deselect them.';
          }
          return false;
        }
      }

      final validationError = analysisValidationError;
      if (_disposed || isPickingDocument.value || validationError != null) {
        if (!_disposed && _activeAnalysisToken == analysisToken) {
          errorMessage.value =
              validationError ??
              'Please wait until the current operation finishes.';
        }
        return false;
      }

      // Collect ONLY selected source documents whose uploads have SUCCEEDED
      final validUploadedSources = selectedSourceDocs.where((doc) {
        final st = getSourceUploadStatus(doc.id);
        return st == SourceUploadStatus.uploaded && doc.id.trim().isNotEmpty;
      }).toList();

      if (validUploadedSources.isEmpty) {
        errorMessage.value = 'Select at least one uploaded reference document.';
        return false;
      }

      final sourceIds = validUploadedSources
          .map((doc) => doc.id.trim())
          .toList();

      final plan = selectedLiftPlanDoc.value!;
      final planBytes = _fileBytes[plan.id];
      if (planBytes == null || planBytes.isEmpty) {
        errorMessage.value = 'Please re-upload the document to review.';
        return false;
      }

      analysisProgress.value = 0.0;
      analysisStatusMessage.value =
          'Analyzing document against selected references...';

      await _refreshBaselineBeforeSubmit(
        projectId: projectId,
        isCurrent: isOperationCurrent,
      );
      if (!isOperationCurrent()) return false;

      final knownIdsBefore = <String>{
        ...(_reportsByProject[projectId] ?? generatedReports)
            .map((r) => r.id?.trim() ?? '')
            .where((id) => id.isNotEmpty),
      };

      final reviewMultipart = MultipartFile(
        planBytes,
        filename: plan.fileName,
        contentType: 'application/pdf',
      );

      final endpoint = ApiEndpoint.documentAnalyze(projectId: projectId);
      final outcome = Completer<bool>();
      String? expectedSavedReportId;
      bool postTimedOutOrDisconnected = false;
      bool isPollingInFlight = false;
      bool switchedTabForNewReports = false;

      void finish(bool accepted) {
        if (!outcome.isCompleted) {
          _cancelActiveObservation = null;
          _stopObservationTimers();
          outcome.complete(accepted);
        }
      }

      _cancelActiveObservation = () {
        if (!outcome.isCompleted) {
          outcome.complete(false);
        }
      };

      _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!isOperationCurrent()) {
          finish(false);
          return;
        }
        elapsedSeconds.value += 1;
      });

      Future<void> pollOnce() async {
        if (outcome.isCompleted || !isOperationCurrent()) {
          if (!isOperationCurrent()) finish(false);
          return;
        }
        if (isPollingInFlight) return;
        isPollingInFlight = true;
        try {
          final response = await _api.get(
            ApiEndpoint.getGeneratedReport(projectId: projectId),
            timeout: _pollGetTimeout,
          );
          if (outcome.isCompleted || !isOperationCurrent()) return;

          final fetched = _parseSavedReportsList(
            response,
            projectId: projectId,
          );
          final merged = _mergeWithCachedReports(projectId, fetched);

          _reportsByProject[projectId] = merged;
          generatedReports.assignAll(merged);
          _workspace?.generatedReports.assignAll(merged);
          reportsError.value = '';

          // 1. Exact saved report ID correlation (from POST response)
          if (expectedSavedReportId != null) {
            final match = fetched.where((r) {
              return (r.id?.trim() ?? '') == expectedSavedReportId &&
                  r.hasSubstantiveContent;
            }).toList();
            if (match.isNotEmpty) {
              final accepted = _commitCompletedReport(
                projectId: projectId,
                report: match.first,
                analysisToken: analysisToken,
                revision: revision,
                sessionKey: sessionKey,
                triggerRefresh: false,
              );
              finish(accepted);
              return;
            }
          }

          // 2. When POST has not supplied a saved ID, surface newly visible
          // entries without guessing which one to open.
          final newSaved = fetched.where((r) {
            final id = r.id?.trim() ?? '';
            return id.isNotEmpty &&
                !knownIdsBefore.contains(id) &&
                r.hasSubstantiveContent;
          }).toList();

          if (newSaved.isNotEmpty) {
            hasNewReportsDuringWait.value = true;
            if (!switchedTabForNewReports) {
              switchedTabForNewReports = true;
              _workspace?.setOverviewTab(0);
            }
            if (postTimedOutOrDisconnected && expectedSavedReportId == null) {
              analysisStatusMessage.value = 'New saved report(s) are available in Generated Reports. Select a report to open it.';
            }
          }
        } catch (error) {
          if (outcome.isCompleted || !isOperationCurrent()) return;
          reportsError.value = error is ApiException
              ? error.message
              : 'Could not refresh saved reports.';
        } finally {
          isPollingInFlight = false;
        }
      }

      if (_pollInterval > Duration.zero) {
        _pollTimer = Timer.periodic(_pollInterval, (_) {
          unawaited(pollOnce());
        });
      }

      final deadlineTimer = Timer(_observationTimeout, () {
        if (outcome.isCompleted || !isOperationCurrent()) return;
        isObservationDeadlineReached.value = true;
        analysisStatusMessage.value =
            'Result not confirmed within ${_observationTimeout.inMinutes} minutes. '
            'Check Generated Reports before retrying.';
        finish(false);
      });

      // Dispatch the single analysis POST (never retried automatically).
      unawaited(() async {
        try {
          final response = await _api.postFormData(
            endpoint,
            fields: {
              'document': reviewMultipart,
              'sourceDocumentIds': jsonEncode(sourceIds),
            },
            timeout: _analyzeRequestTimeout,
          );
          if (outcome.isCompleted || !isOperationCurrent()) {
            if (!isOperationCurrent()) finish(false);
            return;
          }

          if (response is! Map) {
            throw const ApiException(
              'Invalid response received from document analysis.',
            );
          }
          if (response['success'] == false) {
            final msg = response['message']?.toString().trim() ?? '';
            throw ApiException(
              msg.isNotEmpty ? msg : 'Document analysis failed.',
            );
          }

          final dynamic data = response['data'] ?? response;
          if (data is! Map) {
            throw const ApiException(
              'Document analysis data is missing in the response.',
            );
          }

          final reportMap = Map<String, dynamic>.from(data);
          final report = AnalyzedReportModel.fromJson(
            reportMap,
            expectedProjectId: projectId,
          );

          if (report.id != null && report.id!.trim().isNotEmpty) {
            expectedSavedReportId = report.id!.trim();
          }

          if (report.hasSubstantiveContent) {
            final accepted = _commitCompletedReport(
              projectId: projectId,
              report: report,
              analysisToken: analysisToken,
              revision: revision,
              sessionKey: sessionKey,
              triggerRefresh: true,
            );
            finish(accepted);
            return;
          }

          // POST returned a saved ID without full markdown yet; keep observing.
          if (expectedSavedReportId != null) {
            analysisStatusMessage.value =
                'Analysis accepted. Waiting for saved report...';
            unawaited(pollOnce());
            return;
          }

          throw const ApiException(
            'Analysis completed, but the generated report content was empty or unfinished.',
          );
        } catch (error) {
          if (outcome.isCompleted || !isOperationCurrent()) {
            if (!isOperationCurrent()) finish(false);
            return;
          }

          if (_isRecoverablePostError(error)) {
            postTimedOutOrDisconnected = true;
            analysisStatusMessage.value = 'Connection interrupted or timed out. Checking saved reports for your result...';
            unawaited(pollOnce());
            return;
          }

          errorMessage.value = error is ApiException
              ? error.message
              : error
                    .toString()
                    .replaceFirst('Exception: ', '')
                    .replaceFirst('FormatException: ', '');
          analysisStatusMessage.value = 'Analysis failed. You can try again.';
          finish(false);
        }
      }());

      try {
        return await outcome.future;
      } finally {
        deadlineTimer.cancel();
        _stopObservationTimers();
      }
    } catch (error) {
      if (!_disposed && _activeAnalysisToken == analysisToken) {
        errorMessage.value = error is ApiException
            ? error.message
            : error
                  .toString()
                  .replaceFirst('Exception: ', '')
                  .replaceFirst('FormatException: ', '');
        analysisStatusMessage.value = 'Analysis failed. You can try again.';
      }
      return false;
    } finally {
      _stopObservationTimers();
      if (!_disposed && _activeAnalysisToken == analysisToken) {
        isSubmitting.value = false;
      }
    }
  }

  bool _commitCompletedReport({
    required String projectId,
    required AnalyzedReportModel report,
    required int analysisToken,
    required int revision,
    required String sessionKey,
    required bool triggerRefresh,
  }) {
    final workspace = _workspace;
    final isCurrent =
        !_disposed &&
        _activeAnalysisToken == analysisToken &&
        _reviewRevision == revision &&
        currentValidProjectId == projectId &&
        _sessionIdentityKey() == sessionKey &&
        workspace != null &&
        report.hasSubstantiveContent;

    if (!isCurrent) {
      return false;
    }

    // 1. Set currentReport unless user explicitly opened another saved report.
    final userOpenedManually = _manualReportOpenedForToken == analysisToken;
    if (!userOpenedManually) {
      currentReport.value = report;
    }

    // 2. Update project caches and both Generated Reports lists.
    reportsByProject[projectId] = report;
    final cached = List<AnalyzedReportModel>.from(
      _reportsByProject[projectId] ?? const <AnalyzedReportModel>[],
    );
    if (!cached.any((r) => _isSameReport(r, report))) {
      cached.insert(0, report);
      _reportsByProject[projectId] = cached;
    }
    if (!generatedReports.any((r) => _isSameReport(r, report))) {
      generatedReports.insert(0, report);
    }

    // 3. Clear loading before opening the report view.
    isSubmitting.value = false;
    isObservationDeadlineReached.value = false;
    analysisProgress.value = 1.0;
    analysisStatusMessage.value = 'Analysis complete.';

    // 4. Select/open the report view unless user explicitly opened a saved report.
    if (!userOpenedManually) {
      workspace.onReportReceived(report);
    } else {
      if (!workspace.generatedReports.any((r) => _isSameReport(r, report))) {
        workspace.generatedReports.insert(0, report);
      }
      workspace.projectsWithReport.add(projectId);
    }

    if (triggerRefresh) {
      unawaited(fetchGeneratedReports(projectId, force: true));
    }
    return true;
  }

  bool _isRecoverablePostError(Object error) {
    if (error is TimeoutException) return true;
    if (error is ApiException) {
      if (error.isTimeout || error.isConnectionError) return true;
      final code = error.statusCode;
      return code == null ||
          code == 408 ||
          code == 502 ||
          code == 503 ||
          code == 504;
    }
    return false;
  }

  void openReport(AnalyzedReportModel report) {
    if (_disposed || isPickingDocument.value) return;
    if (!report.hasSubstantiveContent) {
      errorMessage.value = 'This report has no substantive content to display.';
      return;
    }
    if (isSubmitting.value) {
      _manualReportOpenedForToken = _activeAnalysisToken;
    }
    reportsByProject[report.projectId] = report;
    currentReport.value = report;
    _workspace?.setWorkspaceView(WorkspaceView.report);
  }

  void switchToProject(String projectId) {
    _reviewRevision++;
    _reportsFetchSeq++;
    _activeAnalysisToken++;
    _manualReportOpenedForToken = null;
    _stopObservationTimers();
    _lastFetchedProjectId = projectId;
    _currentFetchProjectId = projectId;

    isSubmitting.value = false;
    isPickingDocument.value = false;
    isObservationDeadlineReached.value = false;
    hasNewReportsDuringWait.value = false;
    elapsedSeconds.value = 0;

    selectedSourceDocs.clear();
    selectedLiftPlanDoc.value = null;
    _fileBytes.clear();
    sourceUploadStatuses.clear();
    sourceUploadErrors.clear();
    _uploadingDocIds.clear();
    deletingSourceIds.clear();

    errorMessage.value = '';
    analysisProgress.value = 0.0;
    analysisStatusMessage.value = 'Ready to analyze.';

    currentReport.value = reportsByProject[projectId];
    fetchSources(projectId);

    // Load cached reports immediately, then refresh from server.
    final cached = _reportsByProject[projectId];
    if (cached != null) {
      generatedReports.assignAll(cached);
    } else {
      generatedReports.clear();
    }
    _lastFetchedReportsProjectId = null; // force fresh fetch
    unawaited(fetchGeneratedReports(projectId, force: true));
  }

  void clearForNewReview({bool notifyWorkspace = true}) {
    _reviewRevision++;
    _reportsFetchSeq++;
    _activeAnalysisToken++;
    _manualReportOpenedForToken = null;
    _stopObservationTimers();
    _lastFetchedProjectId = null;
    _currentFetchProjectId = null;

    isLoadingSources.value = false;
    isSubmitting.value = false;
    isPickingDocument.value = false;
    isObservationDeadlineReached.value = false;
    hasNewReportsDuringWait.value = false;
    elapsedSeconds.value = 0;

    selectedSourceDocs.clear();
    selectedLiftPlanDoc.value = null;
    _fileBytes.clear();
    sourceUploadStatuses.clear();
    sourceUploadErrors.clear();
    _uploadingDocIds.clear();
    deletingSourceIds.clear();

    currentReport.value = null;
    errorMessage.value = '';
    analysisProgress.value = 0.0;
    analysisStatusMessage.value = 'Ready to analyze.';

    // Clear the display list (do NOT clear per-project cache).
    generatedReports.clear();
    _lastFetchedReportsProjectId = null;
    isLoadingReports.value = false;
    reportsError.value = '';

    if (notifyWorkspace) {
      final workspace = _workspace;
      if (workspace != null) {
        workspace.activeProject.value = null;
        workspace.isNewDocumentSelected.value = true;
        workspace.wizardStep.value = 1;
        workspace.overviewTabIndex.value = 1;
        workspace.standardDocs.clear();
        workspace.generatedReports.clear();
        workspace.setWorkspaceView(WorkspaceView.wizard);
      }
    }
  }

  String _pickError(String message) {
    errorMessage.value = message;
    return message;
  }

  String get _sizeLimitMessage =>
      'Each PDF must be ${_formatFileSize(AppConstants.maxFileSizeBytes)} or smaller.';

  String _formatFileSize(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).toStringAsFixed(1)} KB';

  @override
  void onClose() {
    _disposed = true;
    _activeAnalysisToken++;
    _stopObservationTimers();
    _activeProjectWorker?.dispose();
    _newDocWorker?.dispose();
    _fileBytes.clear();
    sourceUploadStatuses.clear();
    sourceUploadErrors.clear();
    _uploadingDocIds.clear();
    deletingSourceIds.clear();
    super.onClose();
  }
}
