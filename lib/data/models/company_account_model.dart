/// Safe company fields only. Never retain a password or passwordHash.
class CompanyAccount {
  final String id;
  final String companyName;
  final String companyMail;
  final String companyWebsite;
  final String companyAddress;
  final String administratorName;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CompanyAccount({
    required this.id,
    required this.companyName,
    required this.companyMail,
    this.companyWebsite = '',
    required this.companyAddress,
    required this.administratorName,
    required this.createdAt,
    required this.updatedAt,
  });

  factory CompanyAccount.fromJson(Map<String, dynamic> json) {
    String field(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Company response is missing $key.');
      }
      return value;
    }

    return CompanyAccount(
      id: field('id'),
      companyName: field('companyName'),
      companyMail: field('companyMail'),
      companyWebsite: json['companyWebsite'] as String? ?? '',
      companyAddress: field('companyAddress'),
      administratorName: field('administratorName'),
      createdAt: DateTime.parse(field('createdAt')),
      updatedAt: DateTime.parse(field('updatedAt')),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'companyName': companyName,
    'companyMail': companyMail,
    'companyWebsite': companyWebsite,
    'companyAddress': companyAddress,
    'administratorName': administratorName,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };
}
