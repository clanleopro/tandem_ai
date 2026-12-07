import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../controllers/auth_controller.dart';
import '../widgets/role_login_page.dart';

class ClientLoginPage extends StatelessWidget {
  final AuthController? authCtrl;

  const ClientLoginPage({super.key, this.authCtrl});

  @override
  Widget build(BuildContext context) {
    return RoleLoginPage(
      authCtrl: authCtrl,
      heading: AppStrings.clientLogin,
      description: AppStrings.clientLoginDescription,
      loginIdLabel: AppStrings.clientLoginIdLabel,
      loginIdHint: AppStrings.loginIdPlaceholder,
      submitLabel: AppStrings.signInToWorkspace,
      helperText: AppStrings.loginIdHelper,
      onAuthenticate: (auth, loginId, password) =>
          auth.loginClient(loginId: loginId, password: password),
    );
  }
}
