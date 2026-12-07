import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

class ResourcePdfPreview extends StatefulWidget {
  const ResourcePdfPreview({
    super.key,
    required this.title,
    required this.uri,
    required this.courseCode,
    required this.resourceType,
    required this.uploader,
    this.fileSize,
    this.bytes,
    this.placeholder,
    this.actions,
    this.reaction,
    this.onDelete,
  });

  final String title;
  final Uri uri;
  final Uint8List? bytes;
  final Widget? placeholder;
  final Widget? actions;
  final Widget? reaction;
  final Future<bool> Function()? onDelete;
  final String courseCode;
  final String resourceType;
  final String uploader;
  final String? fileSize;

  @override
  State<ResourcePdfPreview> createState() => _ResourcePdfPreviewState();
}

class _ResourcePdfPreviewState extends State<ResourcePdfPreview> {
  final _controller = PdfViewerController();
  int _page = 1;
  int _pageCount = 0;
  bool _expanded = false;

  late final _params = PdfViewerParams(
    backgroundColor: Colors.transparent,
    onViewerReady: (document, controller) {
      if (!mounted) return;
      setState(() {
        _pageCount = document.pages.length;
        _page = controller.pageNumber ?? 1;
      });
    },
    onPageChanged: (page) {
      if (!mounted || page == null || _page == page) return;
      setState(() => _page = page);
    },
    errorBannerBuilder: (context, error, stackTrace, documentRef) {
      return const Center(child: Text('Could not open this PDF.'));
    },
  );

  void _goToPage(int page) {
    if (_controller.isReady && page >= 1 && page <= _pageCount) {
      _controller.goToPage(pageNumber: page);
    }
  }

  void _toggleExpanded() => setState(() => _expanded = !_expanded);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final metadata = [
      'PDF',
      if (widget.fileSize != null) widget.fileSize!,
      if (_pageCount > 0) '$_pageCount ${_pageCount == 1 ? 'page' : 'pages'}',
    ].join(' · ');

    return PopScope(
      canPop: !_expanded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _expanded) _toggleExpanded();
      },
      child: Scaffold(
        appBar: _expanded
            ? null
            : AppBar(
                title: Text(widget.title),
                actions: [
                  if (widget.onDelete case final delete?)
                    PreviewDeleteButton(onDelete: delete),
                ],
              ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: _expanded ? double.infinity : 840,
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  final inset = _expanded
                      ? 0.0
                      : box.maxWidth >= 600
                      ? 24.0
                      : 12.0;
                  return Padding(
                    padding: EdgeInsets.symmetric(horizontal: inset),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!_expanded)
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: box.maxHeight * 0.23,
                            ),
                            child: SingleChildScrollView(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${widget.courseCode} · ${widget.resourceType}',
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                    if (widget.uploader.isNotEmpty)
                                      Text(
                                        'Uploaded by ${widget.uploader}',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        Expanded(
                          key: const ValueKey('pdf-viewer'),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              _expanded ? 0 : 12,
                            ),
                            child: ColoredBox(
                              color: colors.surfaceContainerHighest,
                              child:
                                  widget.placeholder ??
                                  (widget.bytes != null
                                      ? PdfViewer.data(
                                          widget.bytes!,
                                          sourceName: widget.uri.toString(),
                                          controller: _controller,
                                          params: _params,
                                        )
                                      : widget.uri.scheme == 'file'
                                      ? PdfViewer.file(
                                          widget.uri.toFilePath(),
                                          controller: _controller,
                                          params: _params,
                                        )
                                      : PdfViewer.uri(
                                          widget.uri,
                                          controller: _controller,
                                          params: _params,
                                        )),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            const SizedBox(width: 48),
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconButton(
                                    tooltip: 'Previous page',
                                    onPressed: _page > 1
                                        ? () => _goToPage(_page - 1)
                                        : null,
                                    icon: const Icon(Icons.chevron_left),
                                  ),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        _pageCount == 0
                                            ? '—'
                                            : '$_page / $_pageCount',
                                        semanticsLabel: _pageCount == 0
                                            ? 'Loading pages'
                                            : 'Page $_page of $_pageCount',
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Next page',
                                    onPressed: _page < _pageCount
                                        ? () => _goToPage(_page + 1)
                                        : null,
                                    icon: const Icon(Icons.chevron_right),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: _expanded
                                  ? 'Exit full screen'
                                  : 'Full screen',
                              onPressed: _toggleExpanded,
                              icon: Icon(
                                _expanded
                                    ? Icons.fullscreen_exit
                                    : Icons.fullscreen,
                              ),
                            ),
                          ],
                        ),
                        if (!_expanded)
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: box.maxHeight * 0.32,
                            ),
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Divider(height: 1),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 6,
                                          ),
                                          child: Text(
                                            metadata,
                                            style: theme.textTheme.bodyMedium,
                                          ),
                                        ),
                                      ),
                                      if (widget.reaction != null)
                                        widget.reaction!,
                                    ],
                                  ),
                                  if (widget.actions != null) widget.actions!,
                                  const SizedBox(height: 6),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PreviewDeleteButton extends StatefulWidget {
  const PreviewDeleteButton({super.key, required this.onDelete});

  final Future<bool> Function() onDelete;

  @override
  State<PreviewDeleteButton> createState() => _PreviewDeleteButtonState();
}

class _PreviewDeleteButtonState extends State<PreviewDeleteButton> {
  bool _deleting = false;

  Future<void> _delete() async {
    if (_deleting) return;
    setState(() => _deleting = true);
    try {
      final deleted = await widget.onDelete();
      if (mounted && deleted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Delete resource',
    icon: const Icon(Icons.delete_outline),
    onPressed: _deleting ? null : _delete,
  );
}
