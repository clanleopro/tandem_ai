import 'dart:convert';

import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/routes/app_routes.dart';
import '../../modules/analysis/controllers/analysis_controller.dart';
import '../../modules/engineer_dashboard/controllers/engineer_dashboard_controller.dart';
import '../../modules/reports/controllers/report_controller.dart';
import '../../modules/workspace/controllers/workspace_controller.dart';
import '../models/client_account_model.dart';
import '../models/engineer_account_model.dart';
import 'api_endpoint.dart';
import 'api_service.dart';
import 'section_data.dart';

/// Service responsible for persisting, restoring, and clearing client and engineer sessions.
/// All persistence is scoped to keys prefixed with [keyPrefix] or [engineerKeyPrefix] to ensure
/// unrelated application preferences remain untouched.
class ClientSessionService extends GetxService {
  static ClientSessionService get instance => Get.find<ClientSessionService>();

  static const String keyPrefix = 'tandem_client_';
  static const String keyAccount = '${keyPrefix}account';
  static const String keyAccessToken = '${keyPrefix}access_token';
  static const String keyRefreshToken = '${keyPrefix}refresh_token';
  static const String keyTimestamp = '${keyPrefix}saved_at';

  static const String engineerKeyPrefix = 'tandem_engineer_';
  static const String keyEngineerAccount = '${engineerKeyPrefix}account';
  static const String keyEngineerAccessToken =
      '${engineerKeyPrefix}access_token';
  static const String keyEngineerRefreshToken =
      '${engineerKeyPrefix}refresh_token';
  static const String keyEngineerTimestamp = '${engineerKeyPrefix}saved_at';

  final ApiService _api;
  final SectionData _session;

  /// Monotonic generation counter to prevent delayed async operations from
  /// restoring an old session or removing a newer login.
  int _sessionGeneration = 0;

  ClientSessionService({ApiService? api, SectionData? session})
    : _api = api ?? Get.find<ApiService>(),
      _session = session ?? Get.find<SectionData>() {
    _api.onUnauthorized = handleUnauthorized;
  }

  int get currentGeneration => _sessionGeneration;

  // ─── Persistence ──────────────────────────────────────────────────────────

  /// Persists safe client account information, access token, and optional refresh token.
  /// Never stores raw passwords or password hashes.
  Future<void> saveClientSession({
    required ClientAccount client,
    required String accessToken,
    String? refreshToken,
  }) async {
    final generation = ++_sessionGeneration;
    final prefs = await SharedPreferences.getInstance();
    if (generation != _sessionGeneration) return;

    await _clearEngineerPreferences(prefs);
    await prefs.setString(keyAccount, jsonEncode(client.toJson()));
    await prefs.setString(keyAccessToken, accessToken.trim());

    if (refreshToken != null && refreshToken.trim().isNotEmpty) {
      await prefs.setString(keyRefreshToken, refreshToken.trim());
    } else {
      await prefs.remove(keyRefreshToken);
    }

    await prefs.setInt(keyTimestamp, DateTime.now().millisecondsSinceEpoch);
  }

