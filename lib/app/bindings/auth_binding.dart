import 'package:get/get.dart';

import '../../data/services/api_service.dart';
import '../../data/services/section_data.dart';
import '../../modules/auth/controllers/auth_controller.dart';
import '../../modules/auth/controllers/client_auth_controller.dart';
import '../../modules/auth/controllers/company_auth_controller.dart';
import '../../modules/auth/controllers/engineer_auth_controller.dart';
import '../../modules/auth/controllers/user_auth_controller.dart';
import '../../modules/demo_store/demo_store.dart';

class AuthBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<SectionData>())
      Get.put(SectionData(), permanent: true);
    if (!Get.isRegistered<ApiService>()) Get.put(ApiService(), permanent: true);
    if (!Get.isRegistered<DemoStore>()) Get.put(DemoStore(), permanent: true);
    if (!Get.isRegistered<ClientAuthController>()) {
      Get.lazyPut(
        () => ClientAuthController(
          api: Get.find<ApiService>(),
          session: Get.find<SectionData>(),
        ),
        fenix: true,
      );
    }
    if (!Get.isRegistered<CompanyAuthControllers>()) {
      Get.lazyPut(
        () => CompanyAuthControllers(
          api: Get.find<ApiService>(),
          session: Get.find<SectionData>(),
        ),
        fenix: true,
      );
    }
    if (!Get.isRegistered<EngineerAuthController>()) {
      Get.lazyPut(
        () => EngineerAuthController(
          api: Get.find<ApiService>(),
          session: Get.find<SectionData>(),
        ),
        fenix: true,
      );
    }
    if (!Get.isRegistered<UserAuthController>())
      Get.lazyPut(() => UserAuthController(), fenix: true);
    if (!Get.isRegistered<AuthController>())
      Get.lazyPut(() => AuthController(), fenix: true);
  }
}
