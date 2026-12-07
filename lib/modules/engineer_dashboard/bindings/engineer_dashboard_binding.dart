import 'package:get/get.dart';

import '../controllers/engineer_dashboard_controller.dart';

class EngineerDashboardBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<EngineerDashboardController>(
      () => EngineerDashboardController(),
    );
  }
}
