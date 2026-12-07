import 'package:get/get.dart';

import '../../core/services/app_controller.dart';
import '../../modules/auth/bindings/auth_binding.dart';

class InitialBinding extends Bindings {
  @override
  void dependencies() {
    // Session, API service, client session service and auth controllers must be ready first.
    AuthBinding().dependencies();

    // Backward compatibility bridge.
    if (!Get.isRegistered<AppController>()) {
      Get.put<AppController>(AppController(), permanent: true);
    }
  }
}
