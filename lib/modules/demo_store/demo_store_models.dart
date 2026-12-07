/// Shared in-memory data models used by both Company Dashboard
/// and Engineer Dashboard. All data lives for the duration of the
/// app session and resets on browser/app refresh.
library;

// ─── Engineer Assignment ───────────────────────────────────────────────────────

enum AssignmentPriority { low, medium, high, critical }

enum AssignmentStatus { pending, inProgress, completed, requestedChanges }

enum FindingReviewStatus { notReviewed, confirmed, flagged, dismissed }

class EngineerAssignment {
  final String id;
  final String reportId;
  final String reportTitle;
  final String projectId;
  final String projectName;
  final String assignedToEngineerId;
  final String assignedToEngineerName;
  final String assignedByName;
  final String message;
  final DateTime receivedDate;
  final DateTime? dueDate;
  final AssignmentPriority priority;
  final String
  aiOutcome; // 'Review Required', 'No Issues Found', 'Insufficient Info'
  final String summary;
  final List<AssignmentFinding> findings;
  final List<String> sourceReferences;
  final List<String> recommendations;
  final List<String> limitations;
  AssignmentStatus status;
  String reviewNote;

  EngineerAssignment({
    required this.id,
    required this.reportId,
    required this.reportTitle,
    required this.projectId,
    required this.projectName,
    required this.assignedToEngineerId,
    required this.assignedToEngineerName,
    required this.assignedByName,
    required this.message,
    required this.receivedDate,
    this.dueDate,
    required this.priority,
    required this.aiOutcome,
    required this.summary,
    this.findings = const [],
    this.sourceReferences = const [],
    this.recommendations = const [],
    this.limitations = const [],
    this.status = AssignmentStatus.pending,
    this.reviewNote = '',
    String? clientId,
  });

  get clientId => null;
}

// ─── Assignment Finding ────────────────────────────────────────────────────────

class AssignmentFinding {
  final String id;
  final String title;
  final String severity; // 'critical', 'high', 'medium', 'low', 'info'
  final String standardName;
  final String standardPage;
  final String planPage;
  final String description;
  final String suggestedAction;
  FindingReviewStatus reviewStatus;

  AssignmentFinding({
    required this.id,
    required this.title,
    required this.severity,
    required this.standardName,
    required this.standardPage,
    required this.planPage,
    required this.description,
    required this.suggestedAction,
    this.reviewStatus = FindingReviewStatus.notReviewed,
  });
}

// ─── Assignment Comment ────────────────────────────────────────────────────────

class AssignmentComment {
  final String id;
  final String assignmentId;
  final String? findingId; // null = overall report comment
  final String authorName;
  final String authorRole; // 'Engineer', 'Company Admin'
  final String text;
  final DateTime timestamp;

  const AssignmentComment({
    required this.id,
    required this.assignmentId,
    this.findingId,
    required this.authorName,
    required this.authorRole,
    required this.text,
    required this.timestamp,
  });
}
