import 'dart:math';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/attachment.dart';

class AttachmentRepository {
  final _client = Supabase.instance.client;
  final _random = Random();

  Future<Attachment> uploadAttachment(
    String propertyId,
    String subfolder,
    XFile file,
  ) async {
    final bytes = await file.readAsBytes();
    final uniqueId =
        '${DateTime.now().millisecondsSinceEpoch}${_random.nextInt(1000000)}';
    final storagePath = '$propertyId/$subfolder/$uniqueId-${file.name}';

    await _client.storage.from('attachments').uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: file.mimeType),
        );

    final response = await _client
        .from('attachments')
        .insert({
          'property_id': propertyId,
          'file_path': storagePath,
          'file_name': file.name,
          'content_type': file.mimeType,
          'is_active': true,
        })
        .select()
        .single();

    return Attachment.fromJson(response);
  }

  Future<Uint8List> downloadAttachment(String filePath) async {
    return _client.storage.from('attachments').download(filePath);
  }

  Future<void> deleteAttachment(String id) async {
    await _client
        .from('attachments')
        .update({'is_active': false}).eq('id', id);
  }
}
