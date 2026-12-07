import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:project_tandem/app/routes/app_routes.dart';
import 'package:project_tandem/core/constants/app_strings.dart';
import 'package:project_tandem/data/models/client_account_model.dart';
import 'package:project_tandem/data/models/company_account_model.dart';
import 'package:project_tandem/data/models/engineer_account_model.dart';
import 'package:project_tandem/data/services/api_endpoint.dart';
import 'package:project_tandem/data/services/api_service.dart';
import 'package:project_tandem/data/services/client_session_service.dart';
import 'package:project_tandem/data/services/section_data.dart';
import 'package:project_tandem/modules/auth/bindings/auth_binding.dart';
import 'package:project_tandem/modules/auth/controllers/auth_controller.dart';
import 'package:project_tandem/modules/auth/controllers/client_auth_controller.dart';
import 'package:project_tandem/modules/auth/controllers/company_auth_controller.dart';
import 'package:project_tandem/modules/auth/controllers/engineer_auth_controller.dart';
import 'package:project_tandem/modules/auth/controllers/user_auth_controller.dart';
import 'package:project_tandem/modules/auth/pages/client_login_page.dart';
import 'package:project_tandem/modules/auth/pages/engineer_login_page.dart';
import 'package:project_tandem/modules/auth/pages/login_page.dart';
import 'package:project_tandem/modules/auth/widgets/client_auth_gate.dart';
import 'package:project_tandem/modules/auth/widgets/engineer_auth_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApiService extends ApiService {
  final List<String> postEndpoints = [];
  final List<dynamic> postBodies = [];
  Future<dynamic> Function(String endpoint, dynamic body)? onPost;

  _FakeApiService() : super(baseUrl: 'https://example.test');

  @override
  Future<dynamic> post(
    String endpoint, {
    dynamic body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    postEndpoints.add(endpoint);
    postBodies.add(body);
    if (onPost != null) {
      return onPost!(endpoint, body);
    }
    throw const ApiException('Invalid credentials.', statusCode: 401);
  }
}

class _FakeUserAuthController extends UserAuthController {
  int googleCalls = 0;

  @override
  Future<bool> loginWithGoogle() async {
    googleCalls++;
    return true;
  }
}

String _makeJwt({required Duration offset}) {
  final exp = DateTime.now().add(offset).millisecondsSinceEpoch ~/ 1000;
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
  final payload = base64Url.encode(utf8.encode('{"exp":$exp}'));
  return '$header.$payload.sig';
}

