import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/constants/app_colors.dart';

import '../../controllers/company_dashboard_controller.dart';
import '../../models/company_dashboard_models.dart';

class EngineersTab extends StatelessWidget {
  final VoidCallback onOpenAddEngineer;
  const EngineersTab({super.key, required this.onOpenAddEngineer});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<CompanyDashboardController>();
    return Obx(() {
      final rows = controller.filteredEngineers;
      final loading = controller.isLoadingEngineers.value;
      final creating = controller.isCreatingEngineer.value;
      final error = controller.engineersError.value;
      final status = controller.engineerStatusFilter.value;
      final loaded = controller.hasLoadedEngineers.value;
      final allRowsEmpty = controller.engineers.isEmpty;

      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 280,
                      child: TextField(
                        onChanged: (value) =>
                            controller.engineerSearchQuery.value = value,
                        decoration: InputDecoration(
                          hintText: 'Search name, email, login ID...',
                          prefixIcon: const Icon(Icons.search, size: 18),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: ['All', 'Active', 'Inactive']
                            .map(
                              (value) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                child: ChoiceChip(
                                  label: Text(value),
                                  selected: status == value,
                                  onSelected: (_) =>
                                      controller.engineerStatusFilter.value =
                                          value,
                                  selectedColor: const Color(0xFF111827),
                                  labelStyle: TextStyle(
                                    color: status == value
                                        ? Colors.white
                                        : const Color(0xFF6B7280),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh engineers',
                      onPressed: loading
                          ? null
                          : () => controller.fetchEngineers(force: true),
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: creating ? null : onOpenAddEngineer,
                  icon: const Icon(Icons.person_add_outlined, size: 16),
                  label: const Text('Add Engineer'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryRed,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (loading)
              const LinearProgressIndicator(color: AppColors.primaryRed),
            if (error.isNotEmpty) ...[
              _EngineerError(
                message: error,
                onRetry: loading
                    ? null
                    : () => controller.fetchEngineers(force: true),
              ),
              const SizedBox(height: 12),
            ],
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: allRowsEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(40),
                      child: Column(
                        children: [
                          Icon(
                            loading
                                ? Icons.hourglass_top
                                : Icons.people_outline,
                            size: 40,
                            color: const Color(0xFF9CA3AF),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            loading
                                ? 'Loading engineers…'
                                : error.isNotEmpty
                                ? 'Engineers could not be loaded'
                                : loaded
                                ? 'No engineers yet'
                                : 'Engineers have not been loaded',
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (!loading && error.isEmpty && loaded) ...[
                            const SizedBox(height: 8),
                            const Text(
                              'Add your first engineer using Add Engineer.',
                            ),
                          ],
                        ],
                      ),
                    )
                  : rows.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(
                        child: Text(
                          'No engineers match your search or status filter.',
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth > 750) {
                          return Table(
                            defaultVerticalAlignment:
                                TableCellVerticalAlignment.middle,
                            columnWidths: const {
                              0: FlexColumnWidth(2.5),
                              1: FlexColumnWidth(1.4),
                              2: FlexColumnWidth(1.5),
                              3: FlexColumnWidth(1.2),
                              4: FixedColumnWidth(60),
                            },
                            children: [
                              TableRow(
                                decoration: const BoxDecoration(
                                  color: Color(0xFFF9FAFB),
                                ),
                                children:
                                    [
                                          'ENGINEER',
                                          'LOGIN ID',
                                          'PHONE',
                                          'STATUS',
                                          '',
                                        ]
                                        .map(
                                          (label) => _cell(
                                            Text(
                                              label,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF6B7280),
                                              ),
                                            ),
                                          ),
                                        )
                                        .toList(),
                              ),
                              ...rows.map(
                                (engineer) => TableRow(
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: Color(0xFFF3F4F6),
                                      ),
                                    ),
                                  ),
                                  children: [
                                    _cell(
                                      _EngineerIdentity(engineer: engineer),
                                    ),
                                    _cell(SelectableText(engineer.loginId)),
                                    _cell(
                                      Text(engineer.phone ?? 'Not provided'),
                                    ),
                                    _cell(_EngineerStatus(engineer: engineer)),
                                    _cell(
                                      IconButton(
                                        tooltip: 'View details',
                                        icon: const Icon(
                                          Icons.visibility_outlined,
                                          size: 19,
                                        ),
                                        onPressed: () =>
                                            _showDetails(context, engineer),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        }
                        return Column(
                          children: rows
                              .map(
                                (engineer) => Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: Color(0xFFF3F4F6),
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _EngineerIdentity(
                                              engineer: engineer,
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'View details',
                                            onPressed: () =>
                                                _showDetails(context, engineer),
                                            icon: const Icon(
                                              Icons.visibility_outlined,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Text('Login ID: ${engineer.loginId}'),
                                      Text(
                                        'Phone: ${engineer.phone ?? 'Not provided'}',
                                      ),
                                      const SizedBox(height: 8),
                                      _EngineerStatus(engineer: engineer),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                        );
                      },
                    ),
            ),
          ],
        ),
      );
    });
  }

  Widget _cell(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: child,
  );

  void _showDetails(BuildContext context, EngineerAccountModel engineer) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: _EngineerIdentity(engineer: engineer),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText('Login ID: ${engineer.loginId}'),
                const SizedBox(height: 12),
                SelectableText('Phone: ${engineer.phone ?? 'Not provided'}'),
                const SizedBox(height: 12),
                Text('Status: ${engineer.status}'),
                const SizedBox(height: 12),
                Text(
                  'Created: ${engineer.createdAt?.toLocal().toString() ?? 'Not provided'}',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

/// Used by the existing Overview tab so its list and count use the same records.
class EngineerOverviewPanel extends StatelessWidget {
  const EngineerOverviewPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final controller = Get.find<CompanyDashboardController>();
    return Obx(() {
      final loading = controller.isLoadingEngineers.value;
      final error = controller.engineersError.value;
      final rows = controller.engineers.toList();
      return Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Company Engineers',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: controller.openEngineersTab,
                  child: const Text('View team'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (loading)
              const LinearProgressIndicator(color: AppColors.primaryRed),
            if (error.isNotEmpty)
              _EngineerError(
                message: error,
                onRetry: loading
                    ? null
                    : () => controller.fetchEngineers(force: true),
              ),
            if (rows.isEmpty && !loading && error.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No engineers yet.'),
              ),
            ...rows
                .take(5)
                .map(
                  (engineer) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Expanded(child: _EngineerIdentity(engineer: engineer)),
                        const SizedBox(width: 8),
                        _EngineerStatus(engineer: engineer),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      );
    });
  }
}

class _EngineerIdentity extends StatelessWidget {
  final EngineerAccountModel engineer;
  const _EngineerIdentity({required this.engineer});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      CircleAvatar(
        radius: 18,
        backgroundColor: const Color(0xFF1F2937),
        child: Text(
          engineer.initials,
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              engineer.name,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              engineer.email,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
            ),
          ],
        ),
      ),
    ],
  );
}

class _EngineerStatus extends StatelessWidget {
  final EngineerAccountModel engineer;
  const _EngineerStatus({required this.engineer});
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: engineer.isActive
            ? const Color(0xFFECFDF5)
            : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        engineer.status,
        style: TextStyle(
          fontSize: 12,
          color: engineer.isActive
              ? const Color(0xFF059669)
              : const Color(0xFF6B7280),
        ),
      ),
    ),
  );
}

class _EngineerError extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const _EngineerError({required this.message, required this.onRetry});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFEF2F2),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFFCA5A5)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message, style: const TextStyle(color: Color(0xFFB91C1C))),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh, size: 16),
          label: const Text('Retry'),
        ),
      ],
    ),
  );
}
