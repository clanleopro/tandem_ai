import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/constants/app_strings.dart';
import 'bindings/initial_binding.dart';
import 'routes/app_pages.dart';
import 'theme/app_theme.dart';

/// The root application widget configured with GetX state management,
/// theme, bindings, and named route navigation.
class ProjectTandemApp extends StatelessWidget {
  final String? initialRoute;

  const ProjectTandemApp({super.key, this.initialRoute});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: AppStrings.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialBinding: InitialBinding(),
      initialRoute: initialRoute ?? AppPages.initial,
      getPages: AppPages.routes,
    );
  }
}
