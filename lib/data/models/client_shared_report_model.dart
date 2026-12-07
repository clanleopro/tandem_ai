import 'anaiyzed_report_model.dart';

/// Safe engineer summary returned inside a client's shared-report record.
/// Credential fields (password, passwordHash, tokens) are deliberately ignored.
class ClientSharedReportEngineer {
  final String id;
  final String name;
  final String email;
  final String status;
  final String? phone;

  const ClientSharedReportEngineer({
    required this.id,
    required this.name,
    this.email = '',
    this.status = '',
    this.phone,
  });

  factory ClientSharedReportEngineer.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString().trim() ?? '';
    if (id.isEmpty) {
      throw const FormatException(
        'Shared report engineer is missing a valid id.',
      );
    }
    final rawName = json['name'];
    if (rawName != null && rawName is! String) {
      throw const FormatException(
        'Shared report engineer has an invalid name.',
      );
    }
    final name = (rawName as String?)?.trim() ?? '';
    if (name.isEmpty) {
      throw const FormatException(
        'Shared report engineer is missing a valid name.',
      );
    }
    final rawEmail = json['email'];
    if (rawEmail != null && rawEmail is! String) {
      throw const FormatException(
        'Shared report engineer has an invalid email.',
      );
    }
    final rawStatus = json['status'];
    if (rawStatus != null && rawStatus is! String) {
      throw const FormatException(
        'Shared report engineer has an invalid status.',
      );
    }
    final rawPhone = json['phone'];
    if (rawPhone != null && rawPhone is! String) {
      throw const FormatException(
        'Shared report engineer has an invalid phone.',
      );
    }
    final phone = (rawPhone as String?)?.trim();
    return ClientSharedReportEngineer(
      id: id,
      name: name,
      email: (rawEmail as String?)?.trim() ?? '',
      status: (rawStatus as String?)?.trim() ?? '',
      phone: phone == null || phone.isEmpty ? null : phone,
    );
  }
}

/// Normalized review status for client shared reports.
enum ClientShareReviewStatus { pending, accepted, declined, unknown }

/// A report shared by the authenticated client with an assigned engineer.
/// Preserves intentional backend field spellings (`analysisedReportId`,
/// `analysisedReport`, `recivedEngineerId`) and keeps share-record ID,
/// saved report ID, and project ID strictly separate.
class ClientSharedReportModel {
  final String id;
  final String analysisedReportId;
  final String sharedClientId;
  final String recivedEngineerId;
  final String status;
  final String message;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final AnalyzedReportModel analysisedReport;
  final ClientSharedReportEngineer engineer;

  const ClientSharedReportModel({
    required this.id,
    required this.analysisedReportId,
    required this.sharedClientId,
    required this.recivedEngineerId,
    required this.status,
    this.message = '',
    this.createdAt,
    this.updatedAt,
    required this.analysisedReport,
    required this.engineer,
  });

  ClientShareReviewStatus get normalizedStatus {
    switch (status.trim().toUpperCase()) {
      case 'PENDING':
        return ClientShareReviewStatus.pending;
      case 'ACCEPT':
        return ClientShareReviewStatus.accepted;
      case 'REJECT':
        return ClientShareReviewStatus.declined;
      default:
        return ClientShareReviewStatus.unknown;
    }
  }

  String get statusLabel {
    switch (normalizedStatus) {
      case ClientShareReviewStatus.pending:
        return 'Pending';
      case ClientShareReviewStatus.accepted:
        return 'Accepted';
      case ClientShareReviewStatus.declined:
        return 'Declined';
      case ClientShareReviewStatus.unknown:
        final trimmed = status.trim();
        return trimmed.isEmpty ? 'Unknown' : 'Status: $trimmed';
    }
  }

  factory ClientSharedReportModel.fromJson(
    Map<String, dynamic> json, {
    String? expectedClientId,
  }) {
    String requiredNonEmpty(String key) {
      final value = json[key]?.toString().trim() ?? '';
      if (value.isEmpty) {
        throw FormatException('Shared report record is missing a valid $key.');
      }
      return value;
    }

    final id = requiredNonEmpty('id');
    final reportId = requiredNonEmpty('analysisedReportId');
    final clientId = requiredNonEmpty('sharedClientId');
    final engineerId = requiredNonEmpty('recivedEngineerId');

    if (expectedClientId != null &&
        expectedClientId.trim().isNotEmpty &&
        clientId != expectedClientId.trim()) {
      throw const FormatException(
        'Shared report owner does not match the active client.',
      );
    }

    final rawReport = json['analysisedReport'];
    if (rawReport is! Map) {
      throw const FormatException(
        'Shared report record is missing analysisedReport details.',
      );
    }
    final report = AnalyzedReportModel.fromJson(
      Map<String, dynamic>.from(rawReport),
    );
    if ((report.id ?? '').trim() != reportId) {
      throw const FormatException(
        'Nested analysisedReport.id does not match analysisedReportId.',
      );
    }

    final rawEngineer = json['engineer'];
    if (rawEngineer is! Map) {
      throw const FormatException(
        'Shared report record is missing engineer details.',
      );
    }
    final engineer = ClientSharedReportEngineer.fromJson(
      Map<String, dynamic>.from(rawEngineer),
    );
    if (engineer.id.trim() != engineerId) {
      throw const FormatException(
        'Nested engineer.id does not match recivedEngineerId.',
      );
    }

    final status = json['status'];
    if (status is! String || status.trim().isEmpty) {
      throw const FormatException(
        'Shared report record is missing a valid status.',
      );
    }

    final message = json['message'];
    if (message != null && message is! String) {
      throw const FormatException('Shared report message must be text.');
    }

    return ClientSharedReportModel(
      id: id,
      analysisedReportId: reportId,
      sharedClientId: clientId,
      recivedEngineerId: engineerId,
      status: status.trim(),
      message: message is String ? message.trim() : '',
      createdAt: _parseOptionalDate(json['createdAt']),
      updatedAt: _parseOptionalDate(json['updatedAt']),
      analysisedReport: report,
      engineer: engineer,
    );
  }

  static DateTime? _parseOptionalDate(dynamic value) {
    if (value == null) return null;
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return null;
      return DateTime.tryParse(trimmed);
    }
    return null;
  }
}
