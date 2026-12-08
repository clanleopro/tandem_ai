import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';

import 'app/app.dart';
import 'app/routes/app_routes.dart';
import 'data/services/api_service.dart';
import 'data/services/client_session_service.dart';
import 'data/services/section_data.dart';

export 'app/app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: "app.env");

  // Register foundational services before restoring session
  final sectionData = Get.put<SectionData>(SectionData(), permanent: true);
  final apiService = Get.put<ApiService>(ApiService(), permanent: true);
  final sessionService = Get.put<ClientSessionService>(
    ClientSessionService(api: apiService, session: sectionData),
    permanent: true,
  );

  // Restore saved client or engineer session before deciding initial screen
  final AuthRole? restoredRole = await sessionService.restoreAnySession();
  final String initialRoute = switch (restoredRole) {
    AuthRole.client => AppRoutes.workspace,
    AuthRole.engineer => AppRoutes.engineerDashboard,
    _ => AppRoutes.login,
  };

  runApp(ProjectTandemApp(initialRoute: initialRoute));
}
