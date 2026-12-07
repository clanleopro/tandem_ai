import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../data/services/section_data.dart';
import '../pages/login_page.dart';

/// Widget-level session gate protecting client-only screens (Workspace and Report).
/// Avoids GetMiddleware. Directly opening protected URLs without an active client
/// session displays Login without briefly exposing protected screens and synchronizes
/// route history to [AppRoutes.login].
class ClientAuthGate extends StatelessWidget {
  final Widget child;

  const ClientAuthGate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final session = SectionData.instance;
      if (session.isRestoringSession.value) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final bool isClientAuthenticated =
          session.isLoggedIn.value &&
          session.role.value == AuthRole.client &&
          session.currentClient.isNotEmpty;

      if (!isClientAuthenticated) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!SectionData.instance.isLoggedIn.value ||
              SectionData.instance.role.value != AuthRole.client ||
              SectionData.instance.currentClient.isEmpty) {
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
