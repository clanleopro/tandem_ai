import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/tandem_logo.dart';
import '../controllers/company_dashboard_controller.dart';
import '../models/company_dashboard_models.dart';

class CompanyDashboardSidebar extends StatelessWidget {
  final VoidCallback? onItemSelected;

  const CompanyDashboardSidebar({super.key, this.onItemSelected});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<CompanyDashboardController>();

    return Container(
      width: 250,
      color: AppColors.sidebarBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Logo Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: TandemLogo(
              isDarkBadge: false,
              onTap: () {
                controller.setTab(CompanyDashboardTab.overview);
                onItemSelected?.call();
              },
            ),
          ),

          // Navigation Links
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _buildNavItem(
                  controller: controller,
                  tab: CompanyDashboardTab.overview,
                  icon: Icons.dashboard_outlined,
                  activeIcon: Icons.dashboard,
                  title: 'Overview',
                ),
                const SizedBox(height: 4),
                _buildNavItem(
                  controller: controller,
                  tab: CompanyDashboardTab.engineers,
                  icon: Icons.people_outline,
                  activeIcon: Icons.people,
                  title: 'Engineers',
                  badgeTextBuilder: () =>
                      controller.isLoadingEngineers.value &&
                          controller.engineers.isEmpty
                      ? '…'
                      : '${controller.engineers.length}',
                ),
                const SizedBox(height: 4),
                _buildNavItem(
                  controller: controller,
                  tab: CompanyDashboardTab.clients,
                  icon: Icons.people_alt_outlined,
                  activeIcon: Icons.people_alt,
                  title: 'Clients',
                  badgeTextBuilder: () => '${controller.totalClientsCount}',
                ),
                const SizedBox(height: 4),
                _buildNavItem(
                  controller: controller,
                  tab: CompanyDashboardTab.reports,
                  icon: Icons.assignment_outlined,
                  activeIcon: Icons.assignment,
                  title: 'Audit Reports',
                  badgeTextBuilder: () => controller.awaitingReviewCount > 0
                      ? '${controller.awaitingReviewCount}'
                      : null,
                  badgeColor: AppColors.primaryRed,
                ),
                const SizedBox(height: 4),
                _buildNavItem(
                  controller: controller,
                  tab: CompanyDashboardTab.settings,
                  icon: Icons.business_outlined,
                  activeIcon: Icons.business,
                  title: 'Company Settings',
                ),
                const SizedBox(height: 16),
                const Divider(color: Color(0xFF22242B), height: 1),
                const SizedBox(height: 16),

                // Link to regular Document Analysis workspace
                _buildSidebarAction(
                  icon: Icons.analytics_outlined,
                  title: 'Document Review',
                  subtitle: 'Open Analysis Workspace',
                  onTap: () {
                    onItemSelected?.call();
                    Get.toNamed(AppRoutes.workspace);
                  },
                ),
              ],
            ),
          ),

          // Bottom Session & Sign Out
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Color(0xFF22242B), width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Obx(
                  () => Text(
                    controller.profile.value.name,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Demo Administrator',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppColors.sidebarTextMuted,
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => _showSignOutDialog(context, controller),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 4,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.logout_rounded,
                          size: 16,
                          color: Color(0xFFEF4444),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Sign out',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFFEF4444),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem({
    required CompanyDashboardController controller,
    required CompanyDashboardTab tab,
    required IconData icon,
    required IconData activeIcon,
    required String title,
    String? Function()? badgeTextBuilder,
    Color? badgeColor,
  }) {
    return Obx(() {
      final isActive = controller.currentTab.value == tab;
      // Evaluate inside Obx so asynchronous list changes update the badge.
      final badgeText = badgeTextBuilder?.call();

      return InkWell(
        onTap: () {
          controller.setTab(tab);
          onItemSelected?.call();
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFF1E2028) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isActive ? const Color(0xFF2E313D) : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isActive ? activeIcon : icon,
                size: 18,
                color: isActive ? Colors.white : AppColors.sidebarTextMuted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    color: isActive ? Colors.white : AppColors.sidebarTextMuted,
                  ),
                ),
              ),
              if (badgeText != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor ?? const Color(0xFF2D303C),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badgeText,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildSidebarAction({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF171920),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF252834)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: const Color(0xFFFF3838)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      color: AppColors.sidebarTextMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 16,
              color: AppColors.sidebarTextMuted,
            ),
          ],
        ),
      ),
    );
  }

  void _showSignOutDialog(
    BuildContext context,
    CompanyDashboardController controller,
  ) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Sign out of demo dashboard?',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF111827),
          ),
        ),
        content: Text(
          'This will end your current demo session and return to the company login screen. In-memory changes will reset.',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            color: const Color(0xFF4B5563),
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF6B7280),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              controller.signOut();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Sign out',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
