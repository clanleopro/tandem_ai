import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/tandem_logo.dart';
import '../controllers/auth_controller.dart';
import 'auth_preview_panel.dart';

class RoleLoginPage extends StatefulWidget {
  final AuthController? authCtrl;
  final String heading;
  final String description;
  final String loginIdLabel;
  final String loginIdHint;
  final String submitLabel;
  final String helperText;
  final Future<bool> Function(
    AuthController auth,
    String loginId,
    String password,
  )
  onAuthenticate;

  const RoleLoginPage({
    super.key,
    this.authCtrl,
    required this.heading,
    required this.description,
    required this.loginIdLabel,
    required this.loginIdHint,
    required this.submitLabel,
    required this.helperText,
    required this.onAuthenticate,
  });

  @override
  State<RoleLoginPage> createState() => _RoleLoginPageState();
}

class _RoleLoginPageState extends State<RoleLoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _loginIdController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _agreedToTerms = false;
  bool _obscurePassword = true;
  String? _localErrorMessage;

  late final AuthController _authController;

  @override
  void initState() {
    super.initState();
    _authController = widget.authCtrl ?? Get.find<AuthController>();
    _authController.errorMessage.value = '';
  }

  @override
  void dispose() {
    _loginIdController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_authController.isLoading.value) return;
    FocusScope.of(context).unfocus();
    _authController.errorMessage.value = '';
    if (!_formKey.currentState!.validate()) return;
    if (!_agreedToTerms) {
      setState(
        () =>
            _localErrorMessage = 'Please accept the Terms of Use to continue.',
      );
      return;
    }
    setState(() => _localErrorMessage = null);
    await widget.onAuthenticate(
      _authController,
      _loginIdController.text.trim(),
      _passwordController.text,
    );
  }

  void _handleBackToOptions() {
    if (_authController.isLoading.value) return;
    _authController.errorMessage.value = '';
    if (Navigator.of(context).canPop()) {
      Get.back();
    } else {
      Get.offAllNamed(AppRoutes.login);
    }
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
                    child: _buildFormScrollView(compact: false),
                  ),
                ),
              ],
            );
          }
          return _buildFormScrollView(compact: true);
        },
      ),
    );
  }

  Widget _buildFormScrollView({required bool compact}) {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 20 : 48,
          vertical: 28,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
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
                  widget.heading,
                  style: AppTypography.heading1().copyWith(fontSize: 24),
                ),
                const SizedBox(height: 6),
                Text(widget.description, style: AppTypography.bodySmall()),
                const SizedBox(height: 24),
                Form(
                  key: _formKey,
                  child: AutofillGroup(
                    child: Obx(() {
                      final isLoading = _authController.isLoading.value;
                      final controllerError =
                          _authController.errorMessage.value;
                      final message = _localErrorMessage ?? controllerError;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            widget.loginIdLabel,
                            style: AppTypography.bodyBold(),
                          ),
                          const SizedBox(height: 7),
                          TextFormField(
                            key: const ValueKey<String>('role-login-id'),
                            controller: _loginIdController,
                            enabled: !isLoading,
                            keyboardType: TextInputType.text,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.username],
                            autocorrect: false,
                            enableSuggestions: false,
                            validator: (value) {
                              final identifier = value?.trim() ?? '';
                              if (identifier.isEmpty) {
                                return 'Enter your login ID.';
                              }
                              return null;
                            },
                            decoration: _inputDecoration(
                              hint: widget.loginIdHint,
                              icon: Icons.badge_outlined,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.helperText,
                            style: AppTypography.bodySmall(),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            AppStrings.password,
                            style: AppTypography.bodyBold(),
                          ),
                          const SizedBox(height: 7),
                          TextFormField(
                            key: const ValueKey<String>('role-login-password'),
                            controller: _passwordController,
                            enabled: !isLoading,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.password],
                            onFieldSubmitted: (_) => _handleSubmit(),
                            validator: (value) =>
                                (value == null || value.isEmpty)
                                ? 'Enter your password.'
                                : null,
                            decoration: _inputDecoration(
                              hint: 'Enter your password',
                              icon: Icons.lock_outline,
                              suffix: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 19,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _buildTermsRow(enabled: !isLoading),
                          if (message.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                message,
                                style: AppTypography.bodySmall(
                                  color: AppColors.statusAlertText,
                                ),
                              ),
                            ),
                          const SizedBox(height: 22),
                          AppButton(
                            label: isLoading
                                ? 'Signing in...'
                                : widget.submitLabel,
                            variant: AppButtonVariant.primaryRed,
                            height: 46,
                            borderRadius: 24,
                            onPressed: isLoading ? null : _handleSubmit,
                          ),
                          const SizedBox(height: 12),
                          TextButton.icon(
                            onPressed: isLoading ? null : _handleBackToOptions,
                            icon: const Icon(Icons.arrow_back, size: 16),
                            label: const Text(AppStrings.backToSignInOptions),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.textMuted,
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTypography.bodySmall(color: AppColors.textSubtle),
      prefixIcon: Icon(icon, size: 19, color: AppColors.textMuted),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.cardBackground,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: _fieldBorder(),
      enabledBorder: _fieldBorder(),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(28)),
        borderSide: BorderSide(color: AppColors.primaryRed, width: 1.4),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(18)),
        borderSide: BorderSide(color: AppColors.statusAlertText),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(18)),
        borderSide: BorderSide(color: AppColors.statusAlertText, width: 1.4),
      ),
    );
  }

  OutlineInputBorder _fieldBorder() => OutlineInputBorder(
    borderRadius: BorderRadius.circular(28),
    borderSide: const BorderSide(color: AppColors.cardBorder),
  );

  Widget _buildTermsRow({required bool enabled}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 24,
          height: 24,
          child: Checkbox(
            value: _agreedToTerms,
            activeColor: AppColors.primaryRed,
            onChanged: enabled
                ? (value) => setState(() {
                    _agreedToTerms = value ?? false;
                    _localErrorMessage = null;
                  })
                : null,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'I agree to Tandem Standards Verification Terms of Service and Safety Disclaimer.',
              style: AppTypography.bodySmall(),
            ),
          ),
        ),
      ],
    );
  }
}
