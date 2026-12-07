class AnalyzedReportModel {
  /// Server-assigned saved database ID (from `id` or `databaseAnalysisId`).
  final String? id;

  /// Transient analysis/job identifier if returned by POST; distinct from [id].
  final String? analysisId;
  final String projectId;
  final String documentName;
  final String contentName;
  final String reportMarkdown;
  final String model;
  final AnalyzedReportUsageModel usage;

  const AnalyzedReportModel({
    this.id,
    this.analysisId,
    required this.projectId,
    required this.documentName,
    required this.contentName,
    required this.reportMarkdown,
    required this.model,
    required this.usage,
  });

  /// True when the report contains substantive content beyond a lone heading.
  bool get hasSubstantiveContent {
    final lines = reportMarkdown
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.isEmpty) return false;
    if (lines.length == 1 && lines.first.startsWith('#')) {
      return false;
    }
    return true;
  }

  /// Parse a report list item returned by GET /v1/analyses/project/:projectId
  /// or the data envelope returned by the POST analysis endpoint.
  ///
  /// POST analysis response shape (data envelope):
  ///   { analysisId, databaseAnalysisId, report: { title, summary, ... },
  ///     documents: { documentToReview, referenceStandards }, pdf, ... }
  ///
  /// GET list item shape:
  ///   { id, projectId, model, documentName, contentName, reportMarkdown,
  ///     completedAt, createdAt, reportData: { ... } }
  factory AnalyzedReportModel.fromJson(
    Map<String, dynamic> json, {
    String? expectedProjectId,
  }) {
    final nestedReportData = json['reportData'] is Map
        ? Map<String, dynamic>.from(json['reportData'] as Map)
        : (json['report'] is Map
              ? Map<String, dynamic>.from(json['report'] as Map)
              : <String, dynamic>{});

    final documents = json['documents'] is Map
        ? Map<String, dynamic>.from(json['documents'] as Map)
        : <String, dynamic>{};

    final rawId = json['id']?.toString().trim();
    final rawDbId = json['databaseAnalysisId']?.toString().trim();
    final id = (rawId != null && rawId.isNotEmpty)
        ? rawId
        : (rawDbId != null && rawDbId.isNotEmpty ? rawDbId : null);

    final rawAnalysisId = json['analysisId']?.toString().trim();
    final analysisId = (rawAnalysisId != null && rawAnalysisId.isNotEmpty)
        ? rawAnalysisId
        : null;

    // Never fall back to analysisId or databaseAnalysisId as a projectId.
    final returnedProjectId = json['projectId']?.toString().trim() ?? '';
    final contextProjectId = expectedProjectId?.trim() ?? '';
    if (contextProjectId.isNotEmpty &&
        returnedProjectId.isNotEmpty &&
        returnedProjectId != contextProjectId) {
      throw FormatException(
        'Report projectId ($returnedProjectId) does not match selected project ($contextProjectId).',
      );
    }
    final projectId = returnedProjectId.isNotEmpty
        ? returnedProjectId
        : contextProjectId;

    final rawDocName = json['documentName']?.toString().trim() ?? '';
    final reportTitle = nestedReportData['title']?.toString().trim() ?? '';
    final docToReview =
        documents['documentToReview']?.toString().trim() ?? '';
    final documentName = rawDocName.isNotEmpty
        ? rawDocName
        : (reportTitle.isNotEmpty
              ? reportTitle
              : (docToReview.isNotEmpty ? docToReview : 'Audit Report'));

    final rawContentName = json['contentName']?.toString().trim() ?? '';
    final reportSummary =
        nestedReportData['summary']?.toString().trim() ?? '';
    final contentName = rawContentName.isNotEmpty
        ? rawContentName
        : reportSummary;

    final rawMarkdown = json['reportMarkdown'] is String
        ? (json['reportMarkdown'] as String)
        : '';
    final nestedMarkdown = nestedReportData['reportMarkdown'] is String
        ? (nestedReportData['reportMarkdown'] as String)
        : '';
    final reportMarkdown = rawMarkdown.trim().isNotEmpty
        ? rawMarkdown
        : (nestedMarkdown.trim().isNotEmpty
              ? nestedMarkdown
              : _buildMarkdownFromReportData(nestedReportData));

    return AnalyzedReportModel(
      id: id,
      analysisId: analysisId,
      projectId: projectId,
      documentName: documentName,
      contentName: contentName,
      reportMarkdown: reportMarkdown,
      model: json['model']?.toString() ?? '',
      usage: json['usage'] is Map
          ? AnalyzedReportUsageModel.fromJson(
              Map<String, dynamic>.from(json['usage'] as Map),
            )
          : AnalyzedReportUsageModel.empty(),
    );
  }

  /// Build a readable Markdown string from the structured AI report JSON.
  static String _buildMarkdownFromReportData(Map<String, dynamic> data) {
    if (data.isEmpty) return '';
    final buf = StringBuffer();

    final title = data['title'] as String?;
    if (title != null && title.isNotEmpty) buf.writeln('# $title\n');

    final status = data['overall_status'] as String?;
    if (status != null && status.isNotEmpty) {
      final label = status.replaceAll('_', ' ').toUpperCase();
      buf.writeln('**Overall Status:** $label\n');
    }

    final summary = data['summary'] as String?;
    if (summary != null && summary.isNotEmpty) {
      buf.writeln('## Summary\n$summary\n');
    }

    final findings = data['findings'];
    if (findings is List && findings.isNotEmpty) {
      buf.writeln('## Findings\n');
      for (final f in findings) {
        if (f is! Map) continue;
        final sev = (f['severity'] as String? ?? 'info').toUpperCase();
        final ftitle = f['title'] as String? ?? '';
        final desc = f['description'] as String? ?? '';
        buf.writeln('### [$sev] $ftitle');
        if (desc.isNotEmpty) buf.writeln('$desc\n');
        final stdPage = f['standard_page'] as String?;
        final stdEvidence = f['standard_evidence'] as String?;
        if (stdPage != null && stdPage.isNotEmpty) {
          buf.writeln('**Standard page:** $stdPage');
        }
        if (stdEvidence != null && stdEvidence.isNotEmpty) {
          buf.writeln('**Evidence:** $stdEvidence');
        }
        final rec = f['recommendation'] as String?;
        if (rec != null && rec.isNotEmpty) {
          buf.writeln('**Recommendation:** $rec');
        }
        buf.writeln();
      }
    }

    final limitations = data['limitations'];
    if (limitations is List && limitations.isNotEmpty) {
      buf.writeln('## Limitations\n');
      for (final l in limitations) {
        buf.writeln('- $l');
      }
      buf.writeln();
    }

    return buf.toString().trim();
  }

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    if (analysisId != null) 'analysisId': analysisId,
    'projectId': projectId,
    'documentName': documentName,
    'contentName': contentName,
    'reportMarkdown': reportMarkdown,
    'model': model,
    'usage': usage.toJson(),
  };
}

