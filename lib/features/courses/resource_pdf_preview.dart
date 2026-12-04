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
    this.actions,
  });

  final String title;
  final Uri uri;
  final Uint8List? bytes;
  final Widget? actions;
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
    final muted = colors.onSurfaceVariant;
    final detailsStyle = theme.textTheme.bodyMedium?.copyWith(color: muted);
    const headerColor = Color(0xFF5545F4);

    return PopScope(
      canPop: !_expanded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _expanded) _toggleExpanded();
      },
      child: Scaffold(
        backgroundColor: colors.surface,
        appBar: _expanded
            ? null
            : AppBar(
                title: const Text('Document preview'),
                backgroundColor: headerColor,
                foregroundColor: Colors.white,
              ),
        bottomNavigationBar: _expanded ? null : widget.actions,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => Padding(
              padding: EdgeInsets.all(_expanded ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_expanded)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight * 0.28,
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${widget.courseCode} | ${widget.resourceType}',
                              style: detailsStyle,
                            ),
                            if (widget.uploader.isNotEmpty)
                              Text(
                                'By ${widget.uploader}',
                                style: detailsStyle,
                              ),
                          ],
                        ),
                      ),
                    ),
                  Expanded(
                    key: const ValueKey('pdf-viewer'),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest,
                        border: Border.all(color: colors.outlineVariant),
                        borderRadius: BorderRadius.circular(_expanded ? 0 : 12),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(_expanded ? 0 : 12),
                        child: Column(
                          children: [
                            Expanded(
                              child: widget.bytes != null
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
                                    ),
                            ),
                            const Divider(height: 1),
                            ColoredBox(
                              color: colors.surface,
                              child: Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Previous page',
                                    onPressed: _pageCount > 0 && _page > 1
                                        ? () => _goToPage(_page - 1)
                                        : null,
                                    icon: const Icon(Icons.chevron_left),
                                  ),
                                  Expanded(
                                    child: Text(
                                      _pageCount == 0
                                          ? 'PDF preview'
                                          : 'Page $_page of $_pageCount',
                                      textAlign: TextAlign.center,
                                      style: detailsStyle,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Next page',
                                    onPressed: _page < _pageCount
                                        ? () => _goToPage(_page + 1)
                                        : null,
                                    icon: const Icon(Icons.chevron_right),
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
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (!_expanded)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        widget.fileSize == null
                            ? 'PDF'
                            : 'PDF | ${widget.fileSize}',
                        style: detailsStyle,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
