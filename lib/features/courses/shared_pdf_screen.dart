import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'resource_pdf_preview.dart';

import 'courses_screen.dart';
import 'shared_resource_store.dart';
import 'resource_store.dart';

class SharedPdfScreen extends StatefulWidget {
  const SharedPdfScreen({super.key, required this.resource, this.onDelete});
  final Resource resource;
  final Future<bool> Function()? onDelete;
  @override
  State<SharedPdfScreen> createState() => _SharedPdfScreenState();
}

class _SharedPdfScreenState extends State<SharedPdfScreen> {
  final store = SharedResourceStore.instance;
  late Future<Uint8List> pdf = store.download(widget.resource);
  late Future<bool> saved = store.isSaved(widget.resource);
  late Future<bool> liked = store.isLiked(widget.resource);
  late Future<int> hearts = store.heartCount(widget.resource);
  late int? downloads = widget.resource.downloadCount;
  bool busy = false;
  bool downloading = false;

  Future<void> _toggleHeart(bool value) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await store.setLiked(widget.resource, value);
      if (mounted) {
        setState(() {
          liked = Future.value(value);
          hearts = store.heartCount(widget.resource);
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
    if (downloading) return;
    setState(() => downloading = true);
    try {
      final bytes = await pdf;
      if (!mounted) return;
      final resource = widget.resource;
      final destination = await FilePicker.saveFile(
        fileName:
            resource.fileName ?? (resource.isPhoto ? 'photo' : 'document.pdf'),
        bytes: bytes,
        mimeType: resource.mimeType,
      );
      if (destination == null) return;
      if (mounted) _message('File saved.');
      unawaited(_recordDownload(resource));
    } catch (_) {
      if (mounted) _message('Could not download the file. Try again.');
    } finally {
      if (mounted) setState(() => downloading = false);
    }
  }

  Future<void> _recordDownload(Resource resource) async {
    try {
      final count = await store
          .recordDownload(resource)
          .timeout(const Duration(seconds: 10));
      if (mounted && (downloads == null || count > downloads!)) {
        setState(() => downloads = count);
      }
    } catch (_) {
      if (mounted) {
        _message('File saved. Could not confirm the download count.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: pdf,
    builder: (context, snapshot) {
      Widget? placeholder;
      if (snapshot.hasError) {
        placeholder = Center(
          child: TextButton(
            onPressed: () => setState(() {
              pdf = store.download(widget.resource);
            }),
            child: const Text('Resource unavailable. Retry'),
          ),
        );
      } else if (!snapshot.hasData) {
        placeholder = const Center(child: CircularProgressIndicator());
      }
      final resource = widget.resource;
      final heart = FutureBuilder<bool>(
        future: liked,
        builder: (context, state) {
          final active = state.data == true;
          return TextButton.icon(
            onPressed: busy
                ? null
                : state.hasError
                ? () => setState(() {
                    liked = store.isLiked(resource);
                    hearts = store.heartCount(resource);
                  })
                : state.hasData
                ? () => _toggleHeart(!active)
                : null,
            icon: Icon(active ? Icons.favorite : Icons.favorite_border),
            label: FutureBuilder<int>(
              future: hearts,
              builder: (_, count) => Text(
                state.hasError
                    ? 'Retry like'
                    : count.hasData
                    ? '${count.data}'
                    : 'Like',
              ),
            ),
          );
        },
      );
      final reaction = Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          heart,
          Tooltip(
            message: 'Downloads',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.download_outlined, size: 18),
                Text(
                  downloads?.toString() ?? '—',
                  semanticsLabel: downloads == null
                      ? 'Download count unavailable'
                      : '$downloads downloads',
                ),
              ],
            ),
          ),
        ],
      );
      final actions = Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: downloading || placeholder != null ? null : _download,
              icon: const Icon(Icons.download_outlined),
              label: Text(
                downloading
                    ? 'Saving…'
                    : resource.isPhoto
                    ? 'Download photo'
                    : 'Download PDF',
              ),
            ),
          ),
          const SizedBox(width: 8),
          FutureBuilder<bool>(
            future: saved,
            builder: (_, state) {
              final active = state.data == true;
              return IconButton.outlined(
                tooltip: state.hasError
                    ? 'Retry bookmark'
                    : active
                    ? 'Unsave'
                    : 'Save',
                onPressed: busy
                    ? null
                    : state.hasError
                    ? () => setState(() {
                        saved = store.isSaved(resource);
                      })
                    : state.hasData
                    ? () => _save(!active)
                    : null,
                icon: Icon(active ? Icons.bookmark : Icons.bookmark_outline),
              );
            },
          ),
        ],
      );
      if (resource.isPhoto) {
        return Scaffold(
          appBar: AppBar(
            actions: [
              if (resource.isMine && widget.onDelete != null)
                PreviewDeleteButton(onDelete: widget.onDelete!),
            ],
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(resource.title),
                Text(
                  'Uploaded by ${resource.authorLabel}',
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
          ),
          body:
              placeholder ??
              Center(
                child: InteractiveViewer(
                  child: Image.memory(
                    snapshot.data!,
                    errorBuilder: (_, _, _) =>
                        const Text('Could not display this photo.'),
                  ),
                ),
              ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [reaction, actions],
              ),
            ),
          ),
        );
      }
      return ResourcePdfPreview(
        onDelete: resource.isMine ? widget.onDelete : null,
        title: resource.title,
        uri: Uri(path: resource.cloudKey!),
        bytes: snapshot.data,
        placeholder: placeholder,
        courseCode: resource.courseCode,
        resourceType: resource.type.label,
        uploader: resource.authorLabel,
        fileSize: resource.fileSizeBytes == null
            ? null
            : formatFileSize(resource.fileSizeBytes!),
        actions: actions,
        reaction: reaction,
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
