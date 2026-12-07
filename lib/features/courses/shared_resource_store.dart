import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint, listEquals;
import 'package:supabase_flutter/supabase_flutter.dart' hide User;

import 'courses_screen.dart';
import 'resource_store.dart';

const cloudPdfLimit = 10 * 1024 * 1024;

String uploadObjectKey({
  required String author,
  required Resource draft,
  required Map<String, dynamic> details,
  required Uint8List bytes,
  required String extension,
}) {
  final signature = jsonEncode([
    author,
    draft.uploadedAt.microsecondsSinceEpoch,
    draft.courseCode,
    details,
    sha256.convert(bytes).toString(),
  ]);
  final hash = sha256.convert(utf8.encode(signature)).toString();
  return 'shared/${hash.substring(0, 32)}.$extension';
}

String uploadFailureMessage(Object error) {
  if (error is ResourceUploadException) return error.message;
  if (error is FormatException) return error.message;
  if (error is FileSystemException) {
    return 'Could not read the selected file. Choose it again and retry.';
  }
  if (error is SocketException) {
    return 'Could not reach the upload service. Check your connection and retry.';
  }
  if (error is FirebaseAuthException ||
      error is PostgrestException && error.code == 'PGRST301') {
    return 'Could not verify your account. Sign in again and retry.';
  }
  if (error is PostgrestException && error.code == '42501' ||
      error is StorageException && error.statusCode == '403') {
    return 'Upload access denied. Check that you are signed in and have joined this course.';
  }
  if (error is PostgrestException && error.code == '23514') {
    return 'The service rejected the file details. Check the filename, title and page count.';
  }
  if (error is StorageException && error.statusCode == '413') {
    return 'The file exceeds the upload limit. Choose a smaller file.';
  }
  final code = switch (error) {
    PostgrestException e => e.code,
    StorageException e => e.statusCode,
    _ => null,
  };
  return 'Upload could not be confirmed. Retry this form.'
      '${code == null ? '' : ' (Code $code)'}';
}

class SharedResourceStore extends ResourceStore {
  @override
  int get maxUploadBytes => cloudPdfLimit;

  static final instance = SharedResourceStore();
  SupabaseClient get _db => Supabase.instance.client;
  StorageFileApi get _files => _db.storage.from('course-pdfs');
  User get _user => FirebaseAuth.instance.currentUser!;

  Future<Set<String>> joined() async {
    final rows = await _db.from('otu_members').select('course');
    return rows.map((row) => row['course'] as String).toSet();
  }

  Future<void> setJoined(String course, bool joined) async {
    if (joined) {
      try {
        await _db.from('otu_members').insert({'course': course});
      } on PostgrestException catch (e) {
        if (e.code != '23505') rethrow;
      }
    } else {
      await _db
          .from('otu_members')
          .delete()
          .eq('course', course)
          .eq('student', _user.uid);
    }
  }

  Resource _resource(Map<String, dynamic> row) {
    final d = row['details'] as Map<String, dynamic>;
    return Resource(
      id: row['id'],
      courseCode: row['course'],
      title: d['title'],
      type:
          ResourceType.values.where((v) => v.name == d['type']).firstOrNull ??
          ResourceType.other,
      semester: d['semester'],
      materialDate:
          DateTime.tryParse(d['date']) ?? DateTime.parse(row['created_at']),
      pageCount: d['pages'],
      description: d['description'] ?? '',
      uploaderEmail: row['email'],
      uploaderName:
          d['uploaderName'] as String? ??
          (row['author'] == _user.uid ? _user.displayName : null),
      downloadCount: row['download_count'] as int?,
      currentUserId: _user.email ?? '',
      ownedByViewer: row['author'] == _user.uid,
      uploadedAt: DateTime.parse(row['created_at']).toLocal(),
      cloudKey: row['object_key'],
      fileName: d['name'],
      fileSizeBytes: d['size'],
    );
  }

  @override
  Future<List<Resource>> loadFor(
    String courseCode,
    String currentUserEmail,
  ) async {
    final rows = await _db
        .from('otu_resources')
        .select()
        .eq('course', courseCode)
        .eq('ready', true)
        .order('created_at');
    final resources = rows.map(_resource).toList();
    try {
      final local = await ResourceStore.instance.loadFor(
        courseCode,
        currentUserEmail,
      );
      resources.addAll(local.where((r) => r.hasFile && r.isMine));
    } on Exception catch (error) {
      // A problem reading older device copies should not hide shared PDFs.
      debugPrint('Could not load device resources (${error.runtimeType}).');
    }
    return resources;
  }

