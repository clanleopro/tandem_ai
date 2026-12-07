import 'package:get/get.dart';
import 'package:project_tandem/modules/demo_store/assigned_client.dart';

import 'demo_store_models.dart';

/// Singleton shared in-memory store that persists for the duration of
/// the app session and resets on browser/app refresh.
///
/// Registered as a permanent GetX service in [InitialBinding].
/// Both [CompanyDashboardController] and [EngineerDashboardController]
/// read from / write to this store.
class DemoStore extends GetxService {
  // ─── Singleton Access ──────────────────────────────────────────────────────
  static DemoStore get instance => Get.find<DemoStore>();

  // ─── Observable Collections ────────────────────────────────────────────────
  final RxList<AssignedClient> clients = <AssignedClient>[].obs;
  final RxList<ClientProject> clientProjects = <ClientProject>[].obs;

  final RxList<EngineerAssignment> assignments = <EngineerAssignment>[].obs;
  final RxList<AssignmentComment> comments = <AssignmentComment>[].obs;

  // ─── Session State ────────────────────────────────────────────────────────
  /// Currently signed-in engineer ID, set during engineer login.
  final RxString currentEngineerId = ''.obs;

  // ─── Init ─────────────────────────────────────────────────────────────────
  @override
  void onInit() {
    super.onInit();
    _seedData();
  }

  void _seedData() {
    clients.assignAll(_buildSeedClients());
    clientProjects.assignAll(_buildSeedProjects());
    assignments.assignAll(_buildSeedAssignments());
    comments.assignAll(_buildSeedComments());
  }

  // Admin-facing demo actions. Client allocation is independent of reports.
  List<AssignedClient> clientsFor(String engineerId) => engineerId.isEmpty
      ? <AssignedClient>[]
      : clients
            .where((client) => client.assignedEngineerIds.contains(engineerId))
            .toList();

  AssignedClient createClient({
    required String companyName,
    required String contactName,
    required String email,
    required List<String> assignedEngineerIds,
    String phone = '',
    String industry = '',
    String location = '',
    String description = '',
  }) {
    if (companyName.trim().isEmpty || email.trim().isEmpty) {
      throw ArgumentError('Company name and email are required.');
    }
    if (clients.any(
      (client) => client.email.toLowerCase() == email.trim().toLowerCase(),
    )) {
      throw ArgumentError('A client with this email already exists.');
    }
    final client = AssignedClient(
      id: 'client_${DateTime.now().microsecondsSinceEpoch}',
      companyName: companyName.trim(),
      contactName: contactName.trim(),
      email: email.trim(),
      phone: phone.trim(),
      industry: industry.trim(),
      location: location.trim(),
      description: description.trim(),
      assignedEngineerIds: assignedEngineerIds
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList(),
      createdAt: DateTime.now(),
    );
    clients.add(client);
    return client;
  }

  void assignClientToEngineer(String clientId, String engineerId) {
    final index = clients.indexWhere((client) => client.id == clientId);
    if (index < 0 || engineerId.isEmpty) return;
    final client = clients[index];
    clients[index] = client.copyWith(
      assignedEngineerIds: {...client.assignedEngineerIds, engineerId}.toList(),
    );
  }

  void unassignClientFromEngineer(String clientId, String engineerId) {
    final index = clients.indexWhere((client) => client.id == clientId);
    if (index < 0) return;
    clients[index] = clients[index].copyWith(
      assignedEngineerIds: clients[index].assignedEngineerIds
          .where((id) => id != engineerId)
          .toList(),
    );
  }

  // ─── Engineer-Specific Queries ─────────────────────────────────────────────
  List<EngineerAssignment> assignmentsFor(String engineerId) =>
      assignments.where((a) => a.assignedToEngineerId == engineerId).toList();

  List<AssignmentComment> commentsFor(String assignmentId) =>
      comments.where((c) => c.assignmentId == assignmentId).toList();

  List<AssignmentComment> findingCommentsFor(
    String assignmentId,
    String findingId,
  ) => comments
      .where((c) => c.assignmentId == assignmentId && c.findingId == findingId)
      .toList();

  // ─── Mutations ─────────────────────────────────────────────────────────────

  /// Assign a report to an engineer. Returns false if already assigned.
  bool assignReport({
    String? clientId,
    required String reportId,
    required String reportTitle,
    required String projectId,
    required String projectName,
    required String assignedToEngineerId,
    required String assignedToEngineerName,
    required String assignedByName,
    required String message,
    required AssignmentPriority priority,
    required String aiOutcome,
    required String summary,
    List<AssignmentFinding> findings = const [],
    List<String> sourceReferences = const [],
    List<String> recommendations = const [],
    List<String> limitations = const [],
  }) {
    final alreadyExists = assignments.any(
      (a) =>
          a.reportId == reportId &&
          a.assignedToEngineerId == assignedToEngineerId,
    );
    if (alreadyExists) return false;

    assignments.add(
      EngineerAssignment(
        id: 'asgn_${DateTime.now().microsecondsSinceEpoch}',
        clientId:
            clientId ??
            clientProjects
                .firstWhereOrNull((project) => project.id == projectId)
                ?.clientId,
        reportId: reportId,
        reportTitle: reportTitle,
        projectId: projectId,
        projectName: projectName,
        assignedToEngineerId: assignedToEngineerId,
        assignedToEngineerName: assignedToEngineerName,
        assignedByName: assignedByName,
        message: message,
        receivedDate: DateTime.now(),
        priority: priority,
        aiOutcome: aiOutcome,
        summary: summary,
        findings: findings,
        sourceReferences: sourceReferences,
        recommendations: recommendations,
        limitations: limitations,
      ),
    );
    return true;
  }