  /// Persists safe engineer account information, access token, and optional refresh token.
  /// Never stores raw passwords or password hashes.
  Future<void> saveEngineerSession({
    required EngineerAccountModel engineer,
    required String accessToken,
    String? refreshToken,
  }) async {
    final generation = ++_sessionGeneration;
    final prefs = await SharedPreferences.getInstance();
    if (generation != _sessionGeneration) return;

    await _clearClientPreferences(prefs);
    await prefs.setString(keyEngineerAccount, jsonEncode(engineer.toJson()));
    await prefs.setString(keyEngineerAccessToken, accessToken.trim());

    if (refreshToken != null && refreshToken.trim().isNotEmpty) {
      await prefs.setString(keyEngineerRefreshToken, refreshToken.trim());
    } else {
      await prefs.remove(keyEngineerRefreshToken);
    }

    await prefs.setInt(
      keyEngineerTimestamp,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// Restores either a persisted client or engineer session upon application startup.
  /// Returns the restored [AuthRole], or `null` if no valid session exists.
  Future<AuthRole?> restoreAnySession() async {
    _session.isRestoringSession.value = true;
    try {
      if (await restoreSession()) {
        return AuthRole.client;
      }
      if (await restoreEngineerSession()) {
        return AuthRole.engineer;
      }
      return null;
    } finally {
      _session.isRestoringSession.value = false;
    }
  }

  /// Restores the engineer session from [SharedPreferences] upon application startup.
  /// Validates presence, JSON integrity, active status, and local JWT expiry.
  /// Does NOT call client-only refresh endpoints. If expired or invalid, clears storage
  /// and returns `false`.
  Future<bool> restoreEngineerSession() async {
    final generation = ++_sessionGeneration;
    final prefs = await SharedPreferences.getInstance();
    if (generation != _sessionGeneration) return false;

    final engineerJson = prefs.getString(keyEngineerAccount);
    final accessToken = prefs.getString(keyEngineerAccessToken);
    final refreshToken = prefs.getString(keyEngineerRefreshToken);

    if (engineerJson == null ||
        engineerJson.trim().isEmpty ||
        accessToken == null ||
        accessToken.trim().isEmpty) {
      return false;
    }

    final EngineerAccountModel engineer;
    try {
      final decoded = jsonDecode(engineerJson);
      if (decoded is! Map<String, dynamic>) {
        await _clearEngineerPreferences(prefs);
        return false;
      }
      engineer = EngineerAccountModel.fromJson(decoded);
      if (engineer.id.trim().isEmpty || !engineer.isActive) {
        await _clearEngineerPreferences(prefs);
        return false;
      }
    } catch (_) {
      await _clearEngineerPreferences(prefs);
      return false;
    }

    if (isJwtExpired(accessToken)) {
      // No engineer refresh endpoint exists; clear expired credentials rather than
      // calling a client-only refresh route or falling back to a demo account.
      await _clearEngineerPreferences(prefs);
      return false;
    }

    if (generation != _sessionGeneration) return false;

    _api.setToken(accessToken.trim());
    _session.startEngineer(
      engineer,
      refreshToken: refreshToken != null && refreshToken.trim().isNotEmpty
          ? refreshToken.trim()
          : null,
    );
    return true;
  }

  /// Restores the client session from [SharedPreferences] upon application startup.
  /// Validates presence, json integrity, and checks local JWT expiry.
  /// If the access token is expired, attempts silent refresh against the backend.
  /// Returns `true` if an active, valid client session is established; otherwise `false`.
  Future<bool> restoreSession() async {
    final generation = ++_sessionGeneration;
    final prefs = await SharedPreferences.getInstance();
    if (generation != _sessionGeneration) return false;

    final clientJson = prefs.getString(keyAccount);
    final accessToken = prefs.getString(keyAccessToken);
    final refreshToken = prefs.getString(keyRefreshToken);

    if (clientJson == null ||
        clientJson.trim().isEmpty ||
        accessToken == null ||
        accessToken.trim().isEmpty) {
      return false;
    }

    final ClientAccount client;
    try {
      final decoded = jsonDecode(clientJson);
      if (decoded is! Map<String, dynamic>) {
        await _clearClientPreferences(prefs);
        return false;
      }
      client = ClientAccount.fromJson(decoded);
      if (client.id.trim().isEmpty) {
        await _clearClientPreferences(prefs);
        return false;
      }
    } catch (_) {
      await _clearClientPreferences(prefs);
      return false;
    }

    // Local JWT expiry check (does not verify signature; acts as early filter)
    final bool isExpiredLocally = isJwtExpired(accessToken);

    if (!isExpiredLocally) {
      // Access token appears unexpired
      _api.setToken(accessToken);
      _session.startClient(client, refreshToken: refreshToken);
      return true;
    }

    // Access token is expired locally. Attempt silent refresh if refresh token exists.
    if (refreshToken != null && refreshToken.trim().isNotEmpty) {
      final refreshed = await _attemptTokenRefresh(
        refreshToken: refreshToken.trim(),
        generation: generation,
      );
      if (refreshed) {
        return true;
      }
    }

    // Refresh failed or no refresh token available: clear corrupted/expired session
    await _clearClientPreferences(prefs);
    return false;
  }

  /// Attempts to exchange [refreshToken] for a new token pair via the backend refresh route.
  Future<bool> _attemptTokenRefresh({
    required String refreshToken,
    required int generation,
  }) async {
    try {
      final response = await _api.post(
        ApiEndpoint.clientRefresh,
        body: {'refreshToken': refreshToken},
      );

      if (generation != _sessionGeneration) return false;

      if (response is! Map || response['success'] != true) {
        return false;
      }

      final data = response['data'];
      if (data is! Map) return false;

      final newAccessToken = data['accessToken'];
      if (newAccessToken is! String || newAccessToken.trim().isEmpty)
        return false;

      final newRefreshToken = data['refreshToken'];
      final refreshStr = newRefreshToken is String && newRefreshToken.isNotEmpty
          ? newRefreshToken
          : null;

      final clientData = data['client'];
      if (clientData is! Map) return false;

      final updatedClient = ClientAccount.fromJson(
        Map<String, dynamic>.from(clientData),
      );

      _api.setToken(newAccessToken);
      _session.startClient(updatedClient, refreshToken: refreshStr);

      await saveClientSession(
        client: updatedClient,
        accessToken: newAccessToken,
        refreshToken: refreshStr,
      );

      return true;
    } catch (_) {
      return false;
    }
  }

  /// Clears the client session both in memory and in [SharedPreferences].
  /// Optionally revokes the refresh token on the backend.
  Future<void> clearClientSession({bool notifyBackend = false}) async {
    final generation = ++_sessionGeneration;
    final tokenToRevoke = _session.refreshToken;
    final isClientSession = _session.role.value == AuthRole.client;

    // Immediately clear in-memory state
    _api.clearToken();
    _session.clear();

    // Clean up preferences
    final prefs = await SharedPreferences.getInstance();
    if (generation == _sessionGeneration) {
      await _clearClientPreferences(prefs);
      await _clearEngineerPreferences(prefs);
    }

    // Optionally notify backend logout endpoint
    if (notifyBackend &&
        isClientSession &&
        tokenToRevoke != null &&
        tokenToRevoke.isNotEmpty) {
      try {
        await _api.post(
          ApiEndpoint.clientLogout,
          body: {'refreshToken': tokenToRevoke},
        );
      } catch (_) {
        // Suppress network errors during logout
      }
    }
  }

  /// Clears saved session preferences only without touching active in-memory demo state.
  /// Used when switching to demo roles (e.g., Company Admin) so reload won't restore
  /// the previous client or engineer session.
  Future<void> clearSessionStorageOnly() async {
    final generation = ++_sessionGeneration;
    final prefs = await SharedPreferences.getInstance();
    if (generation == _sessionGeneration) {
      await _clearClientPreferences(prefs);
      await _clearEngineerPreferences(prefs);
    }
  }

  /// Removes only keys prefixed with [keyPrefix], preserving unrelated settings.
  Future<void> _clearClientPreferences(SharedPreferences prefs) async {
    await prefs.remove(keyAccount);
    await prefs.remove(keyAccessToken);
    await prefs.remove(keyRefreshToken);
    await prefs.remove(keyTimestamp);
  }

  /// Removes only keys prefixed with [engineerKeyPrefix], preserving unrelated settings.
  Future<void> _clearEngineerPreferences(SharedPreferences prefs) async {
    await prefs.remove(keyEngineerAccount);
    await prefs.remove(keyEngineerAccessToken);
    await prefs.remove(keyEngineerRefreshToken);
    await prefs.remove(keyEngineerTimestamp);
  }

  /// Handles 401 Unauthorized API responses.
  /// Ensures that late failures from an old token do not clear a newer login.
  void handleUnauthorized(String tokenUsed) {
    if (!_api.hasToken || _api.token != tokenUsed) {
      // Stale response from a previous token; ignore.
      return;
    }

    clearClientSession();

    // Dispose role-specific controllers
    if (Get.isRegistered<WorkspaceController>()) {
      Get.delete<WorkspaceController>(force: true);
    }
    if (Get.isRegistered<AnalysisController>()) {
      Get.delete<AnalysisController>(force: true);
    }
    if (Get.isRegistered<ReportController>()) {
      Get.delete<ReportController>(force: true);
    }
    if (Get.isRegistered<EngineerDashboardController>()) {
      Get.delete<EngineerDashboardController>(force: true);
    }

    try {
      if (Get.testMode) return;
      if (Get.key.currentState != null && Get.currentRoute != AppRoutes.login) {
        Get.offAllNamed(AppRoutes.login);
        Get.snackbar(
          'Session Expired',
          'Your session has expired. Please sign in again.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (_) {
      // Suppress navigation exceptions in unit test or non-widget harness
    }
  }

  // ─── JWT Helpers ──────────────────────────────────────────────────────────

  /// Inspects the local `exp` claim in a JWT string without verifying the cryptographic signature.
  static bool isJwtExpired(
    String token, {
    Duration buffer = const Duration(seconds: 15),
  }) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;

      final normalized = base64Url.normalize(parts[1]);
      final payloadString = utf8.decode(base64Url.decode(normalized));
      final dynamic decoded = jsonDecode(payloadString);

      if (decoded is! Map || decoded['exp'] == null) return true;

      final exp = decoded['exp'];
      final expSeconds = exp is num
          ? exp.toInt()
          : int.tryParse(exp.toString());
      if (expSeconds == null) return true;

      final expiry = DateTime.fromMillisecondsSinceEpoch(expSeconds * 1000);
      return DateTime.now().isAfter(expiry.subtract(buffer));
    } catch (_) {
      return true;
    }
  }
}
