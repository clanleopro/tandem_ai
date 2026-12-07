import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:project_tandem/modules/auth/controllers/company_auth_controller.dart';

import '../../../app/routes/app_routes.dart';
import '../../../data/services/api_service.dart';
import '../../../data/services/client_session_service.dart';
import '../../../data/services/section_data.dart';
import '../../analysis/controllers/analysis_controller.dart';
import '../../company_dashboard/controllers/company_dashboard_controller.dart';
import '../../demo_store/demo_store.dart';
import '../../engineer_dashboard/controllers/engineer_dashboard_controller.dart';
import '../../reports/controllers/report_controller.dart';
import '../../workspace/controllers/workspace_controller.dart';
import 'client_auth_controller.dart';
import 'engineer_auth_controller.dart';
import 'user_auth_controller.dart';

/// Shared auth orchestration. Role-specific API work lives in role controllers.
class AuthController extends GetxController {
  final Rx<AuthRole> selectedRole = AuthRole.client.obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  SectionData get session => Get.find<SectionData>();
  RxBool get isLoggedIn => session.isLoggedIn;
  RxString get currentUserName => session.currentUserName;
  RxString get currentUserRole => session.currentUserRole;
  RxString get currentUserEmail => session.currentUserEmail;
  RxString get companyName => session.companyName;

  void selectRole(AuthRole role) {
    if (isLoading.value) return;
    selectedRole.value = role;
    errorMessage.value = '';
  }

  Future<bool> loginClient({
    required String loginId,
    required String password,
  }) => _loginWithRole(
    role: AuthRole.client,
    identifier: loginId,
    password: password,
  );

  Future<bool> loginEngineer({
    required String loginId,
    required String password,
  }) => _loginWithRole(
    role: AuthRole.engineer,
    identifier: loginId,
    password: password,
  );

  Future<bool> loginCompany({
    required String email,
    required String password,
  }) => _loginWithRole(
    role: AuthRole.company,
    identifier: email,
    password: password,
  );

  /// Compatibility entry point for callers using email/password (e.g. CompanyAuthPage).
  Future<bool> login({
    String? loginId,
    String? email,
    String? company,
    String? password,
  }) async {
    final trimmedEmail = email?.trim() ?? '';
    final trimmedLoginId = loginId?.trim() ?? '';
    if (trimmedLoginId.isEmpty && trimmedEmail.isNotEmpty) {
      return loginCompany(email: trimmedEmail, password: password ?? '');
    }
    errorMessage.value =
        'Select Client Login, Engineer Login, or Company Account to sign in.';
    return false;
  }

