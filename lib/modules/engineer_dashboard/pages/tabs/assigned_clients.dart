import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../data/models/client_assignment_model.dart';
import '../../controllers/engineer_dashboard_controller.dart';

class AssignedClientsTab extends StatelessWidget {
  const AssignedClientsTab({super.key});

  static Color _getAvatarColor(String name) {
    const colors = [
      Color(0xFFDC2626), // Brand Red
      Color(0xFF2563EB), // Blue
      Color(0xFF059669), // Green
      Color(0xFFD97706), // Amber
      Color(0xFF7C3AED), // Purple
      Color(0xFF0891B2), // Cyan
      Color(0xFFDB2777), // Pink
      Color(0xFF4B5563), // Slate
    ];
    if (name.isEmpty) return colors[0];
    final hash = name.codeUnits.fold<int>(0, (prev, elem) => prev + elem);
    return colors[hash % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<EngineerDashboardController>();

    return Obx(() {
      if (controller.isRestoringSession) {
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primaryRed),
        );
      }
      return _buildApiAssignedClientsView(controller);
    });
  }

  Widget _buildApiAssignedClientsView(EngineerDashboardController controller) {
    final loading = controller.isLoadingAssignedClients.value;
    final refreshing = controller.isRefreshingAssignedClients.value;
    final error = controller.assignedClientsError.value;
    final assignments = controller.filteredAssignedClients;
    final all = controller.assignedClients;
    final query = controller.assignedClientSearchQuery.value;
    final filter = controller.assignedClientStatusFilter.value;
    final busy = loading || refreshing;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final inset = width < 600 ? 16.0 : 32.0;
        // Set the viewport width explicitly. Do not center an intrinsic-width
        // Column or place the directory inside a centered maximum-width wrapper.
        return SizedBox(
          width: width,
          child: SingleChildScrollView(
            key: PageStorageKey<String>(
              'assigned-clients-left-${controller.authenticatedEngineerId}',
            ),
            padding: EdgeInsets.fromLTRB(inset, 28, inset, 32),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _directoryHeader(controller, busy),
                  const SizedBox(height: 28),
                  _directoryToolbar(
                    controller,
                    query,
                    filter,
                    query.isNotEmpty || filter != 'All',
                  ),
                  if (busy && all.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(
                      minHeight: 2,
                      color: AppColors.primaryRed,
                      backgroundColor: Color(0xFFFEE2E2),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Refreshing assignments…',
                      style: _style(12, FontWeight.w400, muted: true),
                    ),
                  ],
                  if (error.isNotEmpty && all.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _refreshError(controller, error, busy),
                  ],
                  const SizedBox(height: 26),
                  Wrap(
                    alignment: WrapAlignment.start,
                    spacing: 12,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Client directory',
                        style: _style(16, FontWeight.w700),
                      ),
                      Text(
                        '${assignments.length} of ${all.length} assignments',
                        style: _style(12, FontWeight.w500, muted: true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (loading && all.isEmpty)
                    _directoryState(
                      icon: Icons.people_outline_rounded,
                      title: 'Loading assigned clients',
                      message:
                          'Retrieving assignments for your engineer account.',
                      loading: true,
                    )
                  else if (error.isNotEmpty && all.isEmpty)
                    _directoryState(
                      icon: Icons.cloud_off_rounded,
                      title: 'Unable to load clients',
                      message: error,
                      isError: true,
                      action: 'Try again',
                      onAction: busy
                          ? null
                          : () => controller.fetchAssignedClients(force: true),
                    )
                  else if (all.isEmpty)
                    _directoryState(
                      icon: Icons.people_outline_rounded,
                      title: 'No clients assigned yet',
                      message: 'Clients assigned by your company administrator will appear here.',
                      action: 'Refresh assignments',
                      onAction: busy
                          ? null
                          : () => controller.fetchAssignedClients(force: true),
                    )
                  else if (assignments.isEmpty)
                    _directoryState(
                      icon: Icons.search_off_rounded,
                      title: 'No matching clients',
                      message: 'Try another name, email or login ID, or clear your filters.',
                      action: 'Clear search and filters',
                      onAction: () => _clearDirectoryFilters(controller),
                    )
                  else
                    _buildApiCardsGrid(assignments),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _directoryHeader(
    EngineerDashboardController controller,
    bool busy,
  ) => LayoutBuilder(
    builder: (context, size) {
      final count = controller.assignedClients.length;
      final title = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Assigned clients',
                style: _style(
                  size.maxWidth < 560 ? 25 : 28,
                  FontWeight.w700,
                ).copyWith(letterSpacing: -.5),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE9EDF3),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$count',
                  style: _style(
                    12,
                    FontWeight.w700,
                  ).copyWith(color: const Color(0xFF475569)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Manage your client assignments and find contact details quickly.',
            style: _style(
              13,
              FontWeight.w400,
              muted: true,
            ).copyWith(height: 1.6),
          ),
        ],
      );
      final refresh = OutlinedButton.icon(
        onPressed: busy
            ? null
            : () => controller.fetchAssignedClients(force: true),
        icon: busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primaryRed,
                ),
              )
            : const Icon(Icons.refresh_rounded, size: 18),
        label: Text(busy ? 'Refreshing…' : 'Refresh'),
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF334155),
          backgroundColor: Colors.white,
          minimumSize: const Size(112, 44),
          side: const BorderSide(color: Color(0xFFDBE1EA)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: _style(12, FontWeight.w600),
        ),
      );
      if (size.maxWidth < 600) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [title, const SizedBox(height: 16), refresh],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: title),
          const SizedBox(width: 24),
          refresh,
        ],
      );
    },
  );

  Widget _directoryToolbar(
    EngineerDashboardController controller,
    String query,
    String filter,
    bool hasFilters,
  ) => _directorySurface(
    Padding(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, size) {
          final search = _AssignedClientSearchField(
            key: ValueKey<String>(
              'directory-search-${controller.authenticatedEngineerId}',
            ),
            value: query,
            onChanged: (value) =>
                controller.assignedClientSearchQuery.value = value,
          );
          const labels = <String, String>{
            'All': 'All clients',
            'PENDING': 'Pending assignment',
            'Active': 'Active client account',
            'Inactive': 'Inactive client account',
          };
          final status = DropdownButtonFormField<String>(
            key: ValueKey<String>('directory-status-$filter'),
            initialValue: labels.containsKey(filter) ? filter : 'All',
            isExpanded: true,
            decoration: _directoryInput('Filter by status'),
            style: _style(12, FontWeight.w500),
            dropdownColor: Colors.white,
            borderRadius: BorderRadius.circular(12),
            items: labels.entries
                .map(
                  (entry) => DropdownMenuItem<String>(
                    value: entry.key,
                    child: Text(entry.value, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null)
                controller.assignedClientStatusFilter.value = value;
            },
          );
          final clear = TextButton.icon(
            onPressed: () => _clearDirectoryFilters(controller),
            icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
            label: const Text('Clear filters'),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF64748B),
              minimumSize: const Size(0, 44),
              textStyle: _style(12, FontWeight.w600),
            ),
          );
          if (size.maxWidth < 680) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                search,
                const SizedBox(height: 12),
                status,
                if (hasFilters)
                  Align(alignment: Alignment.centerLeft, child: clear),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: search),
              const SizedBox(width: 12),
              SizedBox(width: 230, child: status),
              if (hasFilters) ...[const SizedBox(width: 8), clear],
            ],
          );
        },
      ),
    ),
  );

  void _clearDirectoryFilters(EngineerDashboardController controller) {
    controller.assignedClientSearchQuery.value = '';
    controller.assignedClientStatusFilter.value = 'All';
  }

  Widget _refreshError(
    EngineerDashboardController controller,
    String error,
    bool busy,
  ) => _directorySurface(
    Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 20,
                color: Color(0xFFB45309),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Couldn’t refresh assignments',
                      style: _style(13, FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Showing previously loaded clients. $error',
                      style: _style(12, FontWeight.w400, muted: true),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: busy
                ? null
                : () => controller.fetchAssignedClients(force: true),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Retry refresh'),
          ),
        ],
      ),
    ),
  );

  Widget _directoryState({
    required IconData icon,
    required String title,
    required String message,
    String? action,
    VoidCallback? onAction,
    bool loading = false,
    bool isError = false,
  }) => _directorySurface(
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: isError
                      ? const Color(0xFFFEF2F2)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                ),
                alignment: Alignment.center,
                child: loading
                    ? const SizedBox(
                        width: 25,
                        height: 25,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppColors.primaryRed,
                        ),
                      )
                    : Icon(
                        icon,
                        size: 29,
                        color: isError
                            ? AppColors.primaryRed
                            : const Color(0xFF64748B),
                      ),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: _style(18, FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: _style(
                  13,
                  FontWeight.w400,
                  muted: true,
                ).copyWith(height: 1.7),
              ),
              if (action != null) ...[
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: onAction,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryRed,
                    minimumSize: const Size(0, 44),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    action,
                    style: _style(
                      12,
                      FontWeight.w600,
                    ).copyWith(color: AppColors.primaryRed),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  Widget _buildApiCardsGrid(
    List<ClientAssignmentModel> assignments,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      const spacing = 20.0;
      final columns = constraints.maxWidth >= 1120
          ? 3
          : constraints.maxWidth >= 730
          ? 2
          : 1;
      final available =
          (constraints.maxWidth - spacing * (columns - 1)) / columns;
      // Keep a single card a readable size, anchored to the START of the grid.
      final cardWidth = available > 420 ? 420.0 : available;
      return Wrap(
        alignment: WrapAlignment.start,
        runAlignment: WrapAlignment.start,
        spacing: spacing,
        runSpacing: spacing,
        children: assignments
            .map(
              (assignment) => SizedBox(
                key: ValueKey<String>('assigned-client-card-${assignment.id}'),
                width: cardWidth,
                child: _buildApiAssignmentCard(assignment),
              ),
            )
            .toList(),
      );
    },
  );

  Widget _buildApiAssignmentCard(ClientAssignmentModel assignment) {
    final client = assignment.client;
    final name = client.name.trim();
    final color = _getAvatarColor(name);
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final phone = client.phone?.trim() ?? '';
    final address = client.address?.trim() ?? '';
    return _directorySurface(
      Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    initial,
                    style: _style(21, FontWeight.w700).copyWith(color: color),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty ? 'Unnamed client' : name,
                        style: _style(16, FontWeight.w700),
                        softWrap: true,
                      ),
                      const SizedBox(height: 7),
                      _assignmentBadge(assignment.status),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            const SizedBox(height: 18),
            _contactDetail(
              Icons.mail_outline_rounded,
              'EMAIL',
              client.email.trim().isEmpty
                  ? 'Not provided'
                  : client.email.trim(),
            ),
            const SizedBox(height: 16),
            _contactDetail(
              Icons.badge_outlined,
              'LOGIN ID',
              client.loginId.trim().isEmpty
                  ? 'Not provided'
                  : client.loginId.trim(),
            ),
            if (phone.isNotEmpty) ...[
              const SizedBox(height: 16),
              _contactDetail(Icons.phone_outlined, 'PHONE', phone),
            ],
            if (address.isNotEmpty) ...[
              const SizedBox(height: 16),
              _contactDetail(Icons.location_on_outlined, 'ADDRESS', address),
            ],
            const SizedBox(height: 20),
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 14,
                  color: Color(0xFF94A3B8),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    assignment.createdAt == null
                        ? 'Assignment date unavailable'
                        : 'Assigned ${_assignmentDate(assignment.createdAt!)}',
                    style: _style(11, FontWeight.w500, muted: true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _assignmentBadge(String status) {
    final value = status.trim();
    final normalized = value.toUpperCase();
    final color = switch (normalized) {
      'PENDING' => const Color(0xFFB45309),
      'ACTIVE' || 'ACCEPTED' || 'ASSIGNED' => const Color(0xFF047857),
      'REJECTED' => const Color(0xFFB91C1C),
      'COMPLETED' => const Color(0xFF1D4ED8),
      _ => const Color(0xFF64748B),
    };
    final label = value.isEmpty ? 'Unknown status' : value.replaceAll('_', ' ');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        softWrap: true,
        style: _style(10, FontWeight.w700).copyWith(color: color),
      ),
    );
  }

  Widget _contactDetail(IconData icon, String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Icon(icon, size: 17, color: const Color(0xFF94A3B8)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: _style(
                9,
                FontWeight.w700,
                muted: true,
              ).copyWith(letterSpacing: .8),
            ),
            const SizedBox(height: 4),
            SelectableText(
              value,
              style: _style(13, FontWeight.w500).copyWith(height: 1.5),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _directorySurface(Widget child) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: Color(0xFFE2E8F0)),
    ),
    child: child,
  );

  InputDecoration _directoryInput(String label) => InputDecoration(
    labelText: label,
    labelStyle: _style(11, FontWeight.w500, muted: true),
    floatingLabelBehavior: FloatingLabelBehavior.always,
    filled: true,
    fillColor: const Color(0xFFFAFBFC),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.primaryRed, width: 1.5),
    ),
  );

  String _assignmentDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final local = date.toLocal();
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }

  TextStyle _style(double size, FontWeight weight, {bool muted = false}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: weight,
        color: muted ? const Color(0xFF64748B) : const Color(0xFF111827),
      );
}