void main() {
  late _FakeApiService api;
  late SectionData session;
  late ClientSessionService sessionService;
  late _FakeUserAuthController userAuth;

  List<GetPage> buildTestPages() => [
    GetPage(
      name: AppRoutes.login,
      page: () => const LoginPage(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: AppRoutes.clientLogin,
      page: () => const ClientLoginPage(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: AppRoutes.engineerLogin,
      page: () => const EngineerLoginPage(),
      binding: AuthBinding(),
    ),
    GetPage(
      name: AppRoutes.companyAuth,
      page: () => const Scaffold(body: Text('Company Auth Stub')),
    ),
    GetPage(
      name: AppRoutes.workspace,
      page: () => const Scaffold(body: Text('Workspace Destination')),
    ),
    GetPage(
      name: AppRoutes.engineerDashboard,
      page: () => const Scaffold(body: Text('Engineer Destination')),
    ),
    GetPage(
      name: AppRoutes.companyDashboard,
      page: () => const Scaffold(body: Text('Company Destination')),
    ),
  ];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Get.testMode = true;
    Get.reset();
    session = Get.put<SectionData>(SectionData(), permanent: true);
    final fakeApi = _FakeApiService();
    api = fakeApi;
    Get.put<ApiService>(fakeApi, permanent: true);
    sessionService = Get.put<ClientSessionService>(
      ClientSessionService(api: api, session: session),
      permanent: true,
    );
    Get.put<ClientAuthController>(
      ClientAuthController(
        api: api,
        session: session,
        sessionService: sessionService,
      ),
      permanent: true,
    );
    Get.put<EngineerAuthController>(
      EngineerAuthController(api: api, session: session),
      permanent: true,
    );
    Get.put<CompanyAuthControllers>(
      CompanyAuthControllers(api: api, session: session),
      permanent: true,
    );
    final fakeUserAuth = _FakeUserAuthController();
    userAuth = fakeUserAuth;
    Get.put<UserAuthController>(fakeUserAuth, permanent: true);
    Get.put<AuthController>(AuthController(), permanent: true);
  });

  tearDown(() {
    Get.reset();
  });

  testWidgets(
    'LoginPage renders 4 actions in exact order without credential form or role dropdown',
    (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: AppRoutes.login,
          getPages: buildTestPages(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.welcomeToTandem), findsOneWidget);
      expect(find.text(AppStrings.chooseSignInMethod), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      expect(find.byType(DropdownButtonFormField<AuthRole>), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.text('Or sign in with your Login ID'), findsNothing);

      final googleY = tester
          .getTopLeft(find.text(AppStrings.continueWithGoogle))
          .dy;
      final companyY = tester
          .getTopLeft(find.text(AppStrings.companyAccountLabel))
          .dy;
      final engineerY = tester
          .getTopLeft(find.text(AppStrings.engineerLogin))
          .dy;
      final clientY = tester.getTopLeft(find.text(AppStrings.clientLogin)).dy;

      expect(googleY < companyY, isTrue);
      expect(companyY < engineerY, isTrue);
      expect(engineerY < clientY, isTrue);

      await tester.tap(find.text(AppStrings.continueWithGoogle));
      await tester.pump();
      expect(userAuth.googleCalls, 1);
    },
  );

  testWidgets(
    'Main page buttons open ClientLoginPage, EngineerLoginPage, and CompanyAuthPage',
    (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: AppRoutes.login,
          getPages: buildTestPages(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(AppStrings.clientLogin));
      await tester.pumpAndSettle();
      expect(find.byType(ClientLoginPage), findsOneWidget);
      expect(find.text(AppStrings.signInToWorkspace), findsOneWidget);
      expect(api.postEndpoints, isEmpty);

      await tester.ensureVisible(find.text(AppStrings.backToSignInOptions));
      await tester.tap(find.text(AppStrings.backToSignInOptions));
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);

      await tester.tap(find.text(AppStrings.engineerLogin));
      await tester.pumpAndSettle();
      expect(find.byType(EngineerLoginPage), findsOneWidget);
      expect(find.text(AppStrings.signInToEngineerWorkspace), findsOneWidget);
      expect(api.postEndpoints, isEmpty);

      await tester.ensureVisible(find.text(AppStrings.backToSignInOptions));
      await tester.tap(find.text(AppStrings.backToSignInOptions));
      await tester.pumpAndSettle();

      await tester.tap(find.text(AppStrings.companyAccountLabel));
      await tester.pumpAndSettle();
      expect(find.text('Company Auth Stub'), findsOneWidget);
    },
  );

  testWidgets(
    'ClientLoginPage calls only client endpoint, preserves leading zeros and exact password, and opens workspace',
    (tester) async {
      api.onPost = (endpoint, body) async => {
        'success': true,
        'data': {
          'accessToken': _makeJwt(offset: const Duration(hours: 1)),
          'refreshToken': 'cli-refresh',
          'client': {
            'id': 'cli-1',
            'name': 'Client Alpha',
            'email': 'client@example.com',
            'status': 'Active',
            'loginId': '0042AbC',
          },
        },
      };

      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: AppRoutes.clientLogin,
          getPages: buildTestPages(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('role-login-id')),
        '  0042AbC  ',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('role-login-password')),
        '  ExactPass!  ',
      );
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pump();

      await tester.ensureVisible(find.text(AppStrings.signInToWorkspace));
      await tester.tap(find.text(AppStrings.signInToWorkspace));
      await tester.pumpAndSettle();

      expect(api.postEndpoints, [ApiEndpoint.clientAuth]);
      expect(api.postBodies.single, {
        'loginId': '0042AbC',
        'password': '  ExactPass!  ',
      });
      expect(session.isLoggedIn.value, isTrue);
      expect(session.role.value, AuthRole.client);
      expect(find.text('Workspace Destination'), findsOneWidget);
    },
  );

  testWidgets(
    'EngineerLoginPage calls only engineer endpoint and opens engineerDashboard',
    (tester) async {
      api.onPost = (endpoint, body) async => {
        'success': true,
        'data': {
          'accessToken': _makeJwt(offset: const Duration(hours: 1)),
          'refreshToken': 'eng-refresh',
          'engineer': {
            'id': 'eng-1',
            'name': 'Eng Beta',
            'email': 'eng@example.com',
            'status': 'active',
            'loginId': '0099ENG',
            'companyId': 'comp-1',
          },
        },
      };

      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: AppRoutes.engineerLogin,
          getPages: buildTestPages(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('role-login-id')),
        '0099ENG',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('role-login-password')),
        'EngSecret1!',
      );
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pump();

      await tester.ensureVisible(
        find.text(AppStrings.signInToEngineerWorkspace),
      );
      await tester.tap(find.text(AppStrings.signInToEngineerWorkspace));
      await tester.pumpAndSettle();

      expect(api.postEndpoints, [ApiEndpoint.engineersLogin]);
      expect(api.postBodies.single, {
        'loginId': '0099ENG',
        'password': 'EngSecret1!',
      });
      expect(session.isLoggedIn.value, isTrue);
      expect(session.role.value, AuthRole.engineer);
      expect(find.text('Engineer Destination'), findsOneWidget);
    },
  );

  test('Invalid credentials do not trigger cross-role fallback and duplicate submissions issue one request', () async {
    final completer = Completer<dynamic>();
    api.onPost = (endpoint, body) => completer.future;

    final auth = Get.find<AuthController>();
    final first = auth.loginClient(loginId: 'CLI01', password: 'wrong');
    final second = auth.loginClient(loginId: 'CLI01', password: 'wrong');

    expect(await second, isFalse);
    completer.completeError(
      const ApiException('Invalid credentials.', statusCode: 401),
    );
    expect(await first, isFalse);

    expect(api.postEndpoints, [ApiEndpoint.clientAuth]);
    expect(session.isLoggedIn.value, isFalse);
    expect(auth.errorMessage.value, 'Invalid credentials.');

    api.postEndpoints.clear();
    api.onPost = (endpoint, body) async => throw const ApiException(
      'Invalid engineer credentials.',
      statusCode: 401,
    );
    final engResult = await auth.loginEngineer(
      loginId: 'ENG01',
      password: 'wrong',
    );
    expect(engResult, isFalse);
    expect(api.postEndpoints, [ApiEndpoint.engineersLogin]);
    expect(session.isLoggedIn.value, isFalse);
  });

  testWidgets('Company login remains functional via AuthController.login', (
    tester,
  ) async {
    api.onPost = (endpoint, body) async => {
      'success': true,
      'data': {
        'accessToken': 'comp-token',
        'refreshToken': 'comp-refresh',
        'company': CompanyAccount(
          id: 'comp-1',
          companyName: 'Tandem Co',
          companyMail: 'admin@tandem.test',
          companyAddress: '123 Main',
          administratorName: 'Admin',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ).toJson(),
      },
    };

    await tester.pumpWidget(
      GetMaterialApp(initialRoute: AppRoutes.login, getPages: buildTestPages()),
    );
    await tester.pumpAndSettle();

    final auth = Get.find<AuthController>();
    final result = await auth.login(
      email: 'admin@tandem.test',
      password: 'Password123',
    );
    await tester.pumpAndSettle();

    expect(result, isTrue);
    expect(api.postEndpoints, [ApiEndpoint.loginCompanyAccount]);
    expect(session.role.value, AuthRole.company);
    expect(find.text('Company Destination'), findsOneWidget);
  });

  test('Session restoration restores engineer and client sessions to their respective roles', () async {
    final token = _makeJwt(offset: const Duration(hours: 1));
    await sessionService.saveEngineerSession(
      engineer: const EngineerAccountModel(
        id: 'eng-9',
        name: 'Restored Eng',
        email: 'eng9@example.com',
        status: 'active',
        loginId: '007ENG',
        companyId: 'comp-1',
      ),
      accessToken: token,
    );
    session.clear();
    api.clearToken();

    final restoredEng = await sessionService.restoreAnySession();
    expect(restoredEng, AuthRole.engineer);
    expect(session.role.value, AuthRole.engineer);
    expect(session.currentEngineer, 'eng-9');

    await sessionService.saveClientSession(
      client: const ClientAccount(
        id: 'cli-9',
        name: 'Restored Client',
        email: 'cli9@example.com',
        status: 'Active',
        loginId: '007CLI',
      ),
      accessToken: token,
    );
    session.clear();
    api.clearToken();

    final restoredCli = await sessionService.restoreAnySession();
    expect(restoredCli, AuthRole.client);
    expect(session.role.value, AuthRole.client);
    expect(session.currentClient, 'cli-9');
  });

  testWidgets(
    'Route gates prevent cross-role access between client and engineer',
    (tester) async {
      api.setToken('eng-token');
      session.startEngineer(
        const EngineerAccountModel(
          id: 'eng-1',
          name: 'Eng User',
          email: 'eng@example.com',
          status: 'active',
          loginId: 'ENG01',
          companyId: 'comp-1',
        ),
      );
      await tester.pumpWidget(
        GetMaterialApp(
          getPages: buildTestPages(),
          home: const ClientAuthGate(child: Text('Client Area')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Client Area'), findsNothing);
      expect(find.byType(LoginPage), findsOneWidget);

      session.startClient(
        const ClientAccount(
          id: 'cli-1',
          name: 'Client User',
          email: 'cli@example.com',
          status: 'Active',
          loginId: 'CLI01',
        ),
      );
      await tester.pumpWidget(
        GetMaterialApp(
          getPages: buildTestPages(),
          home: const EngineerAuthGate(child: Text('Engineer Area')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Engineer Area'), findsNothing);
      expect(find.byType(LoginPage), findsOneWidget);
    },
  );
}
