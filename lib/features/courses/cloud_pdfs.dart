import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

StorageFileApi get _bucket =>
    Supabase.instance.client.storage.from('course-pdfs');

String _encode(String value) =>
    base64Url.encode(utf8.encode(value)).replaceAll('=', '');

String _folder(String course) {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) throw StateError('Sign in to access your private files.');
  return '$uid/courses/${_encode(course)}';
}

class CloudPdfsScreen extends StatefulWidget {
  const CloudPdfsScreen({super.key, required this.course});
  final String course;
  @override
  State<CloudPdfsScreen> createState() => _CloudPdfsScreenState();
}

class _CloudPdfsScreenState extends State<CloudPdfsScreen> {
  late final folder = _folder(widget.course);
  late Future<List<FileObject>> files = _load();
  Future<List<FileObject>> _load() async {
    final result = <FileObject>[];
    const limit = 100;
    for (var offset = 0; ; offset += limit) {
      final page = await _bucket.list(
        path: folder,
        searchOptions: SearchOptions(limit: limit, offset: offset),
      );
      result.addAll(
        page.where((item) => item.id != null && item.name.endsWith('.pdf')),
      );
      if (page.length < limit) return result;
    }
  }

  String _title(String name) {
    try {
      return utf8.decode(
        base64Url.decode(base64Url.normalize(name.split('.').first)),
      );
    } on FormatException {
      return name;
    }
  }

  void _open(FileObject file) {
    final download = _bucket.download('$folder/${file.name}');
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(_title(file.name))),
          body: FutureBuilder<Uint8List>(
            future: download,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                  child: Text(
                    'Could not download this PDF. Go back and try again.',
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return PdfViewer.data(
                snapshot.data!,
                sourceName: '$folder/${file.name}',
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Earlier private PDFs')),
    body: FutureBuilder<List<FileObject>>(
      future: files,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => files = _load()),
              child: const Text('Could not load PDFs. Retry'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data!;
        if (items.isEmpty) {
          return const Center(
            child: Text('No private cloud PDFs for this course yet.'),
          );
        }
        return ListView.builder(
          itemCount: items.length,
          itemBuilder: (context, i) => ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: Text(_title(items[i].name)),
            onTap: () => _open(items[i]),
          ),
        );
      },
    ),
  );
}
