//** */

class SourceDocumentModel {
  final String id;
  final String name;
  final String documentType;
  final int fileSize;
  final String documentURL;
  final DateTime uploadedAt;
  final String projectId;

  const SourceDocumentModel({
    required this.id,
    required this.name,
    required this.documentType,
    required this.fileSize,
    required this.documentURL,
    required this.uploadedAt,
    required this.projectId,
  });

  factory SourceDocumentModel.fromJson(Map<String, dynamic> json) {
    return SourceDocumentModel(
      id: json['id'] as String,
      name: json['name'] as String,
      documentType: json['documentType'] as String,
      // Supports both "1772819" and 1772819.
      fileSize: int.parse(json['fileSize'].toString()),
      documentURL: json['documentURL'] as String,
      uploadedAt: DateTime.parse(json['uploadedAt'] as String),
      projectId: json['projectId'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'documentType': documentType,
      'fileSize': fileSize.toString(),
      'documentURL': documentURL,
      'uploadedAt': uploadedAt.toUtc().toIso8601String(),
      'projectId': projectId,
    };
  }

  String get formattedFileSize {
    if (fileSize >= 1024 * 1024) {
      return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    if (fileSize >= 1024) {
      return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    }
    return '$fileSize B';
  }
}
