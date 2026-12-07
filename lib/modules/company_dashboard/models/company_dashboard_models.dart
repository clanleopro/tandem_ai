enum CompanyDashboardTab { overview, engineers, clients, reports, settings }

enum ClientCreationOperationState {
  idle,
  creatingClient,
  assigningEngineer,
  completed,
  clientCreationFailed,
  clientCreatedAssignmentFailed,
}

enum AiOutcome {
  reviewRequired,
  insufficientInformation,
  noIssuesFound;

  String get label {
    switch (this) {
      case AiOutcome.reviewRequired:
        return 'Review Required';
      case AiOutcome.insufficientInformation:
        return 'Insufficient Info';
      case AiOutcome.noIssuesFound:
        return 'No Issues Found';
    }
  }
}

enum HumanReviewStatus {
  awaitingReview,
  inReview,
  reviewed;

  String get label {
    switch (this) {
      case HumanReviewStatus.awaitingReview:
        return 'Awaiting Review';
      case HumanReviewStatus.inReview:
        return 'In Review';
      case HumanReviewStatus.reviewed:
        return 'Reviewed';
    }
  }
}

class CompanyProfile {
  final String id;
  final String name;
  final String industry;
  final String email;
  final String phone;
  final String address;
  final String adminName;
  final String adminEmail;
  final String adminRole;

  const CompanyProfile({
    required this.id,
    required this.name,
    required this.industry,
    required this.email,
    required this.phone,
    required this.address,
    required this.adminName,
    required this.adminEmail,
    required this.adminRole,
  });

  CompanyProfile copyWith({
    String? id,
    String? name,
    String? industry,
    String? email,
    String? phone,
    String? address,
    String? adminName,
    String? adminEmail,
    String? adminRole,
  }) {
    return CompanyProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      industry: industry ?? this.industry,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      adminName: adminName ?? this.adminName,
      adminEmail: adminEmail ?? this.adminEmail,
      adminRole: adminRole ?? this.adminRole,
    );
  }
}

/// Safe engineer account fields returned by the existing engineer APIs.
/// Passwords and passwordHash are deliberately excluded.
class EngineerAccountModel {
  final String id;
  final String name;
  final String email;
  final String status;
  final String? phone;
  final String loginId;
  final String companyId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Existing demo-project UI state only. The engineer API does not return or
  /// persist assignments, so this field is never included in toJson().
  final List<String> assignedProjectIds;

  const EngineerAccountModel({
    required this.id,
    required this.name,
    required this.email,
    required this.status,
    required this.loginId,
    required this.companyId,
    this.phone,
    this.createdAt,
    this.updatedAt,
    this.assignedProjectIds = const [],
  });

  factory EngineerAccountModel.fromJson(Map<String, dynamic> json) {
    String requiredString(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Engineer response is missing a valid $key.');
      }
      return value.trim();
    }

    DateTime? date(String key) {
      final value = json[key];
      if (value == null) return null;
      if (value is! String) {
        throw FormatException('Engineer response has an invalid $key.');
      }
      final parsed = DateTime.tryParse(value);
      if (parsed == null) {
        throw FormatException('Engineer response has an invalid $key.');
      }
      return parsed;
    }

    final rawPhone = json['phone'];
    if (rawPhone != null && rawPhone is! String) {
      throw const FormatException('Engineer response has an invalid phone.');
    }
    final phone = (rawPhone as String?)?.trim();

    return EngineerAccountModel(
      id: requiredString('id'),
      name: requiredString('name'),
      email: requiredString('email'),
      status: requiredString('status'),
      loginId: requiredString('loginId'),
      companyId: requiredString('companyId'),
      phone: phone == null || phone.isEmpty ? null : phone,
      createdAt: date('createdAt'),
      updatedAt: date('updatedAt'),
    );
  }

  bool get isActive => status.toLowerCase() == 'active';

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2);
    final value = parts
        .map((part) => part.runes.first)
        .map(String.fromCharCode)
        .join()
        .toUpperCase();
    return value.isEmpty ? '?' : value;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'status': status,
    'loginId': loginId,
    'companyId': companyId,
    if (phone != null) 'phone': phone,
    if (createdAt != null) 'createdAt': createdAt!.toUtc().toIso8601String(),
    if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
  };

  /// Keeps the pre-existing local demo-project methods compatible; this makes
  /// no backend assignment request and cannot alter account data or status.
  EngineerAccountModel copyWith({List<String>? assignedProjectIds}) {
    return EngineerAccountModel(
      id: id,
      name: name,
      email: email,
      status: status,
      loginId: loginId,
      companyId: companyId,
      phone: phone,
      createdAt: createdAt,
      updatedAt: updatedAt,
      assignedProjectIds: List<String>.unmodifiable(
        assignedProjectIds ?? this.assignedProjectIds,
      ),
    );
  }
}

