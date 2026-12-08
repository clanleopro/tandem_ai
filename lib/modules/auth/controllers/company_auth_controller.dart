import 'package:get/get.dart';
import 'package:project_tandem/modules/auth/controllers/role_auth_controller.dart';

import '../../../data/models/company_account_model.dart';
import '../../../data/services/api_endpoint.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/client_session_service.dart';
import '../../../data/services/section_data.dart';

class CompanyAuthControllers extends RoleAuthController {
  final ApiService api;
  final SectionData session;
  CompanyAuthControllers({required this.api, required this.session});

  /// Optional website: accept a bare domain and normalize it for the API.
  static String normalizeCompanyWebsite(String value) {
    final input = value.trim();
    if (input.isEmpty) return '';
    if (RegExp(r'\s').hasMatch(input) || input.contains('\\')) {
      throw const FormatException('Enter a valid company website.');
    }
    final candidate = input.startsWith('//')
        ? 'https:$input'
        : input.contains('://')
        ? input
        : 'https://$input';
    final uri = Uri.tryParse(candidate);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.scheme.toLowerCase() != 'http' &&
            uri.scheme.toLowerCase() != 'https')) {
      throw const FormatException('Enter a valid company website.');
    }
    final host = uri.host.toLowerCase();
    final labels = host.split('.');
    final labelPattern = RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$');
    final tldPattern = RegExp(r'^(?:[a-z]{2,63}|xn--[a-z0-9-]{2,59})$');
    if (host.length > 253 ||
        labels.length < 2 ||
        labels.any((label) => !labelPattern.hasMatch(label)) ||
        !tldPattern.hasMatch(labels.last) ||
        (uri.hasPort && (uri.port < 1 || uri.port > 65535))) {
      throw const FormatException('Enter a valid company website.');
    }
    return uri.replace(scheme: uri.scheme.toLowerCase(), host: host).toString();
  }

  static String? validateCompanyWebsite(String? value) {
    try {
      normalizeCompanyWebsite(value ?? '');
      return null;
    } on FormatException {
      return 'Enter a valid website, e.g. clanlya.com.';
    }
  }

  /// Register and immediately establish the company session from the response.
  Future<bool> createAccount({
    required String companyName,
    required String companyMail,
    String companyWebsite = '',
    required String companyAddress,
    required String administratorName,
    required String password,
  }) => perform(() async {
    final name = companyName.trim();
    final email = companyMail.trim().toLowerCase();
    final String website;
    try {
      website = normalizeCompanyWebsite(companyWebsite);
    } on FormatException {
      throw const ApiException('Enter a valid website, e.g. clanlya.com.');
    }
    final address = companyAddress.trim();
    final admin = administratorName.trim();
    if (name.isEmpty || email.isEmpty || address.isEmpty || admin.isEmpty) {
      throw const ApiException('Complete all company account fields.');
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      throw const ApiException('Enter a valid company email address.');
    }
    if (password.length < 8) {
      throw const ApiException('Use at least 8 characters for your password.');
    }
    final revision = session.revision;
    final tokenBeforeRequest = api.token;
    final response = await api.post(
      ApiEndpoint.createCompanyAccount,
      body: {
        "companyName": name,
        "companyMail": email,
        if (website.isNotEmpty) "companyWebsite": website,
        "companyAddress": address,
        "administratorName": admin,
        "password": password, // Preserve the password exactly as entered.
      },
    );
    await _acceptCompanyResponse(
      response,
      revision: revision,
      tokenBeforeRequest: tokenBeforeRequest,
      registration: true,
    );
  });

  /// Authenticate every company account through the real backend endpoint.
  /// This flow is independent of ENABLE_DEMO_AUTH.
  Future<bool> login({required String email, required String password}) =>
      perform(() async {
        final identifier = email.trim().toLowerCase();
        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(identifier)) {
          throw const ApiException('Enter a valid company email address.');
        }
        if (password.isEmpty) throw const ApiException('Enter your password.');
        final revision = session.revision;
        final tokenBeforeRequest = api.token;
        final response = await api.post(
          ApiEndpoint.loginCompanyAccount,
          body: {'email': identifier, 'password': password},
        );
        await _acceptCompanyResponse(
          response,
          revision: revision,
          tokenBeforeRequest: tokenBeforeRequest,
          registration: false,
        );
      });

  /// Shared response handling for signup and login. No raw response/hash is kept.
  Future<void> _acceptCompanyResponse(
    dynamic response, {
    required int revision,
    required String? tokenBeforeRequest,
    required bool registration,
  }) async {
    final operation = registration ? 'registration' : 'login';
    final retryHint = registration
        ? 'Check whether the account was created before retrying.'
        : 'Please try signing in again.';
    if (response is Map && response['success'] == false) {
      throw ApiException(
        response['message']?.toString() ?? 'Company $operation failed.',
      );
    }
    if (response is! Map || response['data'] is! Map) {
      throw ApiException(
        'The server returned an invalid company $operation response. $retryHint',
      );
    }
    final data = response['data'] as Map;
    final rawCompany = data['company'];
    final accessToken = data['accessToken'];
    if (rawCompany is! Map ||
        accessToken is! String ||
        accessToken.trim().isEmpty) {
      throw ApiException(
        'Company $operation response is missing company/session data. $retryHint',
      );
    }
    final CompanyAccount account;
    try {
      account = CompanyAccount.fromJson(Map<String, dynamic>.from(rawCompany));
    } on FormatException {
      throw ApiException(
        'Company $operation returned invalid account fields. $retryHint',
      );
    } on TypeError {
      throw ApiException(
        'Company $operation returned invalid account field types. $retryHint',
      );
    }
    final refresh = data['refreshToken'];
    if (refresh != null && refresh is! String) {
      throw ApiException(
        'Company $operation returned an invalid refresh token. $retryHint',
      );
    }
    void checkContext() {
      if (isClosed ||
          session.revision != revision ||
          api.token != tokenBeforeRequest) {
        throw ApiException(
          registration
              ? 'Your session changed during registration. The account may have been created; do not resubmit automatically.'
              : 'Your session changed while signing in. Please sign in again if needed.',
        );
      }
    }

    checkContext();
    // Do not clear stored client credentials for a failed/malformed company login.
    // Clear them only after the complete successful response has been validated.
    try {
      if (Get.isRegistered<ClientSessionService>()) {
        await Get.find<ClientSessionService>().clearSessionStorageOnly();
      }
    } catch (_) {
      throw ApiException(
        registration
            ? 'The company was created, but previous session storage could not be cleared. Do not submit registration again.'
            : 'Could not finish company login because previous session storage could not be cleared. Please retry.',
      );
    }
    checkContext();
    api.setToken(accessToken);
    session.startCompany(
      account,
      refreshToken: refresh is String && refresh.trim().isNotEmpty
          ? refresh.trim()
          : null,
    );
  }
}
