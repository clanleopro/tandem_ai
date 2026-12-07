import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../data/models/client_account_model.dart';
import '../controllers/company_dashboard_controller.dart';
import '../models/company_dashboard_models.dart';
import '../widgets/company_dashboard_header.dart';
import '../widgets/company_dashboard_sidebar.dart';
import 'tabs/audit_reports_tab.dart';
import 'tabs/clients_tab.dart';
import 'tabs/company_settings_tab.dart';
import 'tabs/engineers_tab.dart';
import 'tabs/overview_tab.dart';

class CompanyDashboardPage extends StatefulWidget {
  const CompanyDashboardPage({super.key});

  @override
  State<CompanyDashboardPage> createState() => _CompanyDashboardPageState();
}

class _CompanyDashboardPageState extends State<CompanyDashboardPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  CompanyDashboardController get _controller =>
      Get.isRegistered<CompanyDashboardController>()
      ? Get.find<CompanyDashboardController>()
      : Get.put(CompanyDashboardController());

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 1000;

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: AppColors.workspaceBackground,
          drawer: isDesktop
              ? null
              : Drawer(
                  child: CompanyDashboardSidebar(
                    onItemSelected: () {
                      if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                ),
          body: Row(
            children: [
              if (isDesktop) const CompanyDashboardSidebar(),
              Expanded(
                child: Column(
                  children: [
                    CompanyDashboardHeader(
                      onOpenDrawer: () =>
                          _scaffoldKey.currentState?.openDrawer(),
                    ),
                    Expanded(
                      child: Obx(() {
                        final tab = _controller.currentTab.value;
                        switch (tab) {
                          case CompanyDashboardTab.overview:
                            return OverviewTab(
                              onAddEngineer: () =>
                                  _showAddEngineerDialog(context),
                              onCreateClient: () =>
                                  _showCreateClientDialog(context),
                              onOpenReport: (report) =>
                                  _showReportDetailsDialog(context, report),
                            );
                          case CompanyDashboardTab.engineers:
                            return EngineersTab(
                              onOpenAddEngineer: () =>
                                  _showAddEngineerDialog(context),
                            );
                          case CompanyDashboardTab.clients:
                            return ClientsTab(
                              onOpenCreateClient: () =>
                                  _showCreateClientDialog(context),
                              onAssignEngineer: (client) =>
                                  _showAssignEngineerDialog(context, client),
                            );
                          case CompanyDashboardTab.reports:
                            return AuditReportsTab(
                              onOpenReportDetails: (report) =>
                                  _showReportDetailsDialog(context, report),
                            );
                          case CompanyDashboardTab.settings:
                            return const CompanySettingsTab();
                        }
                      }),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ─── Add Engineer Dialog ───────────────────────────────────────────────────

  void _showAddEngineerDialog(BuildContext context) {
    if (_controller.isCreatingEngineer.value) return;
    _controller.createEngineerError.value = '';
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CreateEngineerDialog(controller: _controller),
    );
  }

  // ─── Create Client Dialog ──────────────────────────────────────────────────

  void _showCreateClientDialog(BuildContext context) {
    if (_controller.engineers.isEmpty &&
        !_controller.isLoadingEngineers.value &&
        !_controller.hasLoadedEngineers.value) {
      _controller.fetchEngineers();
    }

    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final loginIdCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    bool isPasswordVisible = false;
    bool isSubmitting = false;
    String? localError;
    String? selectedEngineerId;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => Obx(() {
          final creationState = _controller.clientCreationState.value;
          final isPartialFailure =
              creationState ==
              ClientCreationOperationState.clientCreatedAssignmentFailed;
          final isAssigningRetry =
              _controller.isAssigningEngineer.value && isPartialFailure;

          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              'Create New Client',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF111827),
              ),
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _dialogInput(
                      'Client Name *',
                      nameCtrl,
                      hint: 'e.g. Apex Engineering Services',
                      enabled: !isPartialFailure,
                    ),
                    const SizedBox(height: 12),
                    _dialogInput(
                      'Email *',
                      emailCtrl,
                      hint: 'e.g. client@example.com',
                      enabled: !isPartialFailure,
                    ),
                    const SizedBox(height: 12),
                    _dialogInput(
                      'Login ID *',
                      loginIdCtrl,
                      hint: 'e.g. apex_01 or 0072',
                      enabled: !isPartialFailure,
                    ),
                    const SizedBox(height: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Password *',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF374151),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: passwordCtrl,
                          obscureText: !isPasswordVisible,
                          enabled: !isPartialFailure,
                          decoration: InputDecoration(
                            hintText: 'Minimum 8 characters',
                            hintStyle: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: const Color(0xFF9CA3AF),
                            ),
                            filled: true,
                            fillColor: isPartialFailure
                                ? const Color(0xFFF3F4F6)
                                : const Color(0xFFF9FAFB),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: Color(0xFFE5E7EB),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: Color(0xFFE5E7EB),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: AppColors.primaryRed,
                                width: 1.2,
                              ),
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(
                                isPasswordVisible
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 18,
                                color: const Color(0xFF6B7280),
                              ),
                              onPressed: isPartialFailure
                                  ? null
                                  : () {
                                      setState(() {
                                        isPasswordVisible = !isPasswordVisible;
                                      });
                                    },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _dialogInput(
                      'Phone (Optional)',
                      phoneCtrl,
                      hint: 'e.g. +1 555-0199',
                      enabled: !isPartialFailure,
                    ),
                    const SizedBox(height: 12),
                    _dialogInput(
                      'Address (Optional)',
                      addressCtrl,
                      hint: 'e.g. 100 Industrial Blvd, Suite 400',
                      maxLines: 2,
                      enabled: !isPartialFailure,
                    ),
                    const SizedBox(height: 12),

                    // ─── Assign Engineer (Optional) ──────────────────────────
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Assign Engineer (Optional)',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF374151),
                              ),
                            ),
                            if (_controller.isLoadingEngineers.value)
                              const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    AppColors.primaryRed,
                                  ),
                                ),
                              )
                            else if (_controller
                                .engineersError
                                .value
                                .isNotEmpty)
                              InkWell(
                                onTap: () =>
                                    _controller.fetchEngineers(force: true),
                                child: Text(
                                  'Retry loading',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryRed,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String?>(
                          initialValue: selectedEngineerId,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: isPartialFailure
                                ? const Color(0xFFF3F4F6)
                                : const Color(0xFFF9FAFB),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: Color(0xFFE5E7EB),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: Color(0xFFE5E7EB),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: AppColors.primaryRed,
                                width: 1.2,
                              ),
                            ),
                          ),
                          hint: Text(
                            _controller.isLoadingEngineers.value
                                ? 'Loading engineers...'
                                : (_controller.engineersError.value.isNotEmpty
                                      ? 'Failed to load engineers (optional)'
                                      : 'Assign later (Optional)'),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              color: const Color(0xFF9CA3AF),
                            ),
                          ),
                          items: [
                            DropdownMenuItem<String?>(
                              value: null,
                              child: Text(
                                'Assign later (Optional)',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  color: const Color(0xFF6B7280),
                                ),
                              ),
                            ),
                            ..._controller.engineers.map(
                              (eng) => DropdownMenuItem<String?>(
                                value: eng.id,
                                child: Text(
                                  '${eng.name} (${eng.email})',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF111827),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (isSubmitting || isPartialFailure)
                              ? null
                              : (val) {
                                  setState(() {
                                    selectedEngineerId = val;
                                  });
                                },
                        ),
                      ],
                    ),

                    // ─── Partial Failure Alert ───────────────────────────────
                    if (isPartialFailure) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFCD34D)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 18,
                                  color: Color(0xFFD97706),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Client created, but engineer assignment failed.',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF92400E),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _controller.assignEngineerError.value.isNotEmpty
                                  ? _controller.assignEngineerError.value
                                  : 'The client was saved, but the engineer could not be assigned.',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: const Color(0xFFB45309),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (localError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Text(
                          localError!,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            color: const Color(0xFFDC2626),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              if (isPartialFailure) ...[
                TextButton(
                  onPressed: isAssigningRetry
                      ? null
                      : () {
                          Navigator.of(ctx).pop();
                          Get.snackbar(
                            'Client Created',
                            'Client "${nameCtrl.text.trim()}" was created (unassigned).',
                            snackPosition: SnackPosition.BOTTOM,
                            backgroundColor: Colors.white,
                            colorText: const Color(0xFF111827),
                            margin: const EdgeInsets.all(16),
                            borderRadius: 12,
                          );
                        },
                  child: const Text('Done / Assign Later'),
                ),
                ElevatedButton(
                  onPressed: isAssigningRetry
                      ? null
                      : () async {
                          final retryOk = await _controller
                              .retryAssignmentForCreatedClient();
                          if (!ctx.mounted) return;
                          if (retryOk) {
                            Navigator.of(ctx).pop();
                            Get.snackbar(
                              'Assignment Completed',
                              'Client "${nameCtrl.text.trim()}" was assigned to engineer (Status: PENDING).',
                              snackPosition: SnackPosition.BOTTOM,
                              backgroundColor: Colors.white,
                              colorText: const Color(0xFF111827),
                              margin: const EdgeInsets.all(16),
                              borderRadius: 12,
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryRed,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.primaryRed.withValues(
                      alpha: 0.6,
                    ),
                    disabledForegroundColor: Colors.white,
                  ),
                  child: isAssigningRetry
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : const Text('Retry Assignment'),
                ),
              ] else ...[
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final name = nameCtrl.text.trim();
                          final email = emailCtrl.text.trim().toLowerCase();
                          final loginId = loginIdCtrl.text.trim();
                          final password = passwordCtrl.text;

                          if (name.isEmpty) {
                            setState(
                              () => localError = 'Client name is required.',
                            );
                            return;
                          }
                          if (email.isEmpty) {
                            setState(
                              () => localError = 'Email address is required.',
                            );
                            return;
                          }
                          if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                              .hasMatch(email)) {
                            setState(
                              () => localError =
                                  'Please enter a valid email address.',
                            );
                            return;
                          }
                          if (loginId.isEmpty) {
                            setState(
                              () => localError = 'Login ID is required.',
                            );
                            return;
                          }
                          if (password.isEmpty) {
                            setState(
                              () => localError = 'Password is required.',
                            );
                            return;
                          }
                          if (password.length < 8) {
                            setState(
                              () => localError = 'Password must contain at least 8 characters.',
                            );
                            return;
                          }

                          setState(() {
                            isSubmitting = true;
                            localError = null;
                          });

                          final success = await _controller.createClient(
                            name: name,
                            email: email,
                            loginID: loginId,
                            password: password,
                            phone: phoneCtrl.text.trim().isNotEmpty
                                ? phoneCtrl.text.trim()
                                : null,
                            address: addressCtrl.text.trim().isNotEmpty
                                ? addressCtrl.text.trim()
                                : null,
                            engineerId: selectedEngineerId,
                          );

                          if (!ctx.mounted) return;

                          setState(() {
                            isSubmitting = false;
                          });

                          if (success) {
                            Navigator.of(ctx).pop();
                            final assignedText = selectedEngineerId != null
                                ? ' and assigned to engineer (Status: PENDING)'
                                : '';
                            Get.snackbar(
                              'Client Created',
                              'Client "$name" was created successfully$assignedText.',
                              snackPosition: SnackPosition.BOTTOM,
                              backgroundColor: Colors.white,
                              colorText: const Color(0xFF111827),
                              margin: const EdgeInsets.all(16),
                              borderRadius: 12,
                            );
                          } else {
                            if (_controller.clientCreationState.value !=
                                ClientCreationOperationState
                                    .clientCreatedAssignmentFailed) {
                              setState(() {
                                localError =
                                    _controller.createClientError.value;
                              });
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryRed,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.primaryRed.withValues(
                      alpha: 0.6,
                    ),
                    disabledForegroundColor: Colors.white,
                  ),
                  child: isSubmitting
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _controller.clientCreationState.value ==
                                      ClientCreationOperationState
                                          .assigningEngineer
                                  ? 'Assigning Engineer...'
                                  : 'Creating Client...',
                            ),
                          ],
                        )
                      : const Text('Create Client'),
                ),
              ],
            ],
          );
        }),
      ),
    );
  }

  // ─── Assign Existing Client Dialog ─────────────────────────────────────────

  void _showAssignEngineerDialog(BuildContext context, ClientAccount client) {
    if (_controller.engineers.isEmpty &&
        !_controller.isLoadingEngineers.value &&
        !_controller.hasLoadedEngineers.value) {
      _controller.fetchEngineers();
    }

    String? selectedEngineerId;
    String? localError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return Obx(() {
            final isAssigning = _controller.isAssigningEngineer.value;
            final engineers = _controller.engineers;
            final isLoadingEngineers = _controller.isLoadingEngineers.value;
            final engineersError = _controller.engineersError.value;
            final serverError = _controller.assignEngineerError.value;

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text(
                'Assign Engineer to Client',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF111827),
                ),
              ),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Read-only Client Details
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'CLIENT DETAILS',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF6B7280),
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              client.name.isNotEmpty ? client.name : 'Client',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF111827),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              client.email,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: const Color(0xFF4B5563),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Engineer Selection Field
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Select Engineer *',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF374151),
                            ),
                          ),
                          if (isLoadingEngineers)
                            const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.5,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.primaryRed,
                                ),
                              ),
                            )
                          else if (engineersError.isNotEmpty)
                            InkWell(
                              onTap: () =>
                                  _controller.fetchEngineers(force: true),
                              child: Text(
                                'Retry loading',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryRed,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: selectedEngineerId,
                        decoration: InputDecoration(
                          hintText: isLoadingEngineers
                              ? 'Loading company engineers...'
                              : (engineersError.isNotEmpty
                                    ? 'Failed to load engineers'
                                    : (engineers.isEmpty
                                          ? 'No engineers available'
                                          : 'Choose an engineer...')),
                          hintStyle: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            color: const Color(0xFF9CA3AF),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF9FAFB),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5E7EB),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5E7EB),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: AppColors.primaryRed,
                              width: 1.2,
                            ),
                          ),
                        ),
                        items: engineers
                            .map(
                              (eng) => DropdownMenuItem<String>(
                                value: eng.id,
                                child: Text(
                                  '${eng.name} (${eng.email})',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF111827),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: isAssigning
                            ? null
                            : (val) {
                                setState(() {
                                  selectedEngineerId = val;
                                  localError = null;
                                });
                              },
                      ),

                      // Errors (validation or server API)
                      if (localError != null || serverError.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Text(
                            localError ?? serverError,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: const Color(0xFFDC2626),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isAssigning ? null : () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isAssigning
                      ? null
                      : () async {
                          if (selectedEngineerId == null ||
                              selectedEngineerId!.trim().isEmpty) {
                            setState(() {
                              localError =
                                  'Please select an engineer to assign.';
                            });
                            return;
                          }

                          setState(() => localError = null);

                          final success = await _controller
                              .assignClientToEngineer(
                                clientId: client.id,
                                engineerId: selectedEngineerId!,
                              );

                          if (!ctx.mounted) return;

                          if (success) {
                            Navigator.of(ctx).pop();
                            Get.snackbar(
                              'Assignment Created',
                              'Client "${client.name}" assigned to engineer (Status: PENDING).',
                              snackPosition: SnackPosition.BOTTOM,
                              backgroundColor: Colors.white,
                              colorText: const Color(0xFF111827),
                              margin: const EdgeInsets.all(16),
                              borderRadius: 12,
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryRed,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.primaryRed.withValues(
                      alpha: 0.6,
                    ),
                    disabledForegroundColor: Colors.white,
                  ),
                  child: isAssigning
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : const Text('Assign Engineer'),
                ),
              ],
            );
          });
        },
      ),
    );
  }

  // ─── Audit Report Details Dialog ───────────────────────────────────────────

  void _showReportDetailsDialog(
    BuildContext context,
    CompanyAuditReport report,
  ) {
    HumanReviewStatus currentStatus = report.humanReviewStatus;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.title,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF111827),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Project: ${report.projectName}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        color: const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
          content: SizedBox(
            width: 580,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Demo Banner
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 18,
                          color: Color(0xFF92400E),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Sample Demonstration Report: AI analysis results are preliminary. Final lifting safety requires qualified engineer verification.',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              color: const Color(0xFF92400E),
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Status and Review Controls
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Human Review Workflow',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF374151),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Reviewer: ${report.assignedEngineerName ?? "Unassigned"}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                color: const Color(0xFF6B7280),
                              ),
                            ),
                          ],
                        ),
                        DropdownButton<HumanReviewStatus>(
                          value: currentStatus,
                          underline: const SizedBox(),
                          items: HumanReviewStatus.values.map((s) {
                            return DropdownMenuItem(
                              value: s,
                              child: Text(
                                s.label,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => currentStatus = val);
                              _controller.updateReportReviewStatus(
                                report.id,
                                val,
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Summary
                  Text(
                    'Executive Summary',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    report.summary,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      color: const Color(0xFF374151),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Findings
                  Text(
                    'Identified Findings (${report.findings.length}):',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (report.findings.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'No non-compliances identified in the uploaded documentation.',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: const Color(0xFF166534),
                        ),
                      ),
                    )
                  else
                    ...report.findings.map(
                      (f) => Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _buildSeverityBadge(f.severity),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    f.title,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF111827),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              f.description,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: const Color(0xFF4B5563),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Text(
                                  'Standard: ${f.standardName} (${f.standardPage})',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    color: const Color(0xFF6B7280),
                                  ),
                                ),
                                const Text(
                                  ' • ',
                                  style: TextStyle(color: Color(0xFF9CA3AF)),
                                ),
                                Text(
                                  'Plan: ${f.planPage}',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    color: const Color(0xFF6B7280),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Recommended Action: ${f.suggestedAction}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1E40AF),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),

                  // Limitations
                  Text(
                    'Analysis Limitations',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...report.limitations.map(
                    (lim) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '• ',
                            style: TextStyle(color: Color(0xFF6B7280)),
                          ),
                          Expanded(
                            child: Text(
                              lim,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                color: const Color(0xFF6B7280),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSeverityBadge(String severity) {
    Color bg = const Color(0xFFF3F4F6);
    Color fg = const Color(0xFF374151);

    if (severity == 'critical') {
      bg = const Color(0xFFFEE2E2);
      fg = const Color(0xFFDC2626);
    } else if (severity == 'high') {
      bg = const Color(0xFFFFEDD5);
      fg = const Color(0xFFEA580C);
    } else if (severity == 'medium') {
      bg = const Color(0xFFFEF3C7);
      fg = const Color(0xFFD97706);
    } else if (severity == 'low') {
      bg = const Color(0xFFEFF6FF);
      fg = const Color(0xFF2563EB);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        severity.toUpperCase(),
        style: GoogleFonts.plusJakartaSans(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  Widget _dialogInput(
    String label,
    TextEditingController ctrl, {
    String? hint,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    bool enabled = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          enabled: enabled,
          maxLines: maxLines,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: const Color(0xFF9CA3AF),
            ),
            filled: true,
            fillColor: enabled
                ? const Color(0xFFF9FAFB)
                : const Color(0xFFF3F4F6),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
          ),
        ),
      ],
    );
  }
}

class _CreateEngineerDialog extends StatefulWidget {
  final CompanyDashboardController controller;
  const _CreateEngineerDialog({required this.controller});
  @override
  State<_CreateEngineerDialog> createState() => _CreateEngineerDialogState();
}

class _CreateEngineerDialogState extends State<_CreateEngineerDialog> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _loginId = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _loginId.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final success = await widget.controller.createEngineer(
      name: _name.text,
      email: _email.text,
      phone: _phone.text,
      loginId: _loginId.text,
      password: _password.text,
    );
    if (!mounted || !success) return;
    Navigator.of(context).pop();
    Get.snackbar(
      'Engineer Created',
      'The engineer account was created successfully.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    TextInputType keyboard = TextInputType.text,
    bool password = false,
    bool enabled = true,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: keyboard,
          obscureText: password && _obscure,
          autocorrect: !password,
          enableSuggestions: !password,
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFFF9FAFB),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            suffixIcon: password
                ? IconButton(
                    onPressed: enabled
                        ? () => setState(() => _obscure = !_obscure)
                        : null,
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  )
                : null,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Obx(() {
    final busy = widget.controller.isCreatingEngineer.value;
    final error = widget.controller.createEngineerError.value;
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Add New Engineer',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _field('Full Name *', _name, enabled: !busy),
                _field(
                  'Work Email *',
                  _email,
                  keyboard: TextInputType.emailAddress,
                  enabled: !busy,
                ),
                _field('Login ID *', _loginId, enabled: !busy),
                _field('Password *', _password, password: true, enabled: !busy),
                _field(
                  'Phone (Optional)',
                  _phone,
                  keyboard: TextInputType.phone,
                  enabled: !busy,
                ),
                if (error.isNotEmpty)
                  Text(error, style: const TextStyle(color: Color(0xFFDC2626))),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: busy ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryRed,
              foregroundColor: Colors.white,
            ),
            child: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Create Engineer'),
          ),
        ],
      ),
    );
  });
}
