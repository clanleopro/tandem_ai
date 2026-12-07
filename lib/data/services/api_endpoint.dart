import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:project_tandem/data/services/section_data.dart';

class ApiEndpoint {
  final String baseUrl = (dotenv.env['API_BASE_URL'] ?? '').trim().replaceAll(
    RegExp(r'/+$'),
    '',
  );

  static const String clientAuth = '/v1/auth/client/login/';
  static const String clientRefresh = '/v1/auth/client/refresh';
  static const String clientLogout = '/v1/auth/client/logout';
  static const String postSourceDocumet = '/v1/standards';
  static const String createCompanyAccount = '/v1/companies';
  static const String loginCompanyAccount = '/v1/auth/company/login';
  static const String createClients = '/v1/clients';
  static const String createEngineers = '/v1/engineer';
  static const String engineersLogin = '/v1/auth/engineer/login';
  static const String reportShare = '/v1/share-report';
  static const String assignClientToEngineer = '/v1/assign-relation';

  static String verifySharedReport({required String sharedReportID}) {
    if (sharedReportID.trim().isEmpty) {
      throw StateError('Engineer session is required.');
    }
    return '/v1/share-report/${Uri.encodeComponent(sharedReportID.trim())}/status';
  }

  static String getSharedReportsOFClient({required String clientId}) {
    if (clientId.trim().isEmpty) {
      throw StateError('Client session is required.');
    }
    return '/v1/share-report/client/${Uri.encodeComponent(clientId.trim())}';
  }

  static String getSharedReportByClient({required String engineerId}) {
    if (engineerId.trim().isEmpty) {
      throw StateError('Engineer session is required.'); 
    }
    return '/v1/share-report/engineer/${Uri.encodeComponent(engineerId.trim())}';
  }

  static String getAssignedEngineerInClient({required String clientId}) {
    if (clientId.trim().isEmpty) {
      throw StateError('Engineer session is required.');
    }
    return '/v1/assign-relation/client/${Uri.encodeComponent(clientId.trim())}';
  }

  static String getAssignedClientInEngineer({required String engineerId}) {
    if (engineerId.trim().isEmpty) {
      throw StateError('Engineer session is required.');
    }
    return '/v1/assign-relation/engineer/${Uri.encodeComponent(engineerId.trim())}';
  }

  static String getClient({required String companyId}) {
    if (companyId.trim().isEmpty) {
      throw StateError('Company session is required.');
    }
    return '/v1/clients/company/${Uri.encodeComponent(companyId.trim())}';
  }

  static String getEngineers({required String companyId}) {
    if (companyId.trim().isEmpty) {
      throw StateError('Company session is required.');
    }
    return '/v1/engineer/company/${Uri.encodeComponent(companyId.trim())}';
  }

  static String documentAnalyze({required String projectId}) {
    if (projectId.trim().isEmpty) throw StateError('Select a project first.');
    return '/v1/document-analysis/${Uri.encodeComponent(projectId.trim())}/analyze';
  }

  static String getGeneratedReport({required String projectId}) {
    if (projectId.trim().isEmpty) throw StateError('Select a project first.');
    return '/v1/document-analysis/${Uri.encodeComponent(projectId.trim())}/reports';
  }

  static String getSourceDocumet({required String id}) {
    if (id.trim().isEmpty) throw StateError('Select a project first.');
    return '/v1/standards/${Uri.encodeComponent(id.trim())}';
  }

  static String deleteSourceDocumet({
    required String id,
    required String projectId,
  }) {
    if (id.trim().isEmpty) throw StateError('Select a project first.');
    return '/v1/standards/${Uri.encodeComponent(projectId.trim())}/${Uri.encodeComponent(id.trim())}';
  }

  static String get getClientProjet {
    final id = SectionData.instance.currentClient;
    if (id.isEmpty) throw StateError('Login before loading projects.');
    return '/v1/projects/byClient/${Uri.encodeComponent(id)}';
  }

  static bool get demoAuthEnabled =>
      (dotenv.env['ENABLE_DEMO_AUTH'] ?? 'false').trim().toLowerCase() ==
      'true';
}
