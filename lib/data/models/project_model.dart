class ProjectModel {
  final String id;
  final String name;
  final String description;
  final String status;
  final String? creationMethod;
  final DateTime? submittedAt;
  final DateTime? createdAt;
  final DateTime updatedAt;
  final String? companyId;
  final String? clientId;
  final String? accessTokenId;
  final bool hasReport;

  // Compatibility with existing UI using project.category.
  String get category => description;

  const ProjectModel({
    required this.id,
    required this.name,
    String? description,
    String? category,
    this.status = 'DRAFT',
    this.creationMethod,
    this.submittedAt,
    this.createdAt,
    required this.updatedAt,
    this.companyId,
    this.clientId,
    this.accessTokenId,
    this.hasReport = false,
  }) : description = description ?? category ?? '';

  factory ProjectModel.fromJson(Map<String, dynamic> json) {
    final id = json['projectId'] ?? json['id'];
    final name = json['name'];
    final createdAt = _parseDate(json['createdAt']);

    // For newly created projects, use createdAt when updatedAt is absent.
    final updatedAt = _parseDate(json['updatedAt']) ?? createdAt;

    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('Missing or invalid project ID.');
    }

    if (name is! String || name.trim().isEmpty) {
      throw const FormatException('Missing or invalid project name.');
    }

    if (updatedAt == null) {
      throw const FormatException(
        'Missing or invalid project updatedAt and createdAt.',
      );
    }

    return ProjectModel(
      id: id,
      name: name,
      description:
          json['description'] as String? ?? json['category'] as String? ?? '',
      status: json['status'] as String? ?? 'DRAFT',
      creationMethod: json['creationMethod'] as String?,
      submittedAt: _parseDate(json['submittedAt']),
      createdAt: createdAt,
      updatedAt: updatedAt,
      companyId: json['companyId'] as String?,
      clientId: json['clientId'] as String?,
      accessTokenId: json['accessTokenId'] as String?,
      hasReport: json['hasReport'] as bool? ?? false,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'status': status,
      'creationMethod': creationMethod,
      'submittedAt': submittedAt?.toUtc().toIso8601String(),
      'createdAt': createdAt?.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'companyId': companyId,
      'clientId': clientId,
      'accessTokenId': accessTokenId,
      'hasReport': hasReport,
    };
  }

  ProjectModel copyWith({
    String? id,
    String? name,
    String? description,
    String? category,
    String? status,
    String? creationMethod,
    DateTime? submittedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? companyId,
    String? clientId,
    String? accessTokenId,
    bool? hasReport,
  }) {
    return ProjectModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? category ?? this.description,
      status: status ?? this.status,
      creationMethod: creationMethod ?? this.creationMethod,
      submittedAt: submittedAt ?? this.submittedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      companyId: companyId ?? this.companyId,
      clientId: clientId ?? this.clientId,
      accessTokenId: accessTokenId ?? this.accessTokenId,
      hasReport: hasReport ?? this.hasReport,
    );
  }
}
