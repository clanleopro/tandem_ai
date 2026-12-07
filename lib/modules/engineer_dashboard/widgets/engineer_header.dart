import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../controllers/engineer_dashboard_controller.dart';
import '../models/engineer_dashboard_models.dart';

class EngineerHeader extends StatelessWidget {
  final VoidCallback? onOpenDrawer;
  const EngineerHeader({super.key, this.onOpenDrawer});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<EngineerDashboardController>();
    return Obx(() {
      final title = switch (controller.currentTab.value) {
        EngineerTab.overview => 'Engineer Overview',
        EngineerTab.assignedClients => 'Assigned Clients',
        EngineerTab.sharedReports => 'Shared Reports',
        EngineerTab.myProfile => 'My Profile',
      };
      final engineer = controller.currentEngineer;
      final displayName = engineer != null && engineer.name.trim().isNotEmpty
          ? engineer.name.trim().split(RegExp(r'\s+')).first
          : 'Engineer';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
        ),
        child: Row(
          children: [
            if (onOpenDrawer != null) ...[
              IconButton(onPressed: onOpenDrawer, icon: const Icon(Icons.menu)),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                title,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: () => controller.setTab(EngineerTab.myProfile),
              icon: CircleAvatar(
                radius: 16,
                backgroundColor: const Color(0xFFF3F4F6),
                child: Text(
                  engineer?.initials ?? 'E',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF111827),
                  ),
                ),
              ),
              label: Text(
                displayName,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF111827),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}