  @override
  Future<Resource> add(Resource draft, PickedResourceFile file) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const ResourceUploadException('Sign in again to upload a file.');
    }
    if (file.name.trim().isEmpty || file.name.runes.length > 255) {
      throw const FormatException(
        'Choose a filename between 1 and 255 characters.',
      );
    }
    final attachment = File(file.path);
    if (await attachment.length() > cloudPdfLimit) {
      throw const FormatException('File exceeds 10 MiB.');
    }
    final bytes = await attachment.readAsBytes();
    final extension = file.extension;
    final (mimeType, header) = switch (extension) {
      'pdf' => ('application/pdf', '%PDF-'.codeUnits),
      'jpg' => ('image/jpeg', const [255, 216, 255]),
      'png' => ('image/png', const [137, 80, 78, 71, 13, 10, 26, 10]),
      _ => throw const FormatException('Choose a PDF, PNG, or JPEG file.'),
    };
    if (!listEquals(bytes.take(header.length).toList(), header)) {
      throw const FormatException('The file contents do not match its format.');
    }
    final details = {
      'title': draft.title,
      if (user.displayName?.trim().isNotEmpty == true)
        'uploaderName': user.displayName!.trim(),
      'type': draft.type.name,
      'semester': draft.semester,
      'date': draft.materialDate.toIso8601String(),
      'pages': draft.pageCount,
      'description': draft.description,
      'name': file.name,
      'size': bytes.length,
    };
    // Retrying the same form and file resumes the same upload after a lost response.
    final key = uploadObjectKey(
      author: user.uid,
      draft: draft,
      details: details,
      bytes: bytes,
      extension: extension,
    );
    final table = _db.from('otu_resources');
    Map<String, dynamic> row;
    try {
      row = await table
          .insert({
            'course': draft.courseCode,
            'details': details,
            'object_key': key,
          })
          .select()
          .single();
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow;
      row = await table.select().eq('object_key', key).single();
    }
    if (row['ready'] != true) {
      try {
        await _files.uploadBinary(
          key,
          bytes,
          fileOptions: FileOptions(contentType: mimeType, cacheControl: '0'),
        );
      } on StorageException catch (e) {
        if (e.statusCode != '409' &&
            e.error != 'Duplicate' &&
            e.error != 'ResourceAlreadyExists') {
          rethrow;
        }
      }
      await _action(row['id'], 'publish');
      row = await table.select().eq('id', row['id']).eq('ready', true).single();
    }
    return _resource(row);
  }

  Future<void> _action(int id, String action) async {
    await _db.rpc('otu_action', params: {'resource_id': id, 'action': action});
  }

  @override
  Future<void> remove(Resource r) => r.cloudKey == null
      ? ResourceStore.instance.remove(r)
      : _action(r.id!, 'delete');
  @override
  Future<void> restore(Resource r) => r.cloudKey == null
      ? ResourceStore.instance.restore(r)
      : _action(r.id!, 'undo');
  @override
  Future<void> deleteFile(Resource resource) async {
    if (resource.cloudKey == null) {
      await ResourceStore.instance.deleteFile(resource);
    }
  }

  Future<Uint8List> download(Resource r) async {
    final response = await _db.functions.invoke(
      'course-pdf',
      body: {'id': r.id},
    );
    return response.data as Uint8List;
  }

  Future<List<Resource>> saved() async {
    final rows = await _db
        .from('otu_saved')
        .select('otu_resources!inner(*)')
        .order('resource', ascending: false);
    return rows.map((r) => _resource(r['otu_resources'])).toList();
  }

  Future<List<({Resource resource, int hearts})>> myUploads() async {
    final rows = await _db
        .from('otu_resources')
        .select()
        .eq('author', _user.uid)
        .eq('ready', true)
        .order('created_at', ascending: false);
    return [
      for (final row in rows)
        (resource: _resource(row), hearts: row['heart_count'] as int? ?? 0),
    ];
  }

  Future<int> recordDownload(Resource resource) async => await _db.rpc(
    'otu_record_download',
    params: {'resource_id': resource.id!},
  ) as int;

  Future<int> heartCount(Resource resource) async {
    final row = await _db
        .from('otu_resources')
        .select('heart_count')
        .eq('id', resource.id!)
        .single();
    return row['heart_count'] as int;
  }

  Future<bool> isLiked(Resource resource) async =>
      await _db
          .from('otu_hearts')
          .select('resource')
          .eq('resource', resource.id!)
          .maybeSingle() !=
      null;

  Future<void> setLiked(Resource resource, bool liked) async {
    final hearts = _db.from('otu_hearts');
    if (liked) {
      try {
        await hearts.insert({'resource': resource.id});
      } on PostgrestException catch (error) {
        if (error.code != '23505') rethrow;
      }
    } else {
      await hearts
          .delete()
          .eq('resource', resource.id!)
          .eq('student', _user.uid);
    }
  }

  Future<bool> isSaved(Resource r) async =>
      await _db
          .from('otu_saved')
          .select('resource')
          .eq('resource', r.id!)
          .maybeSingle() !=
      null;
  Future<void> setSaved(Resource r, bool save) async {
    try {
      if (save) {
        try {
          await _db.from('otu_saved').insert({'resource': r.id});
        } on PostgrestException catch (e) {
          if (e.code != '23505') rethrow;
        }
      } else {
        await _db
            .from('otu_saved')
            .delete()
            .eq('resource', r.id!)
            .eq('student', _user.uid);
      }
    } catch (_) {
      // The write may have committed even if the client lost its response.
      bool? confirmed;
      try {
        confirmed = await isSaved(r);
      } catch (_) {
        // Keep the original write error if verification also fails.
      }
      if (confirmed != save) rethrow;
    }
  }
}
