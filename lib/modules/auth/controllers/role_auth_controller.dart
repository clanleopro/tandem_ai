import 'package:get/get.dart';

import '../../../data/services/api_service.dart';

abstract class RoleAuthController extends GetxController {
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  Future<bool> perform(Future<void> Function() action) async {
    if (isLoading.value) return false;
    isLoading.value = true;
    errorMessage.value = '';
    try {
      await action();
      return true;
    } on ApiException catch (error) {
      errorMessage.value = error.message;
      return false;
    } on FormatException catch (error) {
      errorMessage.value = error.message;
      return false;
    } catch (_) {
      errorMessage.value = 'Unable to sign in. Please try again.';
      return false;
    } finally {
      isLoading.value = false;
    }
  }
}
