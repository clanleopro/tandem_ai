import '../../../data/services/api_service.dart';
import 'role_auth_controller.dart';

class UserAuthController extends RoleAuthController {
  Future<bool> login({required String email, required String password}) =>
      perform(() async {
        throw const ApiException('User login API has not been connected yet.');
      });

  Future<bool> loginWithGoogle() => perform(() async {
    throw const ApiException('Google sign-in has not been connected yet.');
  });
}
