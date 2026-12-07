import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../data/models/shared_report_model.dart';
import '../../../reports/pages/report_page.dart';
import '../../controllers/engineer_dashboard_controller.dart';

class SharedReportsTab extends StatelessWidget {
  const SharedReportsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<EngineerDashboardController>();

    return Obx(() {
      if (controller.isRestoringSession) {
        return _buildCenteredStatus(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryRed),
              ),
              const SizedBox(height: 16),
              Text(
                'Restoring engineer session...',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  color: const Color(0xFF6B7280),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      }

      final selected = controller.selectedSharedReport.value;
      if (selected != null) {
        return _buildReportDetails(controller, selected);
      }

      return _buildListView(controller);
    });
  }

  Widget _buildListView(EngineerDashboardController controller) {
    final isLoading = controller.isLoadingSharedReports.value;
    final isRefreshing = controller.isRefreshingSharedReports.value;
    final errorMessage = controller.sharedReportsError.value;
    final refreshError = controller.sharedReportsRefreshError.value;
    final reports = controller.filteredSharedReports;
    final totalCount = controller.sharedReports.length;
    final statuses = controller.availableShareStatuses;
    final currentStatus =
        statuses.contains(controller.sharedReportStatusFilter.value)
        ? controller.sharedReportStatusFilter.value
        : 'All';

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth > 48
            ? constraints.maxWidth - 48
            : 1.0;
        return SizedBox(
          width: double.infinity,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Shared Reports',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Analysis reports shared with your engineer account by clients.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _pill('$totalCount shared reports', AppColors.primaryRed),
                  ],
                ),
                const SizedBox(height: 24),

                // Search & Share Status Filter Controls
                Wrap(
                  spacing: 14,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: available < 340 ? available : 340,
                      child: TextFormField(
                        key: ValueKey(
                          'shared-reports-search-${controller.authenticatedEngineerId}',
                        ),
                        initialValue: controller.sharedReportSearchQuery.value,
                        onChanged: (val) =>
                            controller.sharedReportSearchQuery.value = val,
                        decoration: InputDecoration(
                          hintText:
                              'Search report title, content, client or email',
                          hintStyle: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            color: const Color(0xFF9CA3AF),
                          ),
                          prefixIcon: const Icon(Icons.search, size: 20),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5E7EB),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: available < 200 ? available : 200,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey<String>('share-status-$currentStatus'),
                        initialValue: currentStatus,
                        decoration: InputDecoration(
                          labelText: 'Share Status',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5E7EB),
                            ),
                          ),
                        ),
                        items: statuses
                            .map(
                              (s) => DropdownMenuItem<String>(
                                value: s,
                                child: Text(s),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            controller.sharedReportStatusFilter.value = value;
                          }
                        },
                      ),
                    ),
                    IconButton(
                      icon: isRefreshing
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
                          : const Icon(
                              Icons.refresh_rounded,
                              color: Color(0xFF4B5563),
                              size: 22,
                            ),
                      tooltip: 'Refresh Shared Reports',
                      onPressed:
                          (isLoading ||
                              isRefreshing ||
                              controller.isSavingSharedReportDecision.value)
                          ? null
                          : () => controller.fetchSharedReports(force: true),
                    ),
                  ],
                ),

                if (refreshError.isNotEmpty && totalCount > 0) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFCA5A5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 18,
                          color: Color(0xFFDC2626),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Could not refresh shared reports: $refreshError',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              color: const Color(0xFF991B1B),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              controller.fetchSharedReports(force: true),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                if (isLoading && totalCount == 0)
                  _buildCenteredStatus(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 32,
                          height: 32,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppColors.primaryRed,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Loading shared reports...',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            color: const Color(0xFF6B7280),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (errorMessage.isNotEmpty && totalCount == 0)
                  _buildErrorState(errorMessage, controller)
                else if (totalCount == 0)
                  _buildEmptyState(controller)
                else if (reports.isEmpty)
                  _buildNoMatchesState(controller)
                else
                  _buildReportCardsGrid(controller, reports),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCenteredStatus({required Widget child}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 72),
      alignment: Alignment.center,
      child: child,
    );
  }

  Widget _buildErrorState(
    String errorMessage,
    EngineerDashboardController controller,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 40,
            color: Color(0xFFDC2626),
          ),
          const SizedBox(height: 12),
          Text(
            'Failed to Load Shared Reports',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            errorMessage,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: const Color(0xFF4B5563),
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => controller.fetchSharedReports(force: true),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(
              'Retry',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryRed,
              side: const BorderSide(color: AppColors.primaryRed),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(EngineerDashboardController controller) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFFEF2F2),
            ),
            child: const Icon(
              Icons.description_outlined,
              size: 28,
              color: AppColors.primaryRed,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No Shared Reports Yet',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Analysis reports shared with you by clients will appear here.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => controller.fetchSharedReports(force: true),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(
              'Refresh',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryRed,
              side: const BorderSide(color: Color(0xFFE5E7EB)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoMatchesState(EngineerDashboardController controller) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.search_off_rounded,
            size: 36,
            color: Color(0xFF9CA3AF),
          ),
          const SizedBox(height: 12),
          Text(
            'No matching shared reports',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Try adjusting your search query or share status filter.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5,
              color: const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () {
              controller.sharedReportSearchQuery.value = '';
              controller.sharedReportStatusFilter.value = 'All';
            },
            child: Text(
              'Clear Search & Filters',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryRed,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportCardsGrid(
    EngineerDashboardController controller,
    List<SharedReportModel> items,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final int columns;
        if (width < 680) {
          columns = 1;
        } else if (width < 1150) {
          columns = 2;
        } else {
          columns = 3;
        }

        const spacing = 16.0;
        final cardWidth = (width - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items.map((item) {
            return SizedBox(
              width: cardWidth,
              child: _buildSharedReportCard(controller, item),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildSharedReportCard(
    EngineerDashboardController controller,
    SharedReportModel item,
  ) {
    final report = item.analysisedReport;
    final client = item.client;
    final title = report.documentName.trim().isNotEmpty
        ? report.documentName.trim()
        : 'Untitled Report';
    final contentName = report.contentName.trim();
    final clientName = client.name.trim().isNotEmpty
        ? client.name.trim()
        : 'Client';
    final clientEmail = client.email.trim();
    final sharedDate = item.createdAt != null ? _date(item.createdAt!) : '—';

    return Container(
      key: ValueKey('shared-report-card-${item.id}'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primaryRed.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.description_outlined,
                  size: 20,
                  color: AppColors.primaryRed,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF111827),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (contentName.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        contentName,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: const Color(0xFF6B7280),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _statusBadge(item.status),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(color: Color(0xFFF3F4F6), height: 1),
          const SizedBox(height: 14),
          _infoRow(Icons.person_outline, clientName),
          if (clientEmail.isNotEmpty) ...[
            const SizedBox(height: 6),
            _infoRow(Icons.email_outlined, clientEmail),
          ],
          const SizedBox(height: 6),
          _infoRow(Icons.calendar_today_outlined, 'Shared $sharedDate'),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: controller.isSavingSharedReportDecision.value
                  ? null
                  : () => controller.openSharedReport(item),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Open report'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryRed,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                textStyle: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportDetails(
    EngineerDashboardController controller,
    SharedReportModel item,
  ) {
    final title = item.analysisedReport.documentName.trim();
    final client = item.client;
    final busy = controller.isSavingSharedReportDecision.value;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              onPressed: busy ? null : controller.closeSharedReport,
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Shared reports'),
            ),
            OutlinedButton.icon(
              onPressed: busy || controller.isRefreshingSharedReports.value
                  ? null
                  : () => controller.fetchSharedReports(force: true),
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Refresh status'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _statusBadge(item.status),
                const SizedBox(height: 12),
                Text(
                  title.isEmpty ? 'Shared report' : title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                    color: const Color(0xFF111827),
                  ),
                ),
                if (item.analysisedReport.contentName.trim().isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    item.analysisedReport.contentName.trim(),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      height: 1.6,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 14),
                Text(
                  'Shared by ${client.name.trim().isEmpty ? 'Client' : client.name.trim()}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (client.email.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  SelectableText(
                    client.email.trim(),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  item.createdAt == null
                      ? 'Share date unavailable'
                      : 'Shared ${_date(item.createdAt!)}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    final paper = Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: item.analysisedReport.reportMarkdown.trim().isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Text(
                  'Report content is unavailable. Refresh the report to try again.',
                ),
              )
            : ReportMarkdownContent(
                data: item.analysisedReport.reportMarkdown,
                styleSheet: _markdownStyleSheet(),
              ),
      ),
    );
    final panel = _EngineerSharedReportDecision(
      key: ValueKey<String>(
        'review-${controller.authenticatedEngineerId}-${item.id}',
      ),
      controller: controller,
      report: item,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final inset = width < 600 ? 16.0 : 28.0;
        final split =
            width >= 1180 &&
            constraints.hasBoundedHeight &&
            constraints.maxHeight >= 650 &&
            MediaQuery.textScalerOf(context).scale(1) <= 1.4;
        if (split) {
          return Padding(
            padding: EdgeInsets.all(inset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: 20),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          key: PageStorageKey<String>(
                            'shared-report-body-${item.id}',
                          ),
                          child: paper,
                        ),
                      ),
                      const SizedBox(width: 20),
                      SizedBox(
                        width: 330,
                        child: SingleChildScrollView(child: panel),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        return SizedBox(
          width: width,
          child: SingleChildScrollView(
            key: PageStorageKey<String>('shared-report-detail-${item.id}'),
            padding: EdgeInsets.all(inset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: 20),
                panel,
                const SizedBox(height: 20),
                paper,
              ],
            ),
          ),
        );
      },
    );
  }

  MarkdownStyleSheet _markdownStyleSheet() {
    return MarkdownStyleSheet(
      p: GoogleFonts.plusJakartaSans(
        fontSize: 14,
        height: 1.65,
        color: AppColors.textPrimary,
      ),
      h1: GoogleFonts.plusJakartaSans(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        height: 1.4,
      ),
      h2: GoogleFonts.plusJakartaSans(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        height: 1.4,
      ),
      h3: GoogleFonts.plusJakartaSans(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
        height: 1.4,
      ),
      h4: GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      strong: GoogleFonts.plusJakartaSans(
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
      em: GoogleFonts.plusJakartaSans(
        fontStyle: FontStyle.italic,
        color: AppColors.textPrimary,
      ),
      listBullet: GoogleFonts.plusJakartaSans(
        fontSize: 14,
        color: AppColors.textPrimary,
      ),
      code: GoogleFonts.jetBrainsMono(
        fontSize: 12.5,
        color: const Color(0xFF1E293B),
        backgroundColor: const Color(0xFFF1F5F9),
      ),
      codeblockDecoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      blockquoteDecoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        border: Border(left: BorderSide(color: AppColors.primaryRed, width: 3)),
      ),
    );
  }

  Widget _statusBadge(String status) {
    final upper = status.trim().toUpperCase();
    final isPending = upper == 'PENDING';
    final accepted = upper == 'ACCEPT';
    final rejected = upper == 'REJECT';
    final bg = isPending
        ? const Color(0xFFFEF3C7)
        : accepted
        ? const Color(0xFFECFDF5)
        : rejected
        ? const Color(0xFFFEF2F2)
        : const Color(0xFFF3F4F6);
    final border = isPending
        ? const Color(0xFFFDE68A)
        : const Color(0xFFE5E7EB);
    final text = isPending
        ? const Color(0xFF92400E)
        : accepted
        ? const Color(0xFF047857)
        : rejected
        ? const Color(0xFFB91C1C)
        : const Color(0xFF374151);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border),
      ),
      child: Text(
        accepted
            ? 'Accepted'
            : rejected
            ? 'Rejected'
            : isPending
            ? 'Pending'
            : status.trim().isNotEmpty
            ? status.trim()
            : 'Unknown',
        style: GoogleFonts.plusJakartaSans(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: text,
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 15, color: const Color(0xFF9CA3AF)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5,
              color: const Color(0xFF4B5563),
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _pill(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: GoogleFonts.plusJakartaSans(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    ),
  );

  String _date(DateTime date) => '${date.day}/${date.month}/${date.year}';
}

class _EngineerSharedReportDecision extends StatefulWidget {
  final EngineerDashboardController controller;
  final SharedReportModel report;
  const _EngineerSharedReportDecision({
    super.key,
    required this.controller,
    required this.report,
  });
  @override
  State<_EngineerSharedReportDecision> createState() =>
      _EngineerSharedReportDecisionState();
}

class _EngineerSharedReportDecisionState
    extends State<_EngineerSharedReportDecision> {
  final _form = GlobalKey<FormState>();
  final _message = TextEditingController();
  bool? _accept;
  bool _confirming = false;

  Future<void> _submitDecision() async {
    final controller = widget.controller;
    final accept = _accept;
    if (_confirming ||
        controller.isSavingSharedReportDecision.value ||
        accept == null)
      return;
    if (!(_form.currentState?.validate() ?? false)) return;
    final message = _message.text.trim();
    _confirming = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(accept ? 'Accept this report?' : 'Reject this report?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.report.analysisedReport.documentName.trim().isEmpty
                      ? 'Shared report'
                      : widget.report.analysisedReport.documentName,
                ),
                if (message.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    accept ? 'Your message' : 'Reason for rejection',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(message),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Go back'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(accept ? 'Accept report' : 'Reject report'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true || controller.isClosed) return;
      final saved = await controller.submitSharedReportDecision(
        item: widget.report,
        status: accept ? 'ACCEPT' : 'REJECT',
        message: message,
      );
      if (mounted && saved)
        setState(() {
          _accept = null;
          _message.clear();
        });
    } finally {
      _confirming = false;
    }
  }

  @override
  void didUpdateWidget(covariant _EngineerSharedReportDecision oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.report.status != widget.report.status) {
      _accept = null;
      _message.clear();
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final controller = widget.controller;
    final busy = controller.isSavingSharedReportDecision.value;
    final status = widget.report.status.trim().toUpperCase();
    final pending = status == 'PENDING';
    final accepted = status == 'ACCEPT';
    final rejected = status == 'REJECT';
    final error = controller.sharedReportDecisionError.value;
    final mustRefresh = controller.sharedReportDecisionNeedsRefresh.value;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.fact_check_outlined,
                    size: 21,
                    color: Color(0xFF475569),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Engineer decision',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                pending
                    ? 'Read the full report, then accept it or explain why it needs to be rejected.'
                    : 'Saved decision for this shared report.',
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 18),
              if (!pending) ...[
                Icon(
                  accepted
                      ? Icons.check_circle_outline_rounded
                      : rejected
                      ? Icons.cancel_outlined
                      : Icons.info_outline_rounded,
                  color: accepted
                      ? const Color(0xFF047857)
                      : rejected
                      ? const Color(0xFFB91C1C)
                      : const Color(0xFF64748B),
                  size: 32,
                ),
                const SizedBox(height: 10),
                Text(
                  accepted
                      ? 'Report accepted'
                      : rejected
                      ? 'Report rejected'
                      : 'Status: ${widget.report.status}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (widget.report.updatedAt != null) ...[
                  const SizedBox(height: 7),
                  Text(
                    'Updated ${MaterialLocalizations.of(context).formatFullDate(widget.report.updatedAt!.toLocal())}',
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.6,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
                if (widget.report.message.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    rejected ? 'Reason for rejection' : 'Engineer message',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 7),
                  SelectableText(
                    widget.report.message,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.7,
                      color: Color(0xFF475569),
                    ),
                  ),
                ],
              ] else ...[
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ChoiceChip(
                      label: const Text('Accept'),
                      selected: _accept == true,
                      avatar: const Icon(Icons.check_rounded, size: 17),
                      onSelected: busy
                          ? null
                          : (_) => setState(() => _accept = true),
                    ),
                    ChoiceChip(
                      label: const Text('Reject'),
                      selected: _accept == false,
                      avatar: const Icon(Icons.close_rounded, size: 17),
                      onSelected: busy
                          ? null
                          : (_) => setState(() => _accept = false),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TextFormField(
                  key: const ValueKey<String>('shared-report-decision-message'),
                  controller: _message,
                  enabled: !busy,
                  minLines: 3,
                  maxLines: 8,
                  textCapitalization: TextCapitalization.sentences,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  decoration: InputDecoration(
                    labelText: _accept == false
                        ? 'Reason for rejection *'
                        : 'Message (optional)',
                    alignLabelWithHint: true,
                    hintText: _accept == false
                        ? 'Explain what needs correction or clarification.'
                        : 'Add any comments about this document.',
                    hintStyle: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF94A3B8),
                    ),
                    filled: true,
                    fillColor: const Color(0xFFFAFBFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                  validator: (value) =>
                      _accept == false &&
                          (value == null || value.trim().isEmpty)
                      ? 'Enter a reason before rejecting this report.'
                      : null,
                ),
                if (error.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.6,
                        color: Color(0xFFB91C1C),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton.icon(
                  key: const ValueKey<String>('submit-shared-report-decision'),
                  onPressed: busy || mustRefresh || _accept == null
                      ? null
                      : _submitDecision,
                  icon: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          _accept == false
                              ? Icons.close_rounded
                              : Icons.check_rounded,
                          size: 18,
                        ),
                  label: Text(
                    busy
                        ? 'Submitting…'
                        : _accept == false
                        ? 'Reject report'
                        : _accept == true
                        ? 'Accept report'
                        : 'Choose a decision',
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    backgroundColor: _accept == false
                        ? const Color(0xFFB91C1C)
                        : const Color(0xFF047857),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          _accept = null;
                          _message.clear();
                          _form.currentState?.reset();
                        }),
                  child: const Text('Clear selection'),
                ),
                if (mustRefresh)
                  TextButton.icon(
                    onPressed: busy
                        ? null
                        : () => controller.fetchSharedReports(force: true),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Refresh report status'),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  });

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }
}
