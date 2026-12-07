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
