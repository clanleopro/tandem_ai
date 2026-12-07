import 'anaiyzed_report_model.dart';
import 'client_account_model.dart';

/// A client-shared report record received by an engineer.
/// Credential fields in nested API objects are deliberately not modeled.
class SharedReportModel {
  final String id;
  final String analysisedReportId;
  final String sharedClientId;
  final String recivedEngineerId;
  final String status;
  final String message;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final AnalyzedReportModel analysisedReport;
  final ClientAccount client;

  const SharedReportModel({
    required this.id,
    required this.analysisedReportId,
    required this.sharedClientId,
    required this.recivedEngineerId,
    required this.status,
    this.message = '',
    this.createdAt,
    this.updatedAt,
    required this.analysisedReport,
    required this.client,
  });

  factory SharedReportModel.fromJson(Map<String, dynamic> json, {
    String? expectedEngineerId,
  }) {
    String requiredNonEmpty(String key) {
      final value = json[key]?.toString().trim() ?? '';
      if (value.isEmpty) throw FormatException('Shared report record is missing a valid $key.');
      return value;
    }
    final id = requiredNonEmpty('id');
    final reportId = requiredNonEmpty('analysisedReportId');
    final clientId = requiredNonEmpty('sharedClientId');
    final engineerId = requiredNonEmpty('recivedEngineerId');
    if (expectedEngineerId != null && expectedEngineerId.trim().isNotEmpty &&
        engineerId != expectedEngineerId.trim()) {
      throw const FormatException('Shared report recipient does not match the active engineer.');
    }
    final rawReport = json['analysisedReport'];
    if (rawReport is! Map) {
      throw const FormatException('Shared report record is missing analysisedReport details.');
    }
    final report = AnalyzedReportModel.fromJson(Map<String, dynamic>.from(rawReport));
    if ((report.id ?? '').trim() != reportId) {
      throw const FormatException('Nested analysisedReport.id does not match analysisedReportId.');
    }
    final rawClient = json['client'];
    if (rawClient is! Map) {
      throw const FormatException('Shared report record is missing client details.');
    }
    final client = ClientAccount.fromJson(Map<String, dynamic>.from(rawClient));
    if (client.id.trim() != clientId) {
      throw const FormatException('Nested client.id does not match sharedClientId.');
    }
    final status = json['status'];
    if (status is! String || status.trim().isEmpty) {
      // Missing status must not silently become an actionable PENDING record.
      throw const FormatException('Shared report record is missing a valid status.');
    }
    final message = json['message'];
    if (message != null && message is! String) {
      throw const FormatException('Shared report message must be text.');
    }
    return SharedReportModel(
      id: id, analysisedReportId: reportId, sharedClientId: clientId,
      recivedEngineerId: engineerId, status: status.trim(),
      message: message is String ? message.trim() : '',
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
      analysisedReport: report, client: client,
    );
  }
}