  void addComment({
    required String assignmentId,
    String? findingId,
    required String authorName,
    required String authorRole,
    required String text,
  }) {
    comments.add(
      AssignmentComment(
        id: 'cmt_${DateTime.now().millisecondsSinceEpoch}',
        assignmentId: assignmentId,
        findingId: findingId,
        authorName: authorName,
        authorRole: authorRole,
        text: text,
        timestamp: DateTime.now(),
      ),
    );
  }

  void updateFindingStatus(
    String assignmentId,
    String findingId,
    FindingReviewStatus status,
  ) {
    final idx = assignments.indexWhere((a) => a.id == assignmentId);
    if (idx == -1) return;
    final assignment = assignments[idx];
    final fi = assignment.findings.indexWhere((f) => f.id == findingId);
    if (fi == -1) return;
    assignment.findings[fi].reviewStatus = status;
    assignments.refresh();
  }

  void updateAssignmentStatus(String assignmentId, AssignmentStatus status) {
    final idx = assignments.indexWhere((a) => a.id == assignmentId);
    if (idx == -1) return;
    assignments[idx].status = status;
    assignments.refresh();
  }

  void saveReviewNote(String assignmentId, String note) {
    final idx = assignments.indexWhere((a) => a.id == assignmentId);
    if (idx == -1) return;
    assignments[idx].reviewNote = note;
    assignments.refresh();
  }

  // ─── Seed Data ────────────────────────────────────────────────────────────

  static List<AssignedClient> _buildSeedClients() => [
    AssignedClient(
      id: 'client_01',
      companyName: 'Titan Heavy Lift',
      contactName: 'Amina Hassan',
      email: 'amina@titan.example',
      phone: '+971 50 000 1001',
      industry: 'Heavy lifting',
      location: 'Abu Dhabi',
      description:
          'Heavy equipment installation and lift-plan document reviews.',
      assignedEngineerIds: ['eng_02'],
      createdAt: DateTime(2026, 10, 1),
    ),
    AssignedClient(
      id: 'client_02',
      companyName: 'Harbour Logistics',
      contactName: 'Daniel Roy',
      email: 'daniel@harbour.example',
      phone: '+971 50 000 1002',
      industry: 'Marine logistics',
      location: 'Dubai',
      description: 'Transport route and equipment movement documentation.',
      assignedEngineerIds: ['eng_02'],
      createdAt: DateTime(2026, 10, 8),
    ),
    AssignedClient(
      id: 'client_03',
      companyName: 'Horizon Energy',
      contactName: 'Maya Thomas',
      email: 'maya@horizon.example',
      phone: '+971 50 000 1003',
      industry: 'Energy',
      location: 'Sharjah',
      description: 'Newly assigned client. No audit reports submitted yet.',
      assignedEngineerIds: ['eng_02'],
      createdAt: DateTime(2026, 11, 10),
    ),
    AssignedClient(
      id: 'client_04',
      companyName: 'Northwind Infrastructure',
      contactName: 'Alex Morgan',
      email: 'alex@northwind.example',
      phone: '+971 50 000 1004',
      industry: 'Construction',
      location: 'Doha',
      description: 'Client assigned to another demo engineer.',
      assignedEngineerIds: ['eng_01'],
      createdAt: DateTime(2026, 10, 12),
    ),
  ];

  static List<ClientProject> _buildSeedProjects() => [
    ClientProject(
      id: 'proj_01',
      clientId: 'client_01',
      name: 'Turbine Generator Dual Lift',
      description: 'Review of turbine installation documents.',
      status: 'Active',
      updatedAt: DateTime(2026, 11, 7),
    ),
    ClientProject(
      id: 'proj_02',
      clientId: 'client_02',
      name: 'Barge Offload & SPMT Transport',
      description: 'Review of transport and route survey documents.',
      status: 'In Review',
      updatedAt: DateTime(2026, 11, 5),
    ),
  ];

