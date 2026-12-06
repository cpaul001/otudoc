import 'package:flutter/material.dart';

class Course {
  Course({required this.code, required this.name, this.isJoined = false});

  final String code;
  final String name;
  bool isJoined;
}

enum ResourceType {
  notes('Study notes', Icons.description_outlined),
  practice('Practice questions', Icons.quiz_outlined),
  flashcards('Flashcards', Icons.style_outlined),
  conceptMaps('Concept maps', Icons.account_tree_outlined),
  studyPlanners('Study planners', Icons.calendar_month_outlined),
  other('Other', Icons.category_outlined),
  // Retain stored category names for PDFs saved by earlier versions.
  syllabus('Syllabus', Icons.menu_book_outlined),
  assignment('Assignment', Icons.assignment_outlined),
  exam('Past exam', Icons.fact_check_outlined);

  const ResourceType(this.label, this.icon);

  static const uploadChoices = [
    notes,
    practice,
    flashcards,
    conceptMaps,
    studyPlanners,
    other,
  ];

  final String label;
  final IconData icon;
}

class Resource {
  Resource({
    this.id,
    required this.courseCode,
    required this.title,
    required this.type,
    required this.semester,
    required this.materialDate,
    required this.uploaderEmail,
    required this.currentUserId,
    this.pageCount,
    this.description = '',
    DateTime? uploadedAt,
    this.filePath,
    this.cloudKey,
    this.ownedByViewer,
    this.fileName,
    this.fileSizeBytes,
  }) : uploadedAt =
           uploadedAt ?? DateTime.now(); // new uploads default to "now"

  /// Set by the store once the resource is saved (null on a fresh draft).
  final int? id;

  /// Course this resource belongs to, e.g. "CSCI 3101U".
  final String courseCode;
  final String title;
  final ResourceType type;
  final String semester;
  final DateTime materialDate;
  final int? pageCount;
  final String description;
  final String uploaderEmail;
  final String currentUserId;
  final DateTime uploadedAt;

  /// Local file path or private storage object key.
  final String? filePath;

  /// Original name of the uploaded file, e.g. "week3_notes.pdf".
  final String? fileName;

  /// Size of the uploaded file in bytes.
  final int? fileSizeBytes;

  final String? cloudKey;
  final bool? ownedByViewer;
  bool get isMine =>
      ownedByViewer ??
      (uploaderEmail.toLowerCase() == currentUserId.toLowerCase());

  /// True when a real PDF is attached (false for sample data).
  bool get hasFile => cloudKey != null || filePath != null;

  bool get isPhoto =>
      cloudKey?.endsWith('.jpg') == true || cloudKey?.endsWith('.png') == true;

  String get mimeType => cloudKey?.endsWith('.png') == true
      ? 'image/png'
      : isPhoto
      ? 'image/jpeg'
      : 'application/pdf';

  String get summary {
    final parts = [type.label, isPhoto ? 'Photo' : 'PDF'];
    if (pageCount != null) {
      parts.add('$pageCount ${pageCount == 1 ? 'page' : 'pages'}');
    }
    // Show the file size when we know it.
    if (fileSizeBytes != null) parts.add(formatFileSize(fileSizeBytes!));
    return parts.join(' | ');
  }

  /// Returns a copy with the given fields replaced. The store uses this to
  /// attach the id and saved file path to a draft from the upload form.
  Resource copyWith({
    int? id,
    String? filePath,
    String? fileName,
    int? fileSizeBytes,
  }) {
    return Resource(
      id: id ?? this.id,
      courseCode: courseCode,
      title: title,
      type: type,
      semester: semester,
      materialDate: materialDate,
      uploaderEmail: uploaderEmail,
      currentUserId: currentUserId,
      pageCount: pageCount,
      description: description,
      uploadedAt: uploadedAt,
      cloudKey: cloudKey,
      ownedByViewer: ownedByViewer,
      filePath: filePath ?? this.filePath,
      fileName: fileName ?? this.fileName,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
    );
  }
}

String formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}

const List<String> kSemesters = [
  'Fall 2026',
  'Summer 2026',
  'Winter 2026',
  'Fall 2025',
  'Winter 2025',
];

/// Turns a byte count into something readable, e.g. 1536000 -> "1.5 MB".
String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
