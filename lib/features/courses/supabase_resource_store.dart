import 'dart:io';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;

import 'courses_screen.dart';
import 'resource_store.dart';

class SupabaseResourceStore extends ResourceStore {
  SupabaseResourceStore(this._client);

  final SupabaseClient _client;
  final Random _random = Random.secure();

  @override
  int get maxUploadBytes => 10 * 1024 * 1024;

  SupabaseQueryBuilder get _resources => _client.from('course_resources');
  StorageFileApi get _files => _client.storage.from('course-pdfs');

  @override
  Future<List<Resource>> loadFor(
    String courseCode,
    String currentUserEmail,
  ) async {
    final rows = await _resources
        .select()
        .eq('course_code', courseCode)
        .isFilter('removed_at', null)
        .order('uploaded_at');
    return [for (final row in rows) _resourceFromRow(row, currentUserEmail)];
  }

  @override
  Future<Resource> add(Resource draft, PickedResourceFile file) async {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw const ResourceUploadException('Sign in to upload a PDF.');
    }

    final objectId = List.generate(
      16,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final path = '${user.uid}/$objectId.pdf';

    try {
      await _files.upload(
        path,
        File(file.path),
        fileOptions: const FileOptions(contentType: 'application/pdf'),
      );
    } on StorageException catch (error) {
      final code = int.tryParse(error.statusCode ?? '');
      throw ResourceUploadException(
        code == null
            ? 'Could not send the PDF to cloud storage. Try again.'
            : 'Cloud storage rejected the PDF (error $code).',
      );
    }
    try {
      final row = await _resources
          .insert({
            'course_code': draft.courseCode,
            'title': draft.title,
            'resource_type': draft.type.name,
            'semester': draft.semester,
            'material_date': draft.materialDate
                .toIso8601String()
                .split('T')
                .first,
            'page_count': draft.pageCount,
            'description': draft.description,
            'uploader_id': user.uid,
            'uploader_email': email,
            'object_path': path,
            'file_name': file.name,
            'file_size_bytes': file.sizeBytes,
          })
          .select()
          .single();
      return _resourceFromRow(row, email);
    } on PostgrestException catch (error) {
      // Storage policy protects any file that already has a published record.
      try {
        await _files.remove([path]);
      } on Exception {
        // Preserve the original database failure if cleanup also fails.
      }
      final code = error.code;
      final suffix = code != null && RegExp(r'^[A-Z0-9]+$').hasMatch(code)
          ? ' (error $code)'
          : '';
      throw ResourceUploadException(
        'The PDF reached cloud storage, but its course record could not be saved$suffix.',
      );
    }
  }

  @override
  Future<Uri> previewUri(Resource resource) async =>
      Uri.parse(await _files.createSignedUrl(resource.filePath!, 900));

  @override
  Future<void> remove(Resource resource) =>
      _setRemovedAt(resource, DateTime.now().toUtc().toIso8601String());

  @override
  Future<void> restore(Resource resource) => _setRemovedAt(resource, null);

  Future<void> _setRemovedAt(Resource resource, String? removedAt) async {
    await _resources
        .update({'removed_at': removedAt})
        .eq('id', resource.id!)
        .select('id')
        .single();
  }

  @override
  Future<void> deleteFile(Resource resource) async {
    await _files.remove([resource.filePath!]);
    await _resources
        .delete()
        .eq('id', resource.id!)
        .not('removed_at', 'is', null);
  }

  Resource _resourceFromRow(Map<String, dynamic> row, String email) => Resource(
    id: row['id'] as int,
    courseCode: row['course_code'] as String,
    title: row['title'] as String,
    type: ResourceType.values.byName(row['resource_type'] as String),
    semester: row['semester'] as String,
    materialDate: DateTime.parse(row['material_date'] as String),
    pageCount: row['page_count'] as int?,
    description: row['description'] as String,
    uploaderEmail: row['uploader_email'] as String,
    currentUserId: email,
    uploadedAt: DateTime.parse(row['uploaded_at'] as String).toLocal(),
    filePath: row['object_path'] as String,
    fileName: row['file_name'] as String,
    fileSizeBytes: row['file_size_bytes'] as int,
  );
}
