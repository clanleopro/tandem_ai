/// Safe client fields only. Never retain passwordHash from the API response.
class ClientAccount {
  final String id;
  final String name;
  final String email;
  final String status;
  final String loginId;
  final String? phone;
  final String? address;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ClientAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.status,
    required this.loginId,
    this.phone,
    this.address,
    this.createdAt,
    this.updatedAt,
  });

  factory ClientAccount.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'] ?? json['_id'];
    final id = rawId?.toString().trim() ?? '';
    if (id.isEmpty) {
      throw const FormatException('Client response is missing the client ID.');
    }
    return ClientAccount(
      id: id,
      name: json['name']?.toString().trim() ?? '',
      email: json['email']?.toString().trim() ?? '',
      status: json['status']?.toString().trim() ?? 'Active',
      loginId:
          json['loginID']?.toString().trim() ??
          json['loginId']?.toString().trim() ??
          '',
      phone:
          (json['phone'] != null && json['phone'].toString().trim().isNotEmpty)
          ? json['phone'].toString().trim()
          : null,
      address:
          (json['address'] != null &&
              json['address'].toString().trim().isNotEmpty)
          ? json['address'].toString().trim()
          : null,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'status': status,
    'loginId': loginId,
    if (phone != null) 'phone': phone,
    if (address != null) 'address': address,
    'createdAt': createdAt?.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
  };
}
