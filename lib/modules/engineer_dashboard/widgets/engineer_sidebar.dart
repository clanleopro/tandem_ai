import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../controllers/engineer_dashboard_controller.dart';
import '../models/engineer_dashboard_models.dart';

class EngineerSidebar extends StatelessWidget {
  final VoidCallback? onItemSelected;
  const EngineerSidebar({super.key, this.onItemSelected});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<EngineerDashboardController>();
    return Container(
      width: 250,
      color: const Color(0xFF131418),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                '● Tandem',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'ENGINEER WORKSPACE',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  color: const Color(0xFF9CA3AF),
                  letterSpacing: 1.2,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                child: Obx(() {
                  final selected = controller.currentTab.value;
                  final clientsCount = controller.assignedClients.length;
                  final reportsCount = controller.sharedReports.length;

                  return Column(
                    children: [
                      _item(
                        controller,
                        selected,
                        EngineerTab.overview,
                        'Overview',
                        Icons.dashboard_outlined,
                      ),
                      _item(
                        controller,
                        selected,
                        EngineerTab.assignedClients,
                        'Assigned Clients',
                        Icons.business_outlined,
                        badgeCount: clientsCount,
                      ),
                      _item(
                        controller,
                        selected,
                        EngineerTab.sharedReports,
                        'Shared Reports',
                        Icons.description_outlined,
                        badgeCount: reportsCount,
                      ),
                      _item(
                        controller,
                        selected,
                        EngineerTab.myProfile,
                        'My Profile',
                        Icons.person_outline,
                      ),
                    ],
                  );
                }),
              ),
            ),
            const Divider(color: Color(0xFF2D2F37)),
            Padding(
              padding: const EdgeInsets.all(12),
              child: ListTile(
                leading: const Icon(Icons.logout, color: Color(0xFF9CA3AF)),
                title: Text(
                  'Sign out',
                  style: GoogleFonts.plusJakartaSans(
                    color: const Color(0xFF9CA3AF),
                  ),
                ),
                onTap: () {
                  onItemSelected?.call();
                  controller.signOut();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(
    EngineerDashboardController controller,
    EngineerTab selected,
    EngineerTab tab,
    String title,
    IconData icon, {
    int badgeCount = 0,
  }) {
    final active = selected == tab;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        selected: active,
        selectedTileColor: const Color(0xFF25262E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: Icon(
          icon,
          size: 21,
          color: active ? Colors.white : const Color(0xFF9CA3AF),
        ),
        title: Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? Colors.white : const Color(0xFF9CA3AF),
          ),
        ),
        trailing: badgeCount > 0
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF2D2F37),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$badgeCount',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              )
            : null,
        onTap: () {
          controller.setTab(tab);
          onItemSelected?.call();
        },
      ),
    );
  }
}