class CompanyProject {
  final String id;
  final String name;
  final String description;
  final String
  status; // 'Active', 'In Review', 'Draft', 'Completed', 'Archived'
  final List<String> assignedEngineerIds;
  final int reportCount;
  final DateTime updatedAt;

  const CompanyProject({
    required this.id,
    required this.name,
    required this.description,
    required this.status,
    required this.assignedEngineerIds,
    required this.reportCount,
    required this.updatedAt,
  });

  CompanyProject copyWith({
    String? id,
    String? name,
    String? description,
    String? status,
    List<String>? assignedEngineerIds,
    int? reportCount,
    DateTime? updatedAt,
  }) {
    return CompanyProject(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      status: status ?? this.status,
      assignedEngineerIds: assignedEngineerIds ?? this.assignedEngineerIds,
      reportCount: reportCount ?? this.reportCount,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class ReportFinding {
  final String id;
  final String title;
  final String severity; // 'critical', 'high', 'medium', 'low', 'info'
  final String standardName;
  final String standardPage;
  final String planPage;
  final String description;
  final String suggestedAction;

  const ReportFinding({
    required this.id,
    required this.title,
    required this.severity,
    required this.standardName,
    required this.standardPage,
    required this.planPage,
    required this.description,
    required this.suggestedAction,
  });
}

class CompanyAuditReport {
  final String id;
  final String title;
  final String projectId;
  final String projectName;
  final String? assignedEngineerId;
  final String? assignedEngineerName;
  final DateTime generatedAt;
  final AiOutcome aiOutcome;
  final HumanReviewStatus humanReviewStatus;
  final String summary;
  final List<ReportFinding> findings;
  final List<String> sourceReferences;
  final List<String> recommendations;
  final List<String> limitations;

  const CompanyAuditReport({
    required this.id,
    required this.title,
    required this.projectId,
    required this.projectName,
    this.assignedEngineerId,
    this.assignedEngineerName,
    required this.generatedAt,
    required this.aiOutcome,
    required this.humanReviewStatus,
    required this.summary,
    required this.findings,
    required this.sourceReferences,
    required this.recommendations,
    required this.limitations,
  });

  CompanyAuditReport copyWith({
    String? id,
    String? title,
    String? projectId,
    String? projectName,
    String? assignedEngineerId,
    String? assignedEngineerName,
    DateTime? generatedAt,
    AiOutcome? aiOutcome,
    HumanReviewStatus? humanReviewStatus,
    String? summary,
    List<ReportFinding>? findings,
    List<String>? sourceReferences,
    List<String>? recommendations,
    List<String>? limitations,
  }) {
    return CompanyAuditReport(
      id: id ?? this.id,
      title: title ?? this.title,
      projectId: projectId ?? this.projectId,
      projectName: projectName ?? this.projectName,
      assignedEngineerId: assignedEngineerId ?? this.assignedEngineerId,
      assignedEngineerName: assignedEngineerName ?? this.assignedEngineerName,
      generatedAt: generatedAt ?? this.generatedAt,
      aiOutcome: aiOutcome ?? this.aiOutcome,
      humanReviewStatus: humanReviewStatus ?? this.humanReviewStatus,
      summary: summary ?? this.summary,
      findings: findings ?? this.findings,
      sourceReferences: sourceReferences ?? this.sourceReferences,
      recommendations: recommendations ?? this.recommendations,
      limitations: limitations ?? this.limitations,
    );
  }
}
