import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

class ResourcePdfPreview extends StatelessWidget {
  const ResourcePdfPreview({
    super.key,
    required this.title,
    required this.filePath,
  });

  final String title;
  final String filePath;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: PdfViewer.file(
        filePath,
        params: PdfViewerParams(
          errorBannerBuilder: (context, error, stackTrace, documentRef) {
            return const Center(child: Text('Could not open this PDF.'));
          },
        ),
      ),
    );
  }
}
