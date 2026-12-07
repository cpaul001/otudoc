import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../courses/courses_screen.dart';
import '../courses/shared_pdf_screen.dart';
import '../courses/shared_resource_store.dart';

class MyUploadsScreen extends StatefulWidget {
  const MyUploadsScreen({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  State<MyUploadsScreen> createState() => _MyUploadsScreenState();
}

class _MyUploadsScreenState extends State<MyUploadsScreen> {
  final store = SharedResourceStore.instance;
  late var uploads = store.myUploads();

  void refresh() => setState(() {
    uploads = store.myUploads();
  });

  Future<void> open(Resource resource) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SharedPdfScreen(
          resource: resource,
          onDelete: () => remove(resource),
        ),
      ),
    );
    if (mounted) refresh();
  }

  Future<bool> remove(Resource resource) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete resource?'),
        content: Text('Remove “${resource.title}” from this course?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return false;
    try {
      await store.remove(resource);
      if (!mounted) return true;
      refresh();
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: const Text('Resource deleted'),
            persist: false,
            duration: const Duration(seconds: 6),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () async {
                try {
                  await store.restore(resource);
                  if (mounted) refresh();
                } catch (_) {
                  if (mounted) _error('Could not undo deletion.');
                }
              },
            ),
          ),
        );
    } catch (_) {
      if (mounted) _error('Could not delete this upload. Try again.');
      return false;
    }
    return true;
  }

  void _error(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My uploads'),
      leading: BackButton(onPressed: widget.onBack),
      actions: [
        IconButton(
          onPressed: refresh,
          tooltip: 'Refresh uploads',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder(
      future: uploads,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: refresh,
              child: const Text('Could not load uploads. Retry'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.requireData;
        if (items.isEmpty) {
          return const Center(
            child: Text('Your course uploads will appear here.'),
          );
        }
        final colors = Theme.of(context).colorScheme;
        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: items.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final item = items[index];
            final r = item.resource;
            final pages = r.pageCount;
            return InkWell(
              key: ValueKey(r.id),
              onTap: () => open(r),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    SizedBox(
                      width: 76,
                      height: 76,
                      child: Stack(
                        children: [
                          Positioned(
                            left: 0,
                            bottom: 0,
                            width: 52,
                            height: 66,
                            child: _Thumbnail(resource: r),
                          ),
                          Positioned(
                            right: 0,
                            top: 0,
                            child: Semantics(
                              label: '${item.hearts} likes',
                              excludeSemantics: true,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 2,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.favorite_border,
                                        size: 14,
                                        color: colors.onPrimaryContainer,
                                      ),
                                      Text(
                                        ' ${item.hearts}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: colors.onPrimaryContainer,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.title,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: r.courseCode,
                                  style: TextStyle(color: colors.primary),
                                ),
                                TextSpan(text: ' · ${r.type.label}'),
                              ],
                            ),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          Text(
                            r.isPhoto
                                ? 'Photo'
                                : pages == null
                                ? 'PDF'
                                : 'PDF · $pages ${pages == 1 ? 'page' : 'pages'}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Upload options',
                      onSelected: (_) => remove(r),
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ),
  );
}

class _Thumbnail extends StatefulWidget {
  const _Thumbnail({required this.resource});
  final Resource resource;
  @override
  State<_Thumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState extends State<_Thumbnail> {
  late final bytes = SharedResourceStore.instance.download(widget.resource);
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Padding(
      padding: const EdgeInsets.all(2),
      child: FutureBuilder<Uint8List>(
        future: bytes,
        builder: (context, snapshot) {
          final placeholder = Icon(
            widget.resource.isPhoto
                ? Icons.image_outlined
                : Icons.picture_as_pdf_outlined,
            size: 20,
          );
          if (!snapshot.hasData) return placeholder;
          if (widget.resource.isPhoto) {
            return Image.memory(
              snapshot.requireData,
              fit: BoxFit.cover,
              cacheWidth: 156,
              errorBuilder: (_, _, _) => placeholder,
            );
          }
          return PdfDocumentViewBuilder(
            documentRef: PdfDocumentRefData(
              snapshot.requireData,
              sourceName: widget.resource.cloudKey!,
            ),
            errorBuilder: (_, _, _) => placeholder,
            builder: (_, document) => document == null || document.pages.isEmpty
                ? placeholder
                : PdfPageView(document: document, pageNumber: 1),
          );
        },
      ),
    ),
  );
}
