import 'package:get/get.dart';

import '../controllers/analysis_controller.dart';

class AnalysisBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<AnalysisController>()) {
      Get.lazyPut<AnalysisController>(() => AnalysisController(), fenix: true);
    }
  }
}
