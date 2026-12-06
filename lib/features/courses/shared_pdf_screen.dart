import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'resource_pdf_preview.dart';

import 'courses_screen.dart';
import 'shared_resource_store.dart';
import 'resource_store.dart';

class SharedPdfScreen extends StatefulWidget {
  const SharedPdfScreen({super.key, required this.resource});
  final Resource resource;
  @override
  State<SharedPdfScreen> createState() => _SharedPdfScreenState();
}

class _SharedPdfScreenState extends State<SharedPdfScreen> {
  final store = SharedResourceStore.instance;
  late Future<Uint8List> pdf = store.download(widget.resource);
  late Future<bool> saved = store.isSaved(widget.resource);
  late Future<bool> liked = store.isLiked(widget.resource);
  bool busy = false;

  Future<void> _toggleHeart(bool value) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await store.setLiked(widget.resource, value);
      if (mounted) {
        setState(() {
          liked = Future.value(value);
        });
      }
    } catch (_) {
      if (mounted) {
        _message('Could not confirm your like. Try again.');
        setState(() {
          liked = store.isLiked(widget.resource);
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _save(bool value) async {
    setState(() => busy = true);
    try {
      await store.setSaved(widget.resource, value);
    } catch (_) {
      if (mounted) _message('Could not update Saved. Try again.');
      return;
    } finally {
      if (mounted) setState(() => busy = false);
    }
    if (mounted) {
      setState(() {
        saved = Future.value(value);
      });
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> _download() async {
    setState(() => busy = true);
    try {
      final uri = await FilePicker.saveFile(
        fileName: widget.resource.fileName ?? 'document.pdf',
        bytes: await pdf,
        mimeType: widget.resource.mimeType,
      );
      if (mounted && uri != null) _message('File downloaded');
    } catch (_) {
      if (mounted) _message('Could not download the file. Try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: pdf,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Scaffold(
          appBar: AppBar(title: Text(widget.resource.title)),
          body: Center(
            child: TextButton(
              onPressed: () => setState(() {
                pdf = store.download(widget.resource);
              }),
              child: const Text('Resource unavailable. Retry'),
            ),
          ),
        );
      }
      if (!snapshot.hasData) {
        return Scaffold(
          appBar: AppBar(title: Text(widget.resource.title)),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      final resource = widget.resource;
      final actions = SafeArea(
        top: false,
        child: Wrap(
          spacing: 12,
          children: [
            FutureBuilder<bool>(
              future: liked,
              builder: (context, state) => IconButton(
                tooltip: state.hasError
                    ? 'Retry like'
                    : state.data == true
                    ? 'Unlike'
                    : 'Like',
                icon: Icon(
                  state.data == true ? Icons.favorite : Icons.favorite_border,
                ),
                onPressed: busy
                    ? null
                    : state.hasError
                    ? () => setState(() {
                        liked = store.isLiked(widget.resource);
                      })
                    : state.hasData
                    ? () => _toggleHeart(!state.data!)
                    : null,
              ),
            ),
            FutureBuilder<bool>(
              future: saved,
              builder: (context, s) {
                if (s.hasError) {
                  return TextButton(
                    onPressed: () => setState(() {
                      saved = store.isSaved(widget.resource);
                    }),
                    child: const Text('Retry bookmark'),
                  );
                }
                final bookmarked = s.data == true;
                return TextButton.icon(
                  onPressed: busy || !s.hasData
                      ? null
                      : () => _save(!bookmarked),
                  icon: Icon(
                    bookmarked ? Icons.bookmark : Icons.bookmark_outline,
                  ),
                  label: Text(bookmarked ? 'Unsave' : 'Save'),
                );
              },
            ),
            FilledButton.icon(
              onPressed: busy ? null : _download,
              icon: const Icon(Icons.download_outlined),
              label: Text(resource.isPhoto ? 'Download photo' : 'Download PDF'),
            ),
          ],
        ),
      );
      if (resource.isPhoto) {
        return Scaffold(
          appBar: AppBar(title: Text(resource.title)),
          body: Center(
            child: InteractiveViewer(
              child: Image.memory(
                snapshot.data!,
                errorBuilder: (_, _, _) =>
                    const Text('Could not display this photo.'),
              ),
            ),
          ),
          bottomNavigationBar: actions,
        );
      }
      return ResourcePdfPreview(
        title: resource.title,
        uri: Uri(path: resource.cloudKey!),
        bytes: snapshot.data!,
        courseCode: resource.courseCode,
        resourceType: resource.type.label,
        uploader: resource.uploaderEmail,
        fileSize: resource.fileSizeBytes == null
            ? null
            : formatFileSize(resource.fileSizeBytes!),
        actions: actions,
      );
    },
  );
}

class SavedResourcesScreen extends StatefulWidget {
  const SavedResourcesScreen({super.key});
  @override
  State<SavedResourcesScreen> createState() => _SavedResourcesScreenState();
}

class _SavedResourcesScreenState extends State<SavedResourcesScreen> {
  late Future<List<Resource>> resources = SharedResourceStore.instance.saved();
  void refresh() => setState(() {
    resources = SharedResourceStore.instance.saved();
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Saved'),
      actions: [
        IconButton(
          tooltip: 'Refresh saved resources',
          onPressed: refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List<Resource>>(
      future: resources,
      builder: (context, s) {
        if (s.hasError) {
          return Center(
            child: TextButton(
              onPressed: refresh,
              child: const Text('Could not load saved resources. Retry'),
            ),
          );
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        if (s.data!.isEmpty) {
          return const Center(child: Text('No saved resources yet.'));
        }
        return ListView(
          children: [
            for (final r in s.data!)
              ListTile(
                title: Text(r.title),
                subtitle: Text(r.courseCode),
                leading: const Icon(Icons.picture_as_pdf_outlined),
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SharedPdfScreen(resource: r),
                    ),
                  );
                  if (mounted) refresh();
                },
              ),
          ],
        );
      },
    ),
  );
}
