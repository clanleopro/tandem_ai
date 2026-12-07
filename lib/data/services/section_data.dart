// import 'package:get/get.dart';
// import 'package:project_tandem/data/models/client_account_model.dart';
// import 'package:project_tandem/data/models/company_account_model.dart';

// enum AuthRole { client, company, engineer, user }

// class SectionData extends GetxService {
//   static SectionData get instance => Get.find<SectionData>();

//   final Rxn<ClientAccount> client = Rxn<ClientAccount>();
//   final Rxn<CompanyAccount> company = Rxn<CompanyAccount>();
//   final Rxn<AuthRole> role = Rxn<AuthRole>();
//   final RxBool isLoggedIn = false.obs;
//   final RxBool isDemo = false.obs;
//   final RxString currentUserName = ''.obs;
//   final RxString currentUserRole = ''.obs;
//   final RxString currentUserEmail = ''.obs;
//   final RxString companyName = ''.obs;
//   String? _refreshToken;
//   int _revision = 0;

//   int get revision => _revision;
//   String get currentClient => client.value?.id ?? '';
//   String get clientId => currentClient;
//   String get currentCompany => company.value?.id ?? '';
//   String get companyId => currentCompany;
//   String? get refreshToken => _refreshToken;

//   void startClient(ClientAccount account, {String? refreshToken}) {
//     _revision++;
//     company.value = null;
//     client.value = account;
//     isDemo.value = false;
//     companyName.value = '';
//     role.value = AuthRole.client;
//     currentUserName.value = account.name;
//     currentUserEmail.value = account.email;
//     currentUserRole.value = 'Client';
//     _refreshToken = refreshToken;
//     isLoggedIn.value = true;
//   }

//   void startCompany(CompanyAccount account, {String? refreshToken}) {
//     _revision++;
//     client.value = null;
//     company.value = account;
//     role.value = AuthRole.company;
//     isDemo.value = false;
//     companyName.value = account.companyName;
//     currentUserName.value = account.administratorName;
//     currentUserEmail.value = account.companyMail;
//     currentUserRole.value = 'Company Administrator';
//     _refreshToken = refreshToken;
//     isLoggedIn.value = true;
//   }

//   void startDemo({
//     required AuthRole accountRole,
//     required String name,
//     required String email,
//     required String company,
//   }) {
//     _revision++;
//     client.value = null;
//     this.company.value = null;
//     _refreshToken = null;
//     role.value = accountRole;
//     isDemo.value = true;
//     currentUserName.value = name;
//     currentUserEmail.value = email;
//     currentUserRole.value = accountRole.name;
//     companyName.value = company;
//     isLoggedIn.value = true;
//   }

//   void clear() {
//     _revision++;
//     isLoggedIn.value = false;
//     isDemo.value = false;
//     client.value = null;
//     company.value = null;
//     role.value = null;
//     currentUserName.value = '';
//     currentUserRole.value = '';
//     currentUserEmail.value = '';
//     companyName.value = '';
//     _refreshToken = null;
//   }
// }

import 'package:get/get.dart';
import 'package:project_tandem/data/models/client_account_model.dart';
import 'package:project_tandem/data/models/company_account_model.dart';
import 'package:project_tandem/data/models/engineer_account_model.dart';

enum AuthRole { client, company, engineer, user }

class SectionData extends GetxService {
  static SectionData get instance => Get.find<SectionData>();

  final Rxn<ClientAccount> client = Rxn<ClientAccount>();
  final Rxn<CompanyAccount> company = Rxn<CompanyAccount>();
  final Rxn<EngineerAccountModel> engineer = Rxn<EngineerAccountModel>();
  final Rxn<AuthRole> role = Rxn<AuthRole>();
  final RxBool isLoggedIn = false.obs;
  final RxBool isRestoringSession = false.obs;
  final RxBool isDemo = false.obs;
  final RxString currentUserName = ''.obs;
  final RxString currentUserRole = ''.obs;
  final RxString currentUserEmail = ''.obs;
  final RxString companyName = ''.obs;
  String? _refreshToken;
  int _revision = 0;

  int get revision => _revision;
  String get currentClient => client.value?.id ?? '';
  String get clientId => currentClient;
  String get currentCompany => company.value?.id ?? '';
  String get companyId => currentCompany;
  String get currentEngineer => engineer.value?.id ?? '';
  String get engineerId => currentEngineer;
  // Membership is separate from a signed-in company administrator account.
  String get engineerCompanyId => engineer.value?.companyId ?? '';
  String? get refreshToken => _refreshToken;

  void startClient(ClientAccount account, {String? refreshToken}) {
    _revision++;
    engineer.value = null;
    company.value = null;
    client.value = account;
    isDemo.value = false;
    companyName.value = '';
    role.value = AuthRole.client;
    currentUserName.value = account.name;
    currentUserEmail.value = account.email;
    currentUserRole.value = 'Client';
    _refreshToken = refreshToken;
    isLoggedIn.value = true;
  }

  void startCompany(CompanyAccount account, {String? refreshToken}) {
    _revision++;
    engineer.value = null;
    client.value = null;
    company.value = account;
    role.value = AuthRole.company;
    isDemo.value = false;
    companyName.value = account.companyName;
    currentUserName.value = account.administratorName;
    currentUserEmail.value = account.companyMail;
    currentUserRole.value = 'Company Administrator';
    _refreshToken = refreshToken;
    isLoggedIn.value = true;
  }

  void startEngineer(EngineerAccountModel account, {String? refreshToken}) {
    _revision++;
    client.value = null;
    company.value = null;
    engineer.value = account;
    role.value = AuthRole.engineer;
    isDemo.value = false;
    currentUserName.value = account.name;
    currentUserEmail.value = account.email;
    currentUserRole.value = 'Engineer';
    companyName.value = ''; // Company name is not supplied by this login API.
    _refreshToken = refreshToken;
    isLoggedIn.value = true;
  }

  void startDemo({
    required AuthRole accountRole,
    required String name,
    required String email,
    required String company,
  }) {
    _revision++;
    engineer.value = null;
    client.value = null;
    this.company.value = null;
    _refreshToken = null;
    role.value = accountRole;
    isDemo.value = true;
    currentUserName.value = name;
    currentUserEmail.value = email;
    currentUserRole.value = accountRole.name;
    companyName.value = company;
    isLoggedIn.value = true;
  }

  void clear() {
    _revision++;
    engineer.value = null;
    isLoggedIn.value = false;
    isDemo.value = false;
    client.value = null;
    company.value = null;
    role.value = null;
    currentUserName.value = '';
    currentUserRole.value = '';
    currentUserEmail.value = '';
    companyName.value = '';
    _refreshToken = null;
  }
}
