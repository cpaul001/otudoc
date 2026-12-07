import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otudoc/features/courses/resource_pdf_preview.dart';
import 'package:pdfrx/pdfrx.dart';

void main() {
  testWidgets('Delete closes the preview only after a successful removal', (
    tester,
  ) async {
    var deleted = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            child: const Text('Open preview'),
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => ResourcePdfPreview(
                  title: 'Study notes',
                  uri: Uri(path: 'notes.pdf'),
                  courseCode: 'CSCI 3101U',
                  resourceType: 'Notes',
                  uploader: 'Test student',
                  placeholder: const SizedBox(),
                  onDelete: () async => deleted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open preview'));
    await tester.pumpAndSettle();
    final delete = find.byTooltip('Delete resource');
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(delete, findsOneWidget);

    deleted = true;
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.text('Open preview'), findsOneWidget);
    expect(delete, findsNothing);
  });

  for (final size in [
    const Size(320, 568),
    const Size(740, 320),
    const Size(1024, 768),
  ]) {
    testWidgets('Document preview fits $size at large text size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: size, textScaler: TextScaler.linear(2)),
            child: ResourcePdfPreview(
              title: 'Dart study notes and review questions',
              courseCode: 'CSCI 3101U',
              resourceType: 'Study notes',
              uploader: 'Test student',
              uri: Uri(path: 'notes.pdf'),
              bytes: Uint8List(0),
              actions: const Text('Download PDF'),
              reaction: const Icon(Icons.favorite_border),
            ),
          ),
        ),
      );
      final viewer = find.byType(PdfViewer);
      expect(find.byTooltip('Delete resource'), findsNothing);
      final before = tester.getSize(viewer);
      expect(before.height, greaterThan(60));
      expect(before.width, lessThanOrEqualTo(840));
      await tester.tap(find.byTooltip('Full screen'));
      await tester.pump();
      expect(tester.getSize(viewer).height, greaterThan(before.height));
      await tester.tap(find.byTooltip('Exit full screen'));
      await tester.pump();
      expect(tester.getSize(viewer), before);
      expect(tester.takeException(), isNull);
    });
  }
}
