import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/tandem_logo.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_preview_panel.dart';

class LoginPage extends StatefulWidget {
  final AuthController? authCtrl;

  const LoginPage({super.key, this.authCtrl});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final AuthController _authController;

  @override
  void initState() {
    super.initState();
    _authController = widget.authCtrl ?? Get.find<AuthController>();
  }

  void _handleGoogleLogin() {
    if (_authController.isLoading.value) return;
    _authController.loginWithGoogle();
  }

  void _openRoute(String route) {
    if (_authController.isLoading.value) return;
    _authController.errorMessage.value = '';
    Get.toNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.workspaceBackground,
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 1000) {
            return Row(
              children: [
                Expanded(
                  flex: 6,
                  child: AuthPreviewPanel(
                    imagePath: 'assets/images/tandem_product_view.png',
                    onLogoTap: () => Get.toNamed(AppRoutes.landing),
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: Container(
                    color: AppColors.workspaceBackground,
                    child: _buildEntryScrollView(compact: false),
                  ),
                ),
              ],
            );
          }
          return _buildEntryScrollView(compact: true);
        },
      ),
    );
  }

  Widget _buildEntryScrollView({required bool compact}) {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 20 : 48,
          vertical: 28,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Container(
            padding: EdgeInsets.all(compact ? 24 : 8),
            decoration: compact
                ? BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.cardBorder),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  )
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (compact) ...[
                  Center(
                    child: TandemLogo(
                      isDarkBadge: false,
                      onTap: () => Get.toNamed(AppRoutes.landing),
                    ),
                  ),
                  const SizedBox(height: 22),
                ],
                Text(
                  AppStrings.welcomeToTandem,
                  style: AppTypography.heading1().copyWith(fontSize: 24),
                ),
                const SizedBox(height: 6),
                Text(
                  AppStrings.chooseSignInMethod,
                  style: AppTypography.bodySmall(),
                ),
                const SizedBox(height: 28),
                Obx(() {
                  final isLoading = _authController.isLoading.value;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ActionOptionButton(
                        onPressed: isLoading ? null : _handleGoogleLogin,
                        leading: Text(
                          'G',
                          style: AppTypography.bodyBold(
                            color: const Color(0xFF4285F4),
                          ).copyWith(fontSize: 19),
                        ),
                        label: AppStrings.continueWithGoogle,
                      ),
                      const SizedBox(height: 12),
                      _ActionOptionButton(
                        onPressed: isLoading
                            ? null
                            : () => _openRoute(AppRoutes.companyAuth),
                        leading: const Icon(
                          Icons.business_outlined,
                          size: 19,
                          color: AppColors.textPrimary,
                        ),
                        label: AppStrings.companyAccountLabel,
                      ),
                      const SizedBox(height: 12),
                      _ActionOptionButton(
                        onPressed: isLoading
                            ? null
                            : () => _openRoute(AppRoutes.engineerLogin),
                        leading: const Icon(
                          Icons.engineering_outlined,
                          size: 19,
                          color: AppColors.textPrimary,
                        ),
                        label: AppStrings.engineerLogin,
                      ),
                      const SizedBox(height: 12),
                      _ActionOptionButton(
                        onPressed: isLoading
                            ? null
                            : () => _openRoute(AppRoutes.clientLogin),
                        leading: const Icon(
                          Icons.badge_outlined,
                          size: 19,
                          color: AppColors.textPrimary,
                        ),
                        label: AppStrings.clientLogin,
                      ),
                    ],
                  );
                }),
                Obx(() {
                  final message = _authController.errorMessage.value;
                  if (message.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      message,
                      style: AppTypography.bodySmall(
                        color: AppColors.statusAlertText,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionOptionButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget leading;
  final String label;

  const _ActionOptionButton({
    required this.onPressed,
    required this.leading,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        backgroundColor: AppColors.cardBackground,
        foregroundColor: AppColors.textPrimary,
        side: const BorderSide(color: AppColors.cardBorder),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          leading,
          const SizedBox(width: 10),
          Text(label, style: AppTypography.bodyBold()),
        ],
      ),
    );
  }
}
