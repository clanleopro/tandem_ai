import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../data/models/anaiyzed_report_model.dart';
import '../../workspace/controllers/workspace_controller.dart';
import '../controllers/report_controller.dart';

class ShareDialog extends StatefulWidget {
  final AnalyzedReportModel? report;
  final ReportController? controller;

  const ShareDialog({super.key, this.report, this.controller});

  @override
  State<ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<ShareDialog> {
  ReportController? _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        widget.controller ??
        (Get.isRegistered<ReportController>()
            ? Get.find<ReportController>()
            : null);
    _controller?.clearShareFeedback();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = _controller;
      if (controller != null && !controller.isClosed) {
        unawaited(controller.loadAssignedEngineer());
      }
    });
  }

  Future<void> _sendReport() async {
    final controller = _controller;
    if (controller == null || controller.isClosed) return;
    final success = await controller.shareReport(report: widget.report);
    if (!mounted || !success || controller.isClosed) return;
    // Do not pop an unrelated route if navigation changed during the request.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _showFeedback(context, controller.shareSuccessMessage.value);
  }

  void _showFeedback(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
        backgroundColor: AppColors.darkAction,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return _buildDialog(
        context,
        isSending: false,
        error: 'ReportController is not registered. Check the report binding.',
        canSend: false,
      );
    }
    return Obx(
      () => _buildDialog(
        context,
        isSending: controller.isSharingReport.value,
        error: controller.shareErrorMessage.value,
        canSend:
            !controller.isClosed &&
            !controller.isLoadingAssignedEngineer.value &&
            controller.assignedEngineerError.value.isEmpty &&
            controller.assignedEngineerId.value.isNotEmpty,
      ),
    );
  }

  Widget _buildDialog(
    BuildContext context, {
    required bool isSending,
    required String error,
    required bool canSend,
  }) => PopScope(
    canPop: !isSending,
    child: Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .85,
        ),
        child: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppStrings.share,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close share dialog',
                      icon: const Icon(
                        Icons.close,
                        size: 20,
                        color: AppColors.textPrimary,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: isSending
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final recipient = _recipientDetails();
                      final send = SizedBox(
                        height: 36,
                        child: ElevatedButton(
                          key: const ValueKey<String>('share-report-send'),
                          onPressed: isSending || !canSend ? null : _sendReport,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryRed,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: AppColors.primaryRed
                                .withValues(alpha: .6),
                            disabledForegroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: isSending
                              ? const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(width: 8),
                                    Text('Sending…'),
                                  ],
                                )
                              : Text(AppStrings.send),
                        ),
                      );
                      if (constraints.maxWidth < 320) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            recipient,
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerRight,
                              child: send,
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: recipient),
                          const SizedBox(width: 12),
                          send,
                        ],
                      );
                    },
                  ),
                ),
                if (error.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error,
                      key: const ValueKey<String>('share-report-error'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: AppColors.primaryRed,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                // Existing download UI is preserved; PDF export is outside this API patch.
                InkWell(
                  onTap: isSending
                      ? null
                      : () {
                          final projName =
                              Get.isRegistered<WorkspaceController>()
                              ? Get.find<WorkspaceController>()
                                        .activeProject
                                        .value
                                        ?.name ??
                                    'Project'
                              : 'Project';
                          _showFeedback(
                            context,
                            'Downloading "Tandem_Verification_Report_${projName.replaceAll(' ', '_')}.pdf"...',
                          );
                        },
                  borderRadius: BorderRadius.circular(25),
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.darkAction,
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: .15),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        AppStrings.downloadReport,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                // Existing social actions are unrelated to the engineer-share endpoint.
                Wrap(
                  alignment: WrapAlignment.spaceEvenly,
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    _buildSocialIcon(
                      context: context,
                      label: 'WhatsApp',
                      color: AppColors.whatsapp,
                      icon: Icons.chat_bubble_outline_rounded,
                      enabled: !isSending,
                    ),
                    _buildSocialIcon(
                      context: context,
                      label: 'Facebook',
                      color: AppColors.facebook,
                      icon: Icons.facebook,
                      enabled: !isSending,
                    ),
                    _buildSocialIcon(
                      context: context,
                      label: 'Twitter',
                      color: AppColors.twitter,
                      icon: Icons.flutter_dash,
                      enabled: !isSending,
                    ),
                    _buildSocialIcon(
                      context: context,
                      label: 'Email',
                      color: AppColors.email,
                      icon: Icons.mail_outline_rounded,
                      enabled: !isSending,
                    ),
                    _buildSocialIcon(
                      context: context,
                      label: 'Reddit',
                      color: AppColors.reddit,
                      icon: Icons.reddit,
                      enabled: !isSending,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _recipientDetails() {
    final controller = _controller;
    if (controller == null) return const Text('Assigned engineer unavailable.');
    if (controller.isLoadingAssignedEngineer.value) {
      return const Row(
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primaryRed,
            ),
          ),
          SizedBox(width: 12),
          Expanded(child: Text('Loading assigned engineer…')),
        ],
      );
    }
    final error = controller.assignedEngineerError.value;
    if (error.isNotEmpty || controller.assignedEngineerId.value.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            error.isNotEmpty
                ? error
                : 'No engineer is assigned to your client account.',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: error.isNotEmpty
                  ? AppColors.primaryRed
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: controller.isSharingReport.value
                ? null
                : () => controller.loadAssignedEngineer(force: true),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(
              error.isNotEmpty ? 'Retry lookup' : 'Refresh assignment',
            ),
          ),
        ],
      );
    }
    final name = controller.assignedEngineerName.value;
    final email = controller.assignedEngineerEmail.value;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: const Color(0xFFFEE2E2),
          child: name.isEmpty
              ? const Icon(
                  Icons.person_outline,
                  size: 20,
                  color: AppColors.primaryRed,
                )
              : Text(
                  name.characters.first.toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.primaryRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Assigned engineer',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                name.isEmpty ? 'Engineer' : name,
                softWrap: true,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              if (email.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  email,
                  softWrap: true,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              TextButton(
                onPressed: controller.isSharingReport.value
                    ? null
                    : () => controller.loadAssignedEngineer(force: true),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(44, 36),
                ),
                child: const Text(
                  'Refresh engineer',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSocialIcon({
    required BuildContext context,
    required String label,
    required Color color,
    required IconData icon,
    required bool enabled,
  }) => InkWell(
    onTap: enabled
        ? () => _showFeedback(context, 'Shared report via $label')
        : null,
    borderRadius: BorderRadius.circular(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    ),
  );
}
