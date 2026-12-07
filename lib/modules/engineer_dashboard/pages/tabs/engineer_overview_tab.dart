import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../data/models/client_assignment_model.dart';
import '../../../../data/models/shared_report_model.dart';
import '../../controllers/engineer_dashboard_controller.dart';
import '../../models/engineer_dashboard_models.dart';

class EngineerOverviewTab extends StatelessWidget {
  const EngineerOverviewTab({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<EngineerDashboardController>();

    return Obx(() {
      if (controller.isRestoringSession) {
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primaryRed),
        );
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildWelcomeBanner(controller),
            const SizedBox(height: 24),
            _buildStatCards(controller),
            const SizedBox(height: 28),

            // Recent Shared Reports Preview
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Shared Reports',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF111827),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => controller.setTab(EngineerTab.sharedReports),
                  child: const Text('View all reports'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (controller.isLoadingSharedReports.value &&
                controller.sharedReports.isEmpty)
              _buildLoadingCard('Loading shared reports...')
            else if (controller.sharedReports.isEmpty)
              _buildEmptyState('No shared reports yet.')
            else
              _buildSharedReportsPreview(
                controller,
                controller.sharedReports.take(3).toList(),
              ),
            const SizedBox(height: 28),

            // Assigned Clients Preview
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Assigned Clients',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF111827),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      controller.setTab(EngineerTab.assignedClients),
                  child: const Text('View all clients'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (controller.isLoadingAssignedClients.value &&
                controller.assignedClients.isEmpty)
              _buildLoadingCard('Loading assigned clients...')
            else if (controller.assignedClients.isEmpty)
              _buildEmptyState('No clients assigned yet.')
            else
              _buildAssignedClientsPreview(
                controller.assignedClients.take(3).toList(),
              ),
          ],
        ),
      );
    });
  }

  Widget _buildWelcomeBanner(EngineerDashboardController controller) {
    final engineer = controller.currentEngineer;
    final name = engineer != null && engineer.name.trim().isNotEmpty
        ? engineer.name.trim()
        : 'Engineer';
    final email = engineer?.email.trim() ?? '';
    final status = engineer?.status.trim() ?? '';

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E2028), Color(0xFF111216)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF2E323E)),
      ),
      child: Wrap(
        spacing: 20,
        runSpacing: 16,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Welcome back, $name',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    if (status.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF065F46),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          status.toUpperCase(),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF6EE7B7),
                          ),
                        ),
                      ),
                  ],
                ),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    email,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      color: const Color(0xFF9CA3AF),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'View clients assigned to your account and open analysis reports shared with you.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: const Color(0xFFD1D5DB),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: () => controller.setTab(EngineerTab.sharedReports),
            icon: const Icon(Icons.description_outlined, size: 18),
            label: const Text('View Shared Reports'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryRed,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              textStyle: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCards(EngineerDashboardController controller) {
    final totalClients = controller.assignedClients.length;
    final totalSharedReports = controller.sharedReports.length;
    final pendingSharedReports = controller.sharedReports
        .where((r) => r.status.trim().toUpperCase() == 'PENDING')
        .length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 900
            ? 3
            : (constraints.maxWidth > 550 ? 2 : 1);

        return GridView.count(
          crossAxisCount: crossAxisCount,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 2.3,
          children: [
            _buildStatCard(
              title: 'Assigned Clients',
              value: '$totalClients',
              subtitle: 'Allocated to your account',
              icon: Icons.business_outlined,
              color: const Color(0xFF3B82F6),
            ),
            _buildStatCard(
              title: 'Shared Reports',
              value: '$totalSharedReports',
              subtitle: 'Received from clients',
              icon: Icons.description_outlined,
              color: const Color(0xFF8B5CF6),
            ),
            _buildStatCard(
              title: 'Pending Shared Reports',
              value: '$pendingSharedReports',
              subtitle: 'Share status: PENDING',
              icon: Icons.hourglass_empty,
              color: const Color(0xFFF59E0B),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF111827),
                  ),
                ),
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF4B5563),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitle,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: const Color(0xFF9CA3AF),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSharedReportsPreview(
    EngineerDashboardController controller,
    List<SharedReportModel> items,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 680
            ? 1
            : (constraints.maxWidth < 1100 ? 2 : 3);
        const spacing = 16.0;
        final width =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items.map((item) {
            final report = item.analysisedReport;
            return SizedBox(
              width: width,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            report.documentName.isNotEmpty
                                ? report.documentName
                                : 'Untitled Report',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF111827),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: item.status.toUpperCase() == 'PENDING'
                                ? const Color(0xFFFEF3C7)
                                : const Color(0xFFF3F4F6),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.status,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: item.status.toUpperCase() == 'PENDING'
                                  ? const Color(0xFF92400E)
                                  : const Color(0xFF374151),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.client.name.isNotEmpty
                          ? 'From ${item.client.name}'
                          : item.client.email,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: const Color(0xFF6B7280),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () {
                        controller.openSharedReport(item);
                        controller.setTab(EngineerTab.sharedReports);
                      },
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: const Text('Open report'),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildAssignedClientsPreview(List<ClientAssignmentModel> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 680
            ? 1
            : (constraints.maxWidth < 1100 ? 2 : 3);
        const spacing = 16.0;
        final width =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items.map((assignment) {
            final client = assignment.client;
            return SizedBox(
              width: width,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            client.name.isNotEmpty ? client.name : 'Client',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF111827),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: assignment.status.toUpperCase() == 'PENDING'
                                ? const Color(0xFFFEF3C7)
                                : const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            assignment.status,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color:
                                  assignment.status.toUpperCase() == 'PENDING'
                                  ? const Color(0xFF92400E)
                                  : const Color(0xFF047857),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      client.email,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: const Color(0xFF6B7280),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildLoadingCard(String label) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryRed),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: const Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Center(
        child: Text(
          text,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            color: const Color(0xFF9CA3AF),
          ),
        ),
      ),
    );
  }
}
