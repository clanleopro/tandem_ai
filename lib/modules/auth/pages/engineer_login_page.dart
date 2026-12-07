import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../controllers/auth_controller.dart';
import '../widgets/role_login_page.dart';

class EngineerLoginPage extends StatelessWidget {
  final AuthController? authCtrl;

  const EngineerLoginPage({super.key, this.authCtrl});

  @override
  Widget build(BuildContext context) {
    return RoleLoginPage(
      authCtrl: authCtrl,
      heading: AppStrings.engineerLogin,
      description: AppStrings.engineerLoginDescription,
      loginIdLabel: AppStrings.engineerLoginIdLabel,
      loginIdHint: AppStrings.loginIdPlaceholder,
      submitLabel: AppStrings.signInToEngineerWorkspace,
      helperText: AppStrings.loginIdHelper,
      onAuthenticate: (auth, loginId, password) =>
          auth.loginEngineer(loginId: loginId, password: password),
    );
  }
}
