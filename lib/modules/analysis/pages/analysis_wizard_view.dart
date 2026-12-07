import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/widgets/dashed_border_container.dart';
import '../../../data/models/anaiyzed_report_model.dart';
import '../../../data/models/document_item.dart';
import '../../../data/models/project_model.dart';
import '../../workspace/controllers/workspace_controller.dart';
import '../../workspace/widgets/new_project_dialog.dart';
import '../controllers/analysis_controller.dart';

class AnalysisWizardView extends StatefulWidget {
  final WorkspaceController? workspaceCtrl;
  final AnalysisController? analysisCtrl;

  const AnalysisWizardView({super.key, this.workspaceCtrl, this.analysisCtrl});

  @override
  State<AnalysisWizardView> createState() => _AnalysisWizardViewState();
}

class _AnalysisWizardViewState extends State<AnalysisWizardView> {
  // Dialog visibility is presentation state, not analysis state.
  bool _isOpeningProjectDialog = false;

  WorkspaceController get _workspace =>
      widget.workspaceCtrl ?? Get.find<WorkspaceController>();
  AnalysisController get _analysis =>
      widget.analysisCtrl ?? Get.find<AnalysisController>();

  @override
  void initState() {
    super.initState();
    // Run after mounting so the controller can update reactive tab state.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _analysis.initializeOverviewTab(workspaceController: _workspace);
    });
  }

  Future<void> _pickDocument({required bool isStandard}) async {
    final error = await _analysis.pickDocument(isStandard: isStandard);
    if (!mounted) return;

    if (error != null) {
      _showFeedback(error);
    }
  }

  Future<void> _analyzeDocuments() async {
    if (_isOpeningProjectDialog) return;

    // The UI owns the dialog. The controller validates and submits the files.
    if (_workspace.isNewDocumentSelected.value) {
      setState(() => _isOpeningProjectDialog = true);
      ProjectModel? project;
      try {
        project = await showDialog<ProjectModel>(
          context: context,
          barrierDismissible: false,
          builder: (_) => NewProjectDialog(workspaceCtrl: _workspace),
        );
      } finally {
        if (mounted) setState(() => _isOpeningProjectDialog = false);
      }
      if (!mounted || project == null) return;
    }

    final active = _workspace.activeProject.value;
    if (active == null) {
      _showFeedback('Please create or select a project first.');
      return;
    }

    final success = await _analysis.analyze(
      projectId: active.id,
      projectName: active.name,
    );
    if (!mounted) return;
    if (!success && _analysis.errorMessage.value.isNotEmpty) {
      _showFeedback(_analysis.errorMessage.value);
    }
  }

  void _showFeedback(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isPicking = _analysis.isPickingDocument.value;
      final isSubmitting = _analysis.isSubmitting.value;
      final currentDoc = _analysis.selectedLiftPlanDoc.value;
      final activeTabIndex = _workspace.overviewTabIndex.value;
      final canAnalyze = _analysis.canAnalyze && !_isOpeningProjectDialog;
      final reports = _analysis.generatedReports.toList();
      final isLoadingReports = _analysis.isLoadingReports.value;
      final reportsError = _analysis.reportsError.value;
      final sources = _workspace.standardDocs.toList();
      final selectedSourceIds = _analysis.selectedSourceIds;
      final statusMessage = _analysis.analysisStatusMessage.value;
      final elapsedSeconds = _analysis.elapsedSeconds.value;
      final deadlineReached = _analysis.isObservationDeadlineReached.value;
      final isLoadingSources = _analysis.isLoadingSources.value;
      // Read within Obx so per-row DELETE progress reliably rebuilds the view.
      final deletingSourceIds = _analysis.deletingSourceIds.toSet();

      return LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 600;

          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isNarrow ? 16 : 40,
              vertical: 20,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Document Upload Area (Top)
                    _buildDocumentUploadArea(
                      currentDoc,
                      isPicking,
                      isSubmitting,
                    ),

                    if (isPicking) ...[
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(
                        color: AppColors.primaryRed,
                        backgroundColor: AppColors.primaryRedLight,
                      ),
                      const SizedBox(height: 6),
                      Center(
                        child: Text(
                          AppStrings.readingPdf,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],

                    if (isSubmitting) ...[
                      const SizedBox(height: 16),
                      _buildWaitingStatusPanel(
                        statusMessage: statusMessage,
                        elapsedSeconds: elapsedSeconds,
                      ),
                    ] else if (deadlineReached) ...[
                      const SizedBox(height: 16),
                      _buildUnconfirmedDeadlineBanner(
                        statusMessage: statusMessage,
                      ),
                    ],

                    const SizedBox(height: 24),

                    // 2. Bar: Segmented Control & Analyze Button
                    if (isNarrow)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSegmentedControl(activeTabIndex),
                          const SizedBox(height: 14),
                          Align(
                            alignment: Alignment.centerRight,
                            child: _buildAnalyzeButton(
                              canAnalyze,
                              isSubmitting,
                            ),
                          ),
                        ],
                      )
                    else
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildSegmentedControl(activeTabIndex),
                          _buildAnalyzeButton(canAnalyze, isSubmitting),
                        ],
                      ),

                    const SizedBox(height: 24),

                    if (!isPicking &&
                        !isSubmitting &&
                        currentDoc != null &&
                        !canAnalyze) ...[
                      Text(
                        _analysis.analysisValidationError ?? '',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // 3. Tab Content
                    if (activeTabIndex == 0)
                      _buildGeneratedReportsTab(
                        reports,
                        isLoading: isLoadingReports,
                        errorMessage: reportsError,
                      )
                    else
                      _buildSourceDocumentsTab(
                        sources,
                        selectedSourceIds: selectedSourceIds,
                        isBusy: isPicking || isSubmitting,
                        isLoadingSources: isLoadingSources,
                        deletingSourceIds: deletingSourceIds,
                      ),

                    const SizedBox(height: 48),
                  ],
                ),
              ),
            ),
          );
        },
      );
    });
  }

  // ─── 1. Document Upload Area ───────────────────────────────────────────────

  Widget _buildDocumentUploadArea(
    DocumentItem? document,
    bool isPicking,
    bool isSubmitting,
  ) {
    if (document != null) {
      return DashedBorderContainer(
        borderColor: const Color(0xFF86EFAC),
        backgroundColor: const Color(0xFFF0FDF4),
        borderRadius: 22,
        strokeWidth: 1.5,
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF10B981), width: 2.2),
              ),
              child: const Center(
                child: Icon(Icons.check, color: Color(0xFF10B981), size: 28),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              document.fileName,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF111827),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              document.sizeString,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: const Color(0xFF6B7280),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                InkWell(
                  onTap: isPicking || isSubmitting
                      ? null
                      : () => _pickDocument(isStandard: false),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFDBEAFE),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.sync_alt,
                          size: 16,
                          color: Color(0xFF2563EB),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppStrings.replace,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                IconButton(
                  tooltip: 'Delete document',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 22,
                    color: Color(0xFF9CA3AF),
                  ),
                  onPressed: isPicking || isSubmitting
                      ? null
                      : _analysis.removeLiftPlanDocument,
                ),
              ],
            ),
          ],
        ),
      );
    }

    return DashedBorderContainer(
      borderColor: const Color(0xFFE5E7EB),
      borderRadius: 22,
      strokeWidth: 1.5,
      padding: const EdgeInsets.all(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.description_outlined,
              size: 40,
              color: Color(0xFF9CA3AF),
            ),
            const SizedBox(height: 14),
            Text(
              'Select a document',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF111827),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'PDF only • Maximum 25 MB per file',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: const Color(0xFF6B7280),
              ),
            ),
            const SizedBox(height: 18),
            InkWell(
              onTap: isPicking || isSubmitting
                  ? null
                  : () => _pickDocument(isStandard: false),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE5E7EB), width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.folder_open_outlined,
                      size: 18,
                      color: Color(0xFF374151),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      AppStrings.browse,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1F2937),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 2. Segmented Control & Analyze Button ─────────────────────────────────

  Widget _buildSegmentedControl(int activeIndex) {
    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(21),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildSegmentTab(
            title: 'Generated Reports',
            isActive: activeIndex == 0,
            onTap: () => _workspace.setOverviewTab(0),
          ),
          _buildSegmentTab(
            title: 'Source Documents',
            isActive: activeIndex == 1,
            onTap: () => _workspace.setOverviewTab(1),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentTab({
    required String title,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
            color: isActive ? const Color(0xFF111827) : const Color(0xFF6B7280),
          ),
        ),
      ),
    );
  }

  Widget _buildAnalyzeButton(bool canAnalyze, bool isSubmitting) {
    return InkWell(
      onTap: canAnalyze ? _analyzeDocuments : null,
      borderRadius: BorderRadius.circular(22),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 36),
        decoration: BoxDecoration(
          color: canAnalyze ? AppColors.primaryRed : const Color(0xFFE5E7EB),
          borderRadius: BorderRadius.circular(22),
          boxShadow: canAnalyze
              ? [
                  BoxShadow(
                    color: AppColors.primaryRed.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: isSubmitting
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.primaryRed,
                  ),
                ),
              )
            : Text(
                AppStrings.analyze,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: canAnalyze ? Colors.white : const Color(0xFF9CA3AF),
                ),
              ),
      ),
    );
  }

  Widget _buildWaitingStatusPanel({
    required String statusMessage,
    required int elapsedSeconds,
  }) {
    final minutes = (elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (elapsedSeconds % 60).toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LinearProgressIndicator(
            color: AppColors.primaryRed,
            backgroundColor: AppColors.primaryRedLight,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  statusMessage,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Elapsed $minutes:$seconds',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                final projectId = _analysis.currentValidProjectId;
                if (projectId != null) {
                  _workspace.setOverviewTab(0);
                  _analysis.fetchGeneratedReports(projectId, force: true);
                }
              },
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Check saved reports'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnconfirmedDeadlineBanner({required String statusMessage}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Result not confirmed yet',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF92400E),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            statusMessage,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: const Color(0xFF92400E),
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () {
              final projectId = _analysis.currentValidProjectId;
              if (projectId != null) {
                _workspace.setOverviewTab(0);
                _analysis.fetchGeneratedReports(projectId, force: true);
              }
            },
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Check saved reports'),
          ),
        ],
      ),
    );
  }

  // ─── 3. Generated Reports Tab ──────────────────────────────────────────────

  Widget _buildGeneratedReportsTab(
    List<AnalyzedReportModel> reports, {
    bool isLoading = false,
    String errorMessage = '',
  }) {
    // Loading state — only when list is still empty
    if (isLoading && reports.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primaryRed,
            ),
          ),
        ),
      );
    }

    // Error state — only when list is empty after a failed fetch
    if (errorMessage.isNotEmpty && reports.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            const Icon(Icons.error_outline, size: 26, color: Color(0xFF9CA3AF)),
            const SizedBox(height: 10),
            Text(
              'Could not load reports',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF111827),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              errorMessage,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: const Color(0xFF6B7280),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () {
                final projectId = _analysis.currentValidProjectId;
                if (projectId != null) {
                  _analysis.fetchGeneratedReports(projectId);
                }
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (reports.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            const Icon(
              Icons.description_outlined,
              size: 26,
              color: Color(0xFF9CA3AF),
            ),
            const SizedBox(height: 10),
            Text(
              'No Reports Yet',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF111827),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Generate your first report',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: const Color(0xFF6B7280),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (errorMessage.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: AppColors.primaryRed,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    errorMessage,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    final projectId = _analysis.currentValidProjectId;
                    if (projectId != null) {
                      _analysis.fetchGeneratedReports(projectId, force: true);
                    }
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ...reports.map((report) {
        final title = report.documentName.trim().isNotEmpty
            ? report.documentName
            : (report.contentName.trim().isNotEmpty
                  ? report.contentName
                  : 'Document Audit Report');
        final subtitle =
            report.contentName.trim().isNotEmpty &&
                report.contentName != report.documentName
            ? report.contentName
            : '';

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            onTap: () => _analysis.openReport(report),
            borderRadius: BorderRadius.circular(10),
            hoverColor: const Color(0xFFF9FAFB),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF111827),
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: const Color(0xFF6B7280),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: Color(0xFF9CA3AF),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
      ],
    );
  }

  // ─── 4. Source Documents Tab ───────────────────────────────────────────────

  Widget _buildSourceDocumentsTab(
    List<DocumentItem> sources, {
    required Set<String> selectedSourceIds,
    required bool isBusy,
    required bool isLoadingSources,
    required Set<String> deletingSourceIds,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Show the header action only when sources are already present.
        if (sources.isNotEmpty) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
              onPressed: isBusy ? null : () => _pickDocument(isStandard: true),
              icon: const Icon(Icons.add, size: 18),
              label: Text(
                'Add sources',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFE5E7EB),
                disabledForegroundColor: const Color(0xFF9CA3AF),
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${selectedSourceIds.length} of ${sources.length} selected',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
              TextButton(
                onPressed: isBusy ? null : _analysis.selectAllSources,
                child: const Text('Select all'),
              ),
              TextButton(
                onPressed: isBusy ? null : _analysis.removeSourceDocument,
                child: const Text('Deselect all'),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],

        if (isLoadingSources && sources.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.primaryRed,
                  ),
                ),
              ),
            ),
          )
        else if (sources.isEmpty)
          DashedBorderContainer(
            borderColor: const Color(0xFFE5E7EB),
            backgroundColor: const Color(0xFFF9FAFB),
            borderRadius: 22,
            strokeWidth: 1.5,
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.description_outlined,
                    size: 38,
                    color: Color(0xFF9CA3AF),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Give Tandem more context',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Add sources to give Tandem deeper context about your project',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                  const SizedBox(height: 18),
                  InkWell(
                    onTap: isBusy
                        ? null
                        : () => _pickDocument(isStandard: true),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        'Add sources',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Column(
            children: sources.map((doc) {
              final status = _analysis.getSourceUploadStatus(doc.id);
              final isDocUploading = status == SourceUploadStatus.uploading;
              final isDocFailed = status == SourceUploadStatus.failed;
              final isDocDeleting = deletingSourceIds.contains(doc.id);

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDocFailed
                        ? const Color(0xFFFEF2F2)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: isDocFailed
                        ? Border.all(color: const Color(0xFFFCA5A5), width: 1)
                        : null,
                  ),
                  child: Row(
                    children: [
                      // Circular indicator ring / Checkbox
                      Checkbox(
                        value: selectedSourceIds.contains(doc.id),
                        activeColor: AppColors.primaryRed,
                        onChanged: isBusy || isDocUploading || isDocDeleting
                            ? null
                            : (_) => _analysis.toggleSourceDocument(doc),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              doc.fileName,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF111827),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            _buildSourceStatusSubtitle(doc, status),
                          ],
                        ),
                      ),
                      if (isDocDeleting) ...[
                        const SizedBox(width: 12),
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (isDocFailed) ...[
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: isBusy || isDocDeleting
                              ? null
                              : () => _analysis.retrySourceUpload(doc),
                          icon: const Icon(
                            Icons.refresh_rounded,
                            size: 15,
                            color: AppColors.primaryRed,
                          ),
                          label: Text(
                            'Retry',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryRed,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ],
                      // Server DELETE for saved sources; local remove for never-uploaded files.
                      PopupMenuButton<String>(
                        enabled: !isBusy && !isDocUploading && !isDocDeleting,
                        icon: const Icon(
                          Icons.more_horiz,
                          color: Color(0xFF6B7280),
                          size: 20,
                        ),
                        offset: const Offset(0, 36),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: Color(0xFFE5E7EB)),
                        ),
                        color: Colors.white,
                        elevation: 3,
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: Color(0xFFEF4444),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  status == SourceUploadStatus.waitingForProject
                                      ? 'Remove local file'
                                      : 'Delete',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFFEF4444),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        onSelected: (value) {
                          if (value == 'delete') {
                            _analysis.deleteSourceDocument(doc);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildSourceStatusSubtitle(
    DocumentItem doc,
    SourceUploadStatus status,
  ) {
    switch (status) {
      case SourceUploadStatus.waitingForProject:
        return Row(
          children: [
            const Icon(
              Icons.schedule_rounded,
              size: 13,
              color: Color(0xFFD97706),
            ),
            const SizedBox(width: 5),
            Text(
              'Waiting for project • ${doc.sizeString}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: const Color(0xFFD97706),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        );
      case SourceUploadStatus.uploading:
        return Row(
          children: [
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryRed),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'Uploading… • ${doc.sizeString}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                color: const Color(0xFF6B7280),
              ),
            ),
          ],
        );
      case SourceUploadStatus.failed:
        final err = _analysis.getSourceUploadError(doc.id);
        return Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 13,
              color: Color(0xFFDC2626),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                err != null && err.isNotEmpty
                    ? 'Upload failed: $err'
                    : 'Upload failed',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: const Color(0xFFDC2626),
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );
      case SourceUploadStatus.uploaded:
        return Text(
          '${doc.sizeString} • Uploaded',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            color: const Color(0xFF9CA3AF),
          ),
        );
    }
  }
}
