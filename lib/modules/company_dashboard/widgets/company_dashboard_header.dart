import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../controllers/company_dashboard_controller.dart';
import '../models/company_dashboard_models.dart';

class CompanyDashboardHeader extends StatelessWidget {
  final VoidCallback? onOpenDrawer;

  const CompanyDashboardHeader({super.key, this.onOpenDrawer});

  String _getTabTitle(CompanyDashboardTab tab) {
    switch (tab) {
      case CompanyDashboardTab.overview:
        return 'Overview';
      case CompanyDashboardTab.engineers:
        return 'Engineers Management';
      case CompanyDashboardTab.clients:
        return 'Company Clients';
      case CompanyDashboardTab.reports:
        return 'Audit Reports';
      case CompanyDashboardTab.settings:
        return 'Company Settings';
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<CompanyDashboardController>();
    final isCompact = MediaQuery.of(context).size.width < 1000;

    return Container(
      height: 64,
      padding: EdgeInsets.symmetric(horizontal: isCompact ? 16 : 32),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1)),
      ),
      child: Row(
        children: [
          if (isCompact) ...[
            IconButton(
              icon: const Icon(Icons.menu, color: Color(0xFF111827)),
              onPressed: onOpenDrawer,
              tooltip: 'Open navigation',
            ),
            const SizedBox(width: 8),
          ],

          // Title & Company Name
          Expanded(
            child: Obx(() {
              final tab = controller.currentTab.value;
              final company = controller.profile.value.name;

              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _getTabTitle(tab),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: isCompact ? 16 : 18,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF111827),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Demo badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Text(
                          'DEMO',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF92400E),
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!isCompact)
                    Text(
                      company,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: const Color(0xFF6B7280),
                      ),
                    ),
                ],
              );
            }),
          ),

          // Quick Reset Demo Action
          IconButton(
            onPressed: controller.resetToDefaults,
            icon: const Icon(
              Icons.restart_alt_rounded,
              size: 20,
              color: Color(0xFF6B7280),
            ),
            tooltip: 'Reset demo mock records',
          ),
          const SizedBox(width: 8),

          // Admin Profile Avatar
          PopupMenuButton<String>(
            tooltip: 'Admin profile menu',
            offset: const Offset(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            elevation: 4,
            color: Colors.white,
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      controller.profile.value.adminName,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF111827),
                      ),
                    ),
                    Text(
                      controller.profile.value.adminEmail,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    const Icon(
                      Icons.settings_outlined,
                      size: 16,
                      color: Color(0xFF374151),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Company Settings',
                      style: GoogleFonts.plusJakartaSans(fontSize: 13),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    const Icon(
                      Icons.refresh_rounded,
                      size: 16,
                      color: Color(0xFF374151),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Reset Demo Data',
                      style: GoogleFonts.plusJakartaSans(fontSize: 13),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'signout',
                child: Row(
                  children: [
                    const Icon(
                      Icons.logout,
                      size: 16,
                      color: Color(0xFFEF4444),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Sign out',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: const Color(0xFFEF4444),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            onSelected: (value) {
              if (value == 'settings') {
                controller.setTab(CompanyDashboardTab.settings);
              } else if (value == 'reset') {
                controller.resetToDefaults();
              } else if (value == 'signout') {
                controller.signOut();
              }
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFF1F2937),
                  child: Text(
                    'DA',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                if (!isCompact) ...[
                  const SizedBox(width: 10),
                  Text(
                    controller.profile.value.adminName,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.arrow_drop_down,
                    size: 18,
                    color: Color(0xFF6B7280),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
