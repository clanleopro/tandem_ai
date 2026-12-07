enum ClientStatus { active, inactive }

class AssignedClient {
  final String id;
  final String companyName;
  final String contactName;
  final String email;
  final String phone;
  final String industry;
  final String location;
  final String description;
  final ClientStatus status;
  final List<String> assignedEngineerIds;
  final DateTime createdAt;

  const AssignedClient({
    required this.id,
    required this.companyName,
    required this.contactName,
    required this.email,
    required this.phone,
    required this.industry,
    required this.location,
    required this.description,
    required this.assignedEngineerIds,
    required this.createdAt,
    this.status = ClientStatus.active,
  });

  AssignedClient copyWith({
    List<String>? assignedEngineerIds,
    ClientStatus? status,
  }) => AssignedClient(
    id: id,
    companyName: companyName,
    contactName: contactName,
    email: email,
    phone: phone,
    industry: industry,
    location: location,
    description: description,
    createdAt: createdAt,
    assignedEngineerIds: assignedEngineerIds ?? this.assignedEngineerIds,
    status: status ?? this.status,
  );
}

class ClientProject {
  final String id;
  final String clientId;
  final String name;
  final String description;
  final String status;
  final DateTime updatedAt;

  const ClientProject({
    required this.id,
    required this.clientId,
    required this.name,
    required this.description,
    required this.status,
    required this.updatedAt,
  });
}
