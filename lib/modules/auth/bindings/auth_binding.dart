import 'package:get/get.dart';

import '../../../data/services/api_service.dart';
import '../../../data/services/client_session_service.dart';
import '../../../data/services/section_data.dart';
import '../../demo_store/demo_store.dart';
import '../controllers/auth_controller.dart';
import '../controllers/client_auth_controller.dart';
import '../controllers/company_auth_controller.dart';
import '../controllers/engineer_auth_controller.dart';
import '../controllers/user_auth_controller.dart';

class AuthBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<SectionData>())
      Get.put<SectionData>(SectionData(), permanent: true);
    if (!Get.isRegistered<ApiService>())
      Get.put<ApiService>(ApiService(), permanent: true);
    if (!Get.isRegistered<ClientSessionService>()) {
      Get.put<ClientSessionService>(
        ClientSessionService(
          api: Get.find<ApiService>(),
          session: Get.find<SectionData>(),
        ),
        permanent: true,
      );
    }
    if (!Get.isRegistered<DemoStore>())
      Get.put<DemoStore>(DemoStore(), permanent: true);
    if (!Get.isRegistered<ClientAuthController>()) {
      Get.lazyPut<ClientAuthController>(
        () => ClientAuthController(
          api: Get.find<ApiService>(),
          session: Get.find<SectionData>(),
        ),
        fenix: true,
      );
    }
    if (!Get.isRegistered<CompanyAuthControllers>()) {
      Get.lazyPut<CompanyAuthControllers>(
        () => CompanyAuthControllers(
          api: Get.find<ApiService>(),
          session: Get.find<SectionData>(),
        ),
        fenix: true,
      );
    }
    if (!Get.isRegistered<EngineerAuthController>()) {
      Get.lazyPut<EngineerAuthController>(
        () => EngineerAuthController(
          api: Get.find<ApiService>(),
          session: Get.find<SectionData>(),
        ),
        fenix: true,
      );
    }
    if (!Get.isRegistered<UserAuthController>())
      Get.lazyPut<UserAuthController>(() => UserAuthController(), fenix: true);
    if (!Get.isRegistered<AuthController>())
      Get.put<AuthController>(AuthController(), permanent: true);
  }
}
