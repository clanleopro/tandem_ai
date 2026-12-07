import 'package:get/get.dart';
import 'package:project_tandem/modules/auth/controllers/role_auth_controller.dart';

import '../../../data/models/client_account_model.dart';
import '../../../data/services/api_endpoint.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/client_session_service.dart';
import '../../../data/services/section_data.dart';

class ClientAuthController extends RoleAuthController {
  final ApiService api;
  final SectionData session;
  final ClientSessionService sessionService;

  ClientAuthController({
    required this.api,
    required this.session,
    ClientSessionService? sessionService,
  }) : sessionService = sessionService ?? Get.find<ClientSessionService>();

  Future<bool> login({
    required String loginId,
    required String password,
  }) => perform(() async {
    if (isClosed) {
      throw const ApiException('This login screen is no longer active.');
    }
    final identifier = loginId.trim();
    if (identifier.isEmpty || password.isEmpty) {
      throw const ApiException('Enter your client login ID and password.');
    }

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
      ApiEndpoint.clientAuth,
      body: {
        'loginId': identifier,
        'password': password, // Preserve the exact entered password.
      },
    );
    checkContext();

    if (response is! Map) {
      throw const FormatException(
        'The server returned an invalid client login response.',
      );
    }
    if (response.containsKey('success') && response['success'] != true) {
      final message = response['message'];
      throw ApiException(
        message is String && message.trim().isNotEmpty
            ? message
            : 'Client login failed.',
      );
    }
    final data = response['data'];
    if (data is! Map || data['client'] is! Map) {
      throw const FormatException('Login response is missing client data.');
    }
    final token = data['accessToken'];
    if (token is! String || token.trim().isEmpty) {
      throw const FormatException('Login response is missing an access token.');
    }
    final refresh = data['refreshToken'];
    if (refresh != null && refresh is! String) {
      throw const FormatException(
        'Login response contains an invalid refresh token.',
      );
    }

    final ClientAccount account;
    try {
      account = ClientAccount.fromJson(
        Map<String, dynamic>.from(data['client'] as Map),
      );
    } on TypeError {
      throw const FormatException(
        'Login response contains invalid client field types.',
      );
    }

    final accessToken = token.trim();
    final refreshStr = refresh is String && refresh.trim().isNotEmpty
        ? refresh.trim()
        : null;

    // Persist before committing in-memory session state and navigating.
    try {
      await sessionService.saveClientSession(
        client: account,
        accessToken: accessToken,
        refreshToken: refreshStr,
      );
    } catch (_) {
      throw const ApiException(
        'Could not persist client session. Please retry.',
      );
    }
    checkContext();

    // Store only explicitly modeled client fields, not the raw API response.
    api.setToken(accessToken);
    session.startClient(account, refreshToken: refreshStr);
  });
}
