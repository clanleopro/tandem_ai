import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/constants/app_colors.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/section_data.dart';
import '../pages/login_page.dart';

/// Widget-level session gate protecting engineer-only screens.
/// Displays a loading screen while session restoration is pending, redirects
/// unauthenticated or invalid sessions to [AppRoutes.login] without ever
/// flashing dummy engineer data, and renders [child] only when an authenticated
/// engineer session and token are active.
class EngineerAuthGate extends StatelessWidget {
  final Widget child;

  const EngineerAuthGate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final session = SectionData.instance;
      if (session.isRestoringSession.value) {
        return const Scaffold(
          backgroundColor: AppColors.workspaceBackground,
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppColors.primaryRed),
                SizedBox(height: 16),
                Text('Restoring engineer session...'),
              ],
            ),
          ),
        );
      }

      final hasToken =
          Get.isRegistered<ApiService>() && Get.find<ApiService>().hasToken;
      final bool isEngineerAuthenticated =
          session.isLoggedIn.value &&
          !session.isDemo.value &&
          session.role.value == AuthRole.engineer &&
          session.currentEngineer.isNotEmpty &&
          hasToken;

      if (!isEngineerAuthenticated) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final apiHasToken =
              Get.isRegistered<ApiService>() && Get.find<ApiService>().hasToken;
          if (!SectionData.instance.isRestoringSession.value &&
              (!SectionData.instance.isLoggedIn.value ||
                  SectionData.instance.isDemo.value ||
                  SectionData.instance.role.value != AuthRole.engineer ||
                  SectionData.instance.currentEngineer.isEmpty ||
                  !apiHasToken)) {
            if (Get.currentRoute != AppRoutes.login) {
              Get.offAllNamed(AppRoutes.login);
            }
          }
        });
        return const LoginPage();
      }

      return child;
    });
  }
}
