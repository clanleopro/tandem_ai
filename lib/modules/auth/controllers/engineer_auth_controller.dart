import 'package:get/get.dart';

import '../../../data/models/engineer_account_model.dart';
import '../../../data/services/api_endpoint.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/client_session_service.dart';
import '../../../data/services/section_data.dart';
import 'role_auth_controller.dart';

class EngineerAuthController extends RoleAuthController {
  final ApiService api;
  final SectionData session;

  EngineerAuthController({required this.api, required this.session});

  /// email remains an optional compatibility alias for old callers. The actual
  /// engineer request always sends loginId, never email. New callers use loginId.
  Future<bool> login({
    String? loginId,
    String? email,
    required String password,
  }) => perform(() async {
    if (isClosed)
      throw const ApiException('This login screen is no longer active.');
    final identifier = (loginId ?? email ?? '').trim();
    if (identifier.isEmpty) {
      throw const ApiException('Enter your engineer login ID.');
    }
    if (password.isEmpty) throw const ApiException('Enter your password.');

    final revision = session.revision;
    final tokenBeforeRequest = api.token;
    void checkContext() {
      if (isClosed ||
          session.revision != revision ||
          api.token != tokenBeforeRequest) {
        throw const ApiException(
          'Your session changed while signing in. Please sign in again if needed.',
        );
      }
    }

    final response = await api.post(
      ApiEndpoint.engineersLogin,
      body: <String, dynamic>{
        'loginId': identifier,
        'password': password, // Preserve the exact entered password.
      },
    );
    checkContext();

    if (response is! Map) {
      throw const FormatException(
        'The server returned an invalid engineer login response.',
      );
    }
    if (response.containsKey('success') && response['success'] != true) {
      final message = response['message'];
      throw ApiException(
        message is String && message.trim().isNotEmpty
            ? message
            : 'Engineer login failed.',
      );
    }
    final data = response['data'];
    if (data is! Map || data['engineer'] is! Map) {
      throw const FormatException(
        'Login response is missing engineer account data.',
      );
    }
    final accessToken = data['accessToken'];
    if (accessToken is! String || accessToken.trim().isEmpty) {
      throw const FormatException('Login response is missing an access token.');
    }
    final refresh = data['refreshToken'];
    if (refresh != null && refresh is! String) {
      throw const FormatException(
        'Login response contains an invalid refresh token.',
      );
    }

    final EngineerAccountModel account;
    try {
      account = EngineerAccountModel.fromJson(
        Map<String, dynamic>.from(data['engineer'] as Map),
      );
    } on TypeError {
      throw const FormatException(
        'Login response contains invalid engineer field types.',
      );
    }
    if (!account.isActive) {
      throw const ApiException(
        'Your engineer account is not active. Contact your company administrator.',
      );
    }

    checkContext();
    final refreshTokenStr = refresh is String && refresh.trim().isNotEmpty
        ? refresh.trim()
        : null;

    // Persist the engineer session and clear any stale client session storage.
    try {
      if (Get.isRegistered<ClientSessionService>()) {
        await Get.find<ClientSessionService>().saveEngineerSession(
          engineer: account,
          accessToken: accessToken.trim(),
          refreshToken: refreshTokenStr,
        );
      }
    } catch (_) {
      throw const ApiException(
        'Could not persist engineer session. Please retry.',
      );
    }
    checkContext();

    api.setToken(accessToken.trim());
    session.startEngineer(account, refreshToken: refreshTokenStr);
  });
}
