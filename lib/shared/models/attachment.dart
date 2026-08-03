import 'package:equatable/equatable.dart';

class Attachment extends Equatable {
  const Attachment({
    required this.id,
    required this.propertyId,
    required this.filePath,
    required this.fileName,
    this.contentType,
    required this.uploadedAt,
    required this.isActive,
  });

  final String id;
  final String propertyId;
  final String filePath;
  final String fileName;
  final String? contentType;
  final DateTime uploadedAt;
  final bool isActive;

  factory Attachment.fromJson(Map<String, dynamic> json) {
    return Attachment(
      id: json['id'] as String,
      propertyId: json['property_id'] as String,
      filePath: json['file_path'] as String,
      fileName: json['file_name'] as String,
      contentType: json['content_type'] as String?,
      uploadedAt: DateTime.parse(json['uploaded_at'] as String).toLocal(),
      isActive: json['is_active'] as bool,
    );
  }

  @override
  List<Object?> get props =>
      [id, propertyId, filePath, fileName, contentType, uploadedAt, isActive];
}