/// Presentation-only text controller: external Clear filters also clears the field.
class _AssignedClientSearchField extends StatefulWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const _AssignedClientSearchField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  State<_AssignedClientSearchField> createState() =>
      _AssignedClientSearchFieldState();
}

class _AssignedClientSearchFieldState
    extends State<_AssignedClientSearchField> {
  late final TextEditingController _text;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _AssignedClientSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_text.text != widget.value) {
      _text.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    onChanged: widget.onChanged,
    textInputAction: TextInputAction.search,
    autocorrect: false,
    enableSuggestions: false,
    style: GoogleFonts.plusJakartaSans(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      color: const Color(0xFF111827),
    ),
    decoration: InputDecoration(
      labelText: 'Search clients',
      hintText: 'Name, email or login ID',
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: GoogleFonts.plusJakartaSans(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: const Color(0xFF64748B),
      ),
      hintStyle: GoogleFonts.plusJakartaSans(
        fontSize: 12,
        color: const Color(0xFF94A3B8),
      ),
      filled: true,
      fillColor: const Color(0xFFFAFBFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      prefixIcon: const Icon(
        Icons.search_rounded,
        size: 20,
        color: Color(0xFF64748B),
      ),
      suffixIcon: widget.value.isEmpty
          ? null
          : IconButton(
              tooltip: 'Clear client search',
              icon: const Icon(Icons.close_rounded, size: 18),
              onPressed: () => widget.onChanged(''),
            ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.primaryRed, width: 1.5),
      ),
    ),
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }
}
