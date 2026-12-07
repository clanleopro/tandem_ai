import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/constants/app_colors.dart';
import '../../controllers/company_dashboard_controller.dart';
import '../../models/company_dashboard_models.dart';

class AuditReportsTab extends StatelessWidget {
  final void Function(CompanyAuditReport report) onOpenReportDetails;

  const AuditReportsTab({super.key, required this.onOpenReportDetails});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<CompanyDashboardController>();

    return Obx(() {
      final reports = controller.filteredReports;
      final statusFilter = controller.reportStatusFilter.value;
      final aiFilter = controller.reportAiFilter.value;

      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Controls Bar
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                // Search Input
                SizedBox(
                  width: 280,
                  height: 42,
                  child: TextField(
                    onChanged: (val) =>
                        controller.reportSearchQuery.value = val,
                    decoration: InputDecoration(
                      hintText: 'Search audit title, project, reviewer...',
                      hintStyle: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        color: const Color(0xFF9CA3AF),
                      ),
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 18,
                        color: Color(0xFF9CA3AF),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppColors.primaryRed,
                          width: 1.2,
                        ),
                      ),
                    ),
                  ),
                ),

                // Filters
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Human Review Filter
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: statusFilter,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            color: const Color(0xFF111827),
                            fontWeight: FontWeight.w600,
                          ),
                          items:
                              [
                                'All',
                                'Awaiting Review',
                                'In Review',
                                'Reviewed',
                              ].map((s) {
                                return DropdownMenuItem(
                                  value: s,
                                  child: Text('Review: $s'),
                                );
                              }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              controller.reportStatusFilter.value = val;
                            }
                          },
                        ),
                      ),
                    ),

                    // AI Outcome Filter
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: aiFilter,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            color: const Color(0xFF111827),
                            fontWeight: FontWeight.w600,
                          ),
                          items:
                              [
                                'All',
                                'Review Required',
                                'Insufficient Info',
                                'No Issues Found',
                              ].map((s) {
                                return DropdownMenuItem(
                                  value: s,
                                  child: Text('AI: $s'),
                                );
                              }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              controller.reportAiFilter.value = val;
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Reports Table
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: reports.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(40),
                      child: Center(
                        child: Column(
                          children: [
                            const Icon(
                              Icons.assignment_late_outlined,
                              size: 40,
                              color: Color(0xFF9CA3AF),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No audit reports found',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF374151),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Try adjusting your search criteria or filters.',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: const Color(0xFF9CA3AF),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth > 850) {
                          return _buildDesktopTable(
                            context,
                            controller,
                            reports,
                          );
                        } else {
                          return _buildMobileCardList(
                            context,
                            controller,
                            reports,
                          );
                        }
                      },
                    ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildDesktopTable(
    BuildContext context,
    CompanyDashboardController controller,
    List<CompanyAuditReport> reports,
  ) {
    return Table(
      columnWidths: const {
        0: FlexColumnWidth(2.8), // Title & Project
        1: FlexColumnWidth(1.6), // Assigned Engineer
        2: FlexColumnWidth(1.4), // Generated Date
        3: FlexColumnWidth(1.6), // AI Outcome
        4: FlexColumnWidth(1.6), // Human Review
        5: FixedColumnWidth(100), // Actions
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        // Header
        TableRow(
          decoration: const BoxDecoration(
            color: Color(0xFFF9FAFB),
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
          ),
          children: [
            _tableHeaderCell('AUDIT REPORT & PROJECT'),
            _tableHeaderCell('REVIEWER'),
            _tableHeaderCell('GENERATED'),
            _tableHeaderCell('AI OUTCOME'),
            _tableHeaderCell('HUMAN REVIEW'),
            _tableHeaderCell('ACTION'),
          ],
        ),
        // Data Rows
        ...reports.map((report) {
          return TableRow(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6))),
            ),
            children: [
              // Title & Project
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF111827),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      report.projectName,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),

              // Reviewer
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.person_outline,
                      size: 15,
                      color: Color(0xFF6B7280),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        report.assignedEngineerName ?? 'Unassigned',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: report.assignedEngineerName != null
                              ? const Color(0xFF111827)
                              : const Color(0xFF9CA3AF),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),

              // Date
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Text(
                  _formatDate(report.generatedAt),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: const Color(0xFF4B5563),
                  ),
                ),
              ),

              // AI Outcome Badge
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _buildAiOutcomeBadge(report.aiOutcome),
                ),
              ),

              // Human Review Status Badge
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _buildHumanStatusBadge(report.humanReviewStatus),
                ),
              ),

              // Action button
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: OutlinedButton(
                  onPressed: () => onOpenReportDetails(report),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    side: const BorderSide(color: Color(0xFFD1D5DB)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'Inspect',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF111827),
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildMobileCardList(
    BuildContext context,
    CompanyDashboardController controller,
    List<CompanyAuditReport> reports,
  ) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: reports.length,
      separatorBuilder: (_, _) =>
          const Divider(color: Color(0xFFF3F4F6), height: 1),
      itemBuilder: (context, index) {
        final report = reports[index];

        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                report.title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF111827),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                report.projectName,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: const Color(0xFF6B7280),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _buildAiOutcomeBadge(report.aiOutcome),
                  _buildHumanStatusBadge(report.humanReviewStatus),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Reviewer: ${report.assignedEngineerName ?? "Unassigned"}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      color: const Color(0xFF4B5563),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => onOpenReportDetails(report),
                    child: const Text('Inspect Report'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tableHeaderCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Text(
        text,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF6B7280),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildAiOutcomeBadge(AiOutcome outcome) {
    Color bg;
    Color fg;
    IconData icon;

    switch (outcome) {
      case AiOutcome.reviewRequired:
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        icon = Icons.warning_amber_rounded;
        break;
      case AiOutcome.insufficientInformation:
        bg = const Color(0xFFFFEDD5);
        fg = const Color(0xFFC2410C);
        icon = Icons.help_outline_rounded;
        break;
      case AiOutcome.noIssuesFound:
        bg = const Color(0xFFECFDF5);
        fg = const Color(0xFF047857);
        icon = Icons.check_circle_outline_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            outcome.label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHumanStatusBadge(HumanReviewStatus status) {
    Color bg;
    Color fg;

    switch (status) {
      case HumanReviewStatus.awaitingReview:
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFB91C1C);
        break;
      case HumanReviewStatus.inReview:
        bg = const Color(0xFFEFF6FF);
        fg = const Color(0xFF1D4ED8);
        break;
      case HumanReviewStatus.reviewed:
        bg = const Color(0xFFECFDF5);
        fg = const Color(0xFF047857);
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status.label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}