  Future<bool> _loginWithRole({
    required AuthRole role,
    required String identifier,
    required String password,
  }) async {
    if (isLoading.value) return false;
    final trimmedId = identifier.trim();
    if (trimmedId.isEmpty || password.isEmpty) {
      errorMessage.value = role == AuthRole.company
          ? 'Enter your work email and password.'
          : 'Enter your login ID and password.';
      return false;
    }

    isLoading.value = true;
    errorMessage.value = '';
    try {
      final bool success;
      final String failure;
      switch (role) {
        case AuthRole.client:
          final controller = Get.find<ClientAuthController>();
          success = await controller.login(
            loginId: trimmedId,
            password: password,
          );
          failure = controller.errorMessage.value;
          break;
        case AuthRole.engineer:
          final controller = Get.find<EngineerAuthController>();
          success = await controller.login(
            loginId: trimmedId,
            password: password,
          );
          failure = controller.errorMessage.value;
          break;
        case AuthRole.company:
          final controller = Get.find<CompanyAuthControllers>();
          success = await controller.login(
            email: trimmedId,
            password: password,
          );
          failure = controller.errorMessage.value;
          break;
        case AuthRole.user:
          errorMessage.value = 'Use Google sign-in for standard user access.';
          return false;
      }

      if (isClosed) return false;
      if (!success) {
        errorMessage.value = failure.isNotEmpty
            ? failure
            : 'Unable to sign in. Please try again.';
        return false;
      }

      final hasValidSession = switch (role) {
        AuthRole.client =>
          session.isLoggedIn.value &&
              session.role.value == AuthRole.client &&
              session.currentClient.isNotEmpty,
        AuthRole.engineer =>
          session.isLoggedIn.value &&
              session.role.value == AuthRole.engineer &&
              session.engineer.value != null &&
              session.currentEngineer.isNotEmpty,
        AuthRole.company =>
          session.isLoggedIn.value &&
              session.role.value == AuthRole.company &&
              session.company.value != null,
        AuthRole.user => false,
      };
      if (!hasValidSession) {
        errorMessage.value = 'Your session changed before the dashboard could open. Please sign in again.';
        return false;
      }

      selectedRole.value = role;
      if (role == AuthRole.company) {
        _openCompanyDashboard();
      } else {
        final route = role == AuthRole.engineer
            ? AppRoutes.engineerDashboard
            : AppRoutes.workspace;
        Get.offAllNamed(route); // Do not await route dismissal.
      }
      return true;
    } catch (_) {
      errorMessage.value = session.isLoggedIn.value
          ? 'Signed in, but the destination screen could not be opened.'
          : 'Unable to sign in. Please try again.';
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> registerCompany({
    required String companyName,
    required String companyMail,
    String companyWebsite = '',
    required String companyAddress,
    required String administratorName,
    required String password,
  }) async {
    if (isLoading.value) return false;
    isLoading.value = true;
    errorMessage.value = '';
    var accountCreatedAndSignedIn = false;
    try {
      final controller = Get.find<CompanyAuthControllers>();
      final success = await controller.createAccount(
        companyName: companyName,
        companyMail: companyMail,
        companyWebsite: companyWebsite,
        companyAddress: companyAddress,
        administratorName: administratorName,
        password: password,
      );
      if (!success) {
        errorMessage.value = controller.errorMessage.value;
        return false;
      }
      accountCreatedAndSignedIn = true;
      selectedRole.value = AuthRole.company;
      _openCompanyDashboard();
      return true;
    } on ApiException catch (error) {
      errorMessage.value = error.message;
      return false;
    } catch (_) {
      errorMessage.value = accountCreatedAndSignedIn
          ? 'Your company account was created and signed in, but the dashboard could not open. Do not register again.'
          : 'Unable to create the company account. Please try again.';
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  void _openCompanyDashboard() {
    final accountId = session.currentCompany;
    void syncDashboardProfile() {
      if (isClosed ||
          session.role.value != AuthRole.company ||
          session.currentCompany != accountId)
        return;
      final company = session.company.value;
      if (company != null && Get.isRegistered<CompanyDashboardController>()) {
        final dashboard = Get.find<CompanyDashboardController>();
        dashboard.profile.value = dashboard.profile.value.copyWith(
          name: company.companyName,
          adminName: company.administratorName,
          adminEmail: company.companyMail,
        );
      }
    }

    syncDashboardProfile();
    Get.offAllNamed(
      AppRoutes.companyDashboard,
    ); // Do not await route dismissal.
    WidgetsBinding.instance.addPostFrameCallback((_) => syncDashboardProfile());
  }

  Future<void> loginWithGoogle() async {
    if (isLoading.value) return;
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final controller = Get.find<UserAuthController>();
      await controller.loginWithGoogle();
      errorMessage.value = controller.errorMessage.value;
    } finally {
      isLoading.value = false;
    }
  }

  // Kept for callers of the separate existing generic signup form.
  Future<void> signup({
    required String company,
    required String email,
    String? password,
    String? registrationId,
  }) async {
    errorMessage.value =
        'Use Create Company Account and complete the company details.';
  }

  Future<void> logout() async {
    if (isLoading.value) return;
    final wasClient = session.role.value == AuthRole.client;
    if (Get.isRegistered<ClientSessionService>()) {
      await Get.find<ClientSessionService>().clearClientSession(
        notifyBackend: wasClient,
      );
    } else {
      Get.find<ApiService>().clearToken();
      session.clear();
    }
    if (Get.isRegistered<WorkspaceController>())
      Get.delete<WorkspaceController>(force: true);
    if (Get.isRegistered<AnalysisController>())
      Get.delete<AnalysisController>(force: true);
    if (Get.isRegistered<ReportController>())
      Get.delete<ReportController>(force: true);
    if (Get.isRegistered<CompanyDashboardController>())
      Get.delete<CompanyDashboardController>(force: true);
    if (Get.isRegistered<EngineerDashboardController>())
      Get.delete<EngineerDashboardController>(force: true);
    if (Get.isRegistered<DemoStore>())
      DemoStore.instance.currentEngineerId.value = '';
    errorMessage.value = '';
    selectedRole.value = AuthRole.client;
    Get.offAllNamed(AppRoutes.login);
  }
}
