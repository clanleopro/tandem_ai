import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../data/models/client_shared_report_model.dart';
import '../../reports/pages/report_page.dart';
import '../controllers/workspace_controller.dart';

class ClientSharedReportsView extends StatelessWidget {
  final WorkspaceController? workspaceCtrl;

  const ClientSharedReportsView({super.key, this.workspaceCtrl});

  WorkspaceController get _workspace =>
      workspaceCtrl ?? Get.find<WorkspaceController>();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (_workspace.isRestoringClientSession) {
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
                'Restoring client session...',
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

      final selected = _workspace.selectedSharedReport.value;
      if (selected != null) {
        return _buildReportDetailView(context, selected);
      }

      return _buildListView(context);
    });
  }

  Widget _buildListView(BuildContext context) {
    final isLoading = _workspace.isLoadingSharedReports.value;
    final isRefreshing = _workspace.isRefreshingSharedReports.value;
    final errorMessage = _workspace.sharedReportsError.value;
    final refreshError = _workspace.sharedReportsRefreshError.value;
    final reports = _workspace.filteredSharedReports;
    final totalCount = _workspace.sharedReports.length;
    const statusOptions = <String>['All', 'Pending', 'Accepted', 'Declined'];
    final currentStatus =
        statusOptions.contains(_workspace.sharedReportStatusFilter.value)
        ? _workspace.sharedReportStatusFilter.value
        : 'All';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 640;
        final horizontalPad = isNarrow ? 16.0 : 40.0;
        final available = constraints.maxWidth > horizontalPad * 2
            ? constraints.maxWidth - horizontalPad * 2
            : 1.0;

        return SizedBox(
          width: double.infinity,
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Shared Reports',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: isNarrow ? 20 : 23,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Reports shared with your assigned engineer across projects and their review status.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _pill(
                      '$totalCount ${totalCount == 1 ? 'shared report' : 'shared reports'}',
                      AppColors.primaryRed,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: available < 340 ? available : 340,
                      child: TextFormField(
                        key: ValueKey<String>(
                          'client-shared-reports-search-${_workspace.sharedReportSearchQuery.value.isEmpty ? 'empty' : 'active'}',
                        ),
                        initialValue: _workspace.sharedReportSearchQuery.value,
                        onChanged: (value) =>
                            _workspace.sharedReportSearchQuery.value = value,
                        decoration: InputDecoration(
                          hintText:
                              'Search by report title or engineer name/email',
                          hintStyle: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            color: const Color(0xFF9CA3AF),
                          ),
                          prefixIcon: const Icon(Icons.search, size: 20),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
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
                      width: available < 190 ? available : 190,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey<String>(
                          'client-share-status-$currentStatus',
                        ),
                        initialValue: currentStatus,
                        decoration: InputDecoration(
                          labelText: 'Status',
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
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
                        items: statusOptions
                            .map(
                              (status) => DropdownMenuItem<String>(
                                value: status,
                                child: Text(status),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            _workspace.sharedReportStatusFilter.value = value;
                          }
                        },
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: isLoading || isRefreshing
                          ? null
                          : () => _workspace.fetchSharedReports(force: true),
                      icon: isRefreshing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded, size: 17),
                      label: Text(isRefreshing ? 'Refreshing...' : 'Refresh'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF111827),
                        side: const BorderSide(color: Color(0xFFE5E7EB)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
                if (refreshError.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _buildRefreshErrorBanner(refreshError),
                ],
                const SizedBox(height: 20),
                if (isLoading && _workspace.sharedReports.isEmpty)
                  _buildLoadingBox()
                else if (errorMessage.isNotEmpty &&
                    _workspace.sharedReports.isEmpty)
                  _buildInitialErrorBox(errorMessage)
                else if (_workspace.sharedReports.isEmpty)
                  _buildEmptyBox()
                else if (reports.isEmpty)
                  _buildNoSearchResultsBox()
                else
                  _buildReportGrid(reports, available),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildReportGrid(
    List<ClientSharedReportModel> reports,
    double availableWidth,
  ) {
    final columns = availableWidth >= 980 ? 2 : 1;
    const spacing = 16.0;
    final cardWidth = columns == 1
        ? availableWidth
        : (availableWidth - spacing) / 2;

    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: reports
          .map(
            (record) =>
                SizedBox(width: cardWidth, child: _buildReportCard(record)),
          )
          .toList(),
    );
  }

  Widget _buildReportCard(ClientSharedReportModel record) {
    final report = record.analysisedReport;
    final engineer = record.engineer;
    final title = report.documentName.trim().isNotEmpty
        ? report.documentName.trim()
        : 'Audit Report';
    final subtitle = report.contentName.trim();
    final sharedDate = _formatDate(record.createdAt);
    final updatedDate = record.updatedAt != null
        ? _formatDate(record.updatedAt)
        : null;

    final String messageText;
    final bool isMutedMessage;
    if (record.message.isNotEmpty) {
      messageText = record.message;
      isMutedMessage = false;
    } else if (record.normalizedStatus == ClientShareReviewStatus.pending) {
      messageText = 'Awaiting engineer review.';
      isMutedMessage = true;
    } else {
      messageText = 'No review message provided.';
      isMutedMessage = true;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF111827),
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          color: const Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _buildStatusBadge(record),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.engineering_outlined,
                      size: 16,
                      color: Color(0xFF4B5563),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        engineer.name,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF111827),
                        ),
                      ),
                    ),
                  ],
                ),
                if (engineer.email.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(left: 24),
                    child: Text(
                      engineer.email,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: const Color(0xFF6B7280),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Shared: $sharedDate',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        color: const Color(0xFF6B7280),
                      ),
                    ),
                    if (updatedDate != null)
                      Text(
                        'Updated: $updatedDate',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          color: const Color(0xFF6B7280),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFDFCFB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Engineer Message',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF6B7280),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  messageText,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontStyle: isMutedMessage
                        ? FontStyle.italic
                        : FontStyle.normal,
                    color: isMutedMessage
                        ? const Color(0xFF6B7280)
                        : const Color(0xFF111827),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
              onPressed: () => _workspace.openSharedReport(record),
              icon: const Icon(Icons.description_outlined, size: 16),
              label: const Text('View report'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryRed,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                textStyle: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportDetailView(
    BuildContext context,
    ClientSharedReportModel record,
  ) {
    final report = record.analysisedReport;
    final engineer = record.engineer;
    final title = report.documentName.trim().isNotEmpty
        ? report.documentName.trim()
        : 'Audit Report';
    final hasMarkdown = report.reportMarkdown.trim().isNotEmpty;

    final String messageText;
    if (record.message.isNotEmpty) {
      messageText = record.message;
    } else if (record.normalizedStatus == ClientShareReviewStatus.pending) {
      messageText = 'Awaiting engineer review.';
    } else {
      messageText = 'No review message provided.';
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 640;
        final horizontalPad = isNarrow ? 16.0 : 40.0;

        return Column(
          children: [
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPad,
                vertical: 14,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: AppColors.cardBorder)),
              ),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _workspace.closeSharedReport,
                    icon: const Icon(Icons.arrow_back_rounded, size: 17),
                    label: const Text('Back to Shared Reports'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF111827),
                      side: const BorderSide(color: Color(0xFFE5E7EB)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF111827),
                          ),
                        ),
                        Text(
                          'Reviewed by ${engineer.name}${engineer.email.isNotEmpty ? ' • ${engineer.email}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            color: const Color(0xFF6B7280),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _buildStatusBadge(record),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPad,
                  vertical: 20,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF9FAFB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE5E7EB)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 16,
                                runSpacing: 6,
                                children: [
                                  Text(
                                    'Shared: ${_formatDate(record.createdAt)}',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      color: const Color(0xFF4B5563),
                                    ),
                                  ),
                                  if (record.updatedAt != null)
                                    Text(
                                      'Updated: ${_formatDate(record.updatedAt)}',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        color: const Color(0xFF4B5563),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Engineer Message',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF6B7280),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                messageText,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13.5,
                                  color: const Color(0xFF111827),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (!hasMarkdown)
                          _buildMissingContentBox()
                        else
                          Container(
                            padding: EdgeInsets.all(isNarrow ? 16 : 28),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFE5E7EB),
                              ),
                            ),
                            child: ReportMarkdownContent(
                              data: report.reportMarkdown,
                              styleSheet: _markdownStyleSheet(context),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  MarkdownStyleSheet _markdownStyleSheet(BuildContext context) {
    final base = GoogleFonts.plusJakartaSans(
      fontSize: 14.5,
      height: 1.6,
      color: const Color(0xFF1F2937),
    );
    return MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      p: base,
      h1: GoogleFonts.plusJakartaSans(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF111827),
      ),
      h2: GoogleFonts.plusJakartaSans(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF111827),
      ),
      h3: GoogleFonts.plusJakartaSans(
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF111827),
      ),
      listBullet: base,
    );
  }

  Widget _buildStatusBadge(ClientSharedReportModel record) {
    final Color bg;
    final Color fg;
    final IconData icon;

    switch (record.normalizedStatus) {
      case ClientShareReviewStatus.pending:
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        icon = Icons.schedule_rounded;
        break;
      case ClientShareReviewStatus.accepted:
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF15803D);
        icon = Icons.check_circle_outline_rounded;
        break;
      case ClientShareReviewStatus.declined:
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFB91C1C);
        icon = Icons.cancel_outlined;
        break;
      case ClientShareReviewStatus.unknown:
        bg = const Color(0xFFF3F4F6);
        fg = const Color(0xFF4B5563);
        icon = Icons.help_outline_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Text(
            record.statusLabel,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRefreshErrorBanner(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
            color: Color(0xFFB91C1C),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Could not refresh: $message',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                color: const Color(0xFF991B1B),
              ),
            ),
          ),
          TextButton(
            onPressed: () => _workspace.fetchSharedReports(force: true),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingBox() {
    return _statusCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(
            strokeWidth: 2.5,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryRed),
          ),
          const SizedBox(height: 14),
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
    );
  }

  Widget _buildInitialErrorBox(String message) {
    return _statusCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 36,
            color: AppColors.primaryRed,
          ),
          const SizedBox(height: 12),
          Text(
            'Unable to load shared reports',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => _workspace.fetchSharedReports(force: true),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Retry'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryRed,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyBox() {
    return _statusCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.mark_email_read_outlined,
            size: 36,
            color: Color(0xFF9CA3AF),
          ),
          const SizedBox(height: 12),
          Text(
            'No shared reports yet',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'When you share an analysis report with your assigned engineer, it will appear here.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: const Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoSearchResultsBox() {
    return _statusCard(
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
          const SizedBox(height: 6),
          Text(
            'Try clearing your search or status filter.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () {
              _workspace.sharedReportSearchQuery.value = '';
              _workspace.sharedReportStatusFilter.value = 'All';
            },
            child: const Text('Clear filters'),
          ),
        ],
      ),
    );
  }

  Widget _buildMissingContentBox() {
    return _statusCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.description_outlined,
            size: 36,
            color: Color(0xFF9CA3AF),
          ),
          const SizedBox(height: 12),
          Text(
            'Report content is unavailable',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'This shared record does not contain Markdown report content.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: const Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Center(child: child),
    );
  }

  Widget _buildCenteredStatus({required Widget child}) {
    return Center(
      child: Padding(padding: const EdgeInsets.all(24), child: child),
    );
  }

  Widget _pill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Unknown date';
    final local = date.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }
}