  static List<EngineerAssignment> _buildSeedAssignments() {
    return [
      EngineerAssignment(
        id: 'asgn_01',
        clientId: 'client_01',
        reportId: 'rep_01',
        reportTitle: 'Turbine Dual Lift Plan vs LOLER 1998 Standards',
        projectId: 'proj_01',
        projectName: 'Turbine Generator Dual Lift',
        assignedToEngineerId: 'eng_02',
        assignedToEngineerName: 'Marcus Vance',
        assignedByName: 'Divya Admin',
        message: 'Please review findings 1 and 3 carefully — they relate to crane interlock communication protocols. Due before site briefing.',
        receivedDate: DateTime(2026, 11, 7, 9, 15),
        dueDate: DateTime(2026, 11, 12),
        priority: AssignmentPriority.critical,
        aiOutcome: 'Review Required',
        status: AssignmentStatus.inProgress,
        summary: 'Preliminary AI document review completed against LOLER 1998 site appointed person guidelines. The lift plan contains 2 potential deviations that require certified engineer validation prior to lift execution.',
        findings: [
          AssignmentFinding(
            id: 'f_01',
            title: 'Missing Crane Interlock Communication Protocol',
            severity: 'critical',
            standardName: 'LOLER 1998',
            standardPage: 'Section 4.2.1',
            planPage: 'Page 12',
            description: 'The lift plan does not specify a formal interlock protocol for dual-crane communication during the tandem pick. LOLER 1998 Section 4.2.1 requires explicit documented procedures for crane-to-crane signal coordination.',
            suggestedAction: 'Add a crane interlock communication matrix to Appendix B, specifying radio channel allocation, signal codes, and abort procedures.',
            reviewStatus: FindingReviewStatus.confirmed,
          ),
          AssignmentFinding(
            id: 'f_02',
            title: 'Rigging Configuration Load Distribution Not Verified',
            severity: 'high',
            standardName: 'LOLER 1998',
            standardPage: 'Schedule 1',
            planPage: 'Page 18',
            description: 'Load distribution calculations between primary and secondary crane are not independently verified by a third party as required by Schedule 1 for lifts exceeding 10 tonnes.',
            suggestedAction: 'Obtain third-party structural verification certificate for load distribution. Attach to lift plan Section 7.',
            reviewStatus: FindingReviewStatus.notReviewed,
          ),
          AssignmentFinding(
            id: 'f_03',
            title: 'Dynamic Amplification Factor Underspecified',
            severity: 'high',
            standardName: 'LOLER 1998',
            standardPage: 'Annex C',
            planPage: 'Page 23',
            description: 'The dynamic amplification factor (DAF) used (1.10) appears below the recommended minimum of 1.15 for offshore-adjacent operations in wind speeds above Beaufort 4.',
            suggestedAction: 'Revise DAF calculations to account for anticipated Beaufort 5 wind conditions during planned lift window. Update rigging loads accordingly.',
            reviewStatus: FindingReviewStatus.notReviewed,
          ),
        ],
        sourceReferences: [
          'LOLER 1998 — Lifting Operations and Lifting Equipment Regulations',
          'LEEA Code of Practice for Lifting Operations',
          'BS EN 13000:2010 — Mobile Cranes Safety Requirements',
        ],
        recommendations: [
          'Complete pre-lift meeting with both crane operators and document attendance.',
          'Install dedicated radio frequencies for crane-to-crane communication.',
          'Verify wind speed forecast for planned lift window and adjust DAF if required.',
        ],
        limitations: [
          'AI review is based solely on the uploaded documentation set.',
          'Physical site conditions could not be assessed.',
        ],
        reviewNote: 'Started reviewing finding 1. Need clarification on signal codes used on this site.',
      ),
      EngineerAssignment(
        id: 'asgn_02',
        clientId: 'client_02',
        reportId: 'rep_02',
        reportTitle: 'SPMT Transport Route Structural Survey',
        projectId: 'proj_02',
        projectName: 'Barge Offload & SPMT Transport',
        assignedToEngineerId: 'eng_02',
        assignedToEngineerName: 'Marcus Vance',
        assignedByName: 'Divya Admin',
        message: 'Routine review before client handover. No critical findings expected.',
        receivedDate: DateTime(2026, 11, 5, 11, 0),
        dueDate: DateTime(2026, 11, 15),
        priority: AssignmentPriority.medium,
        aiOutcome: 'No Issues Found',
        status: AssignmentStatus.pending,
        summary: 'AI review found no significant deviations in the SPMT route survey documentation against applicable transport regulations and BS EN standards.',
        findings: [],
        sourceReferences: [
          'BS EN 1337 — Structural Bearings',
          'SPMT Transport Code of Practice (ESTA)',
        ],
        recommendations: [
          'Conduct final ground-bearing pressure check at Terminal Gate 4 prior to load-out.',
        ],
        limitations: [
          'Ground condition surveys beyond the submitted geotechnical report were not available for review.',
        ],
      ),
    ];
  }

  static List<AssignmentComment> _buildSeedComments() {
    return [
      AssignmentComment(
        id: 'cmt_01',
        assignmentId: 'asgn_01',
        findingId: 'f_01',
        authorName: 'Marcus Vance',
        authorRole: 'Engineer',
        text: 'Confirmed with site supervisor — current signal codes are verbal hand signals only. We need to document these formally.',
        timestamp: DateTime(2026, 11, 7, 10, 42),
      ),
      AssignmentComment(
        id: 'cmt_02',
        assignmentId: 'asgn_01',
        authorName: 'Divya Admin',
        authorRole: 'Company Admin',
        text: 'Marcus, please also check whether the interlock procedure aligns with the client\'s site safety plan.',
        timestamp: DateTime(2026, 11, 7, 14, 10),
      ),
    ];
  }
}
