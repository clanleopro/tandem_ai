import 'client_account_model.dart';
import 'engineer_account_model.dart';

/// Represents a client-to-engineer assignment record.
/// Sensitive fields such as passwordHash are deliberately excluded.
class ClientAssignmentModel {
  final String id;
  final String clientId;
  final String engineerId;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final ClientAccount client;
  final EngineerAccountModel? engineer;

  const ClientAssignmentModel({
    required this.id,
    required this.clientId,
    required this.engineerId,
    required this.status,
    this.createdAt,
    this.updatedAt,
    required this.client,
    this.engineer,
  });

  factory ClientAssignmentModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'] ?? json['_id'];
    final id = rawId?.toString().trim() ?? '';
    if (id.isEmpty) {
      throw const FormatException(
        'Assignment response is missing assignment ID.',
      );
    }

    final rawClientId = json['clientId'];
    final clientId = rawClientId?.toString().trim() ?? '';
    if (clientId.isEmpty) {
      throw const FormatException('Assignment response is missing client ID.');
    }

    final rawEngineerId = json['engineerId'];
    final engineerId = rawEngineerId?.toString().trim() ?? '';
    if (engineerId.isEmpty) {
      throw const FormatException(
        'Assignment response is missing engineer ID.',
      );
    }

    final rawClient = json['client'];
    if (rawClient is! Map) {
      throw const FormatException(
        'Assignment response is missing client details.',
      );
    }
    final client = ClientAccount.fromJson(Map<String, dynamic>.from(rawClient));

    EngineerAccountModel? engineer;
    final rawEngineer = json['engineer'];
    if (rawEngineer is Map) {
      try {
        engineer = EngineerAccountModel.fromJson(
          Map<String, dynamic>.from(rawEngineer),
        );
      } catch (_) {
        // Engineer object is optional; ignore partial/missing engineer fields.
      }
    }

    return ClientAssignmentModel(
      id: id,
      clientId: clientId,
      engineerId: engineerId,
      status: json['status']?.toString().trim() ?? 'PENDING',
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
      client: client,
      engineer: engineer,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'clientId': clientId,
    'engineerId': engineerId,
    'status': status,
    if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
    'client': client.toJson(),
    if (engineer != null) 'engineer': engineer!.toJson(),
  };
}