class AnalyzedReportUsageModel {
  final int promptTokenCount;
  final int candidatesTokenCount;
  final int totalTokenCount;
  final List<AnalyzedReportTokenDetailModel> promptTokensDetails;
  final int thoughtsTokenCount;
  final String serviceTier;

  const AnalyzedReportUsageModel({
    required this.promptTokenCount,
    required this.candidatesTokenCount,
    required this.totalTokenCount,
    required this.promptTokensDetails,
    required this.thoughtsTokenCount,
    required this.serviceTier,
  });

  factory AnalyzedReportUsageModel.fromJson(Map<String, dynamic> json) {
    final details = json['promptTokensDetails'] as List? ?? const [];

    return AnalyzedReportUsageModel(
      promptTokenCount: (json['promptTokenCount'] as num?)?.toInt() ?? 0,
      candidatesTokenCount:
          (json['candidatesTokenCount'] as num?)?.toInt() ?? 0,
      totalTokenCount: (json['totalTokenCount'] as num?)?.toInt() ?? 0,
      promptTokensDetails: details
          .whereType<Map>()
          .map(
            (item) => AnalyzedReportTokenDetailModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList(growable: false),
      thoughtsTokenCount: (json['thoughtsTokenCount'] as num?)?.toInt() ?? 0,
      serviceTier: json['serviceTier'] as String? ?? '',
    );
  }

  factory AnalyzedReportUsageModel.empty() => const AnalyzedReportUsageModel(
    promptTokenCount: 0,
    candidatesTokenCount: 0,
    totalTokenCount: 0,
    promptTokensDetails: [],
    thoughtsTokenCount: 0,
    serviceTier: '',
  );

  Map<String, dynamic> toJson() => {
    'promptTokenCount': promptTokenCount,
    'candidatesTokenCount': candidatesTokenCount,
    'totalTokenCount': totalTokenCount,
    'promptTokensDetails': promptTokensDetails
        .map((detail) => detail.toJson())
        .toList(),
    'thoughtsTokenCount': thoughtsTokenCount,
    'serviceTier': serviceTier,
  };
}

class AnalyzedReportTokenDetailModel {
  final String modality;
  final int tokenCount;

  const AnalyzedReportTokenDetailModel({
    required this.modality,
    required this.tokenCount,
  });

  factory AnalyzedReportTokenDetailModel.fromJson(Map<String, dynamic> json) {
    return AnalyzedReportTokenDetailModel(
      modality: (json['modality'] as String?) ?? '',
      tokenCount: (json['tokenCount'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'modality': modality,
    'tokenCount': tokenCount,
  };
}
