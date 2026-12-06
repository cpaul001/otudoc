import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/supabase_setup.dart';
import 'course_models.dart';
import 'resource_store.dart';
import 'shared_resource_store.dart';

class UploadResourceScreen extends StatefulWidget {
  const UploadResourceScreen({
    super.key,
    required this.courseCode,
    required this.userEmail,
    required this.store,
    required this.pickPdf,
  });

  final String courseCode;
  final String userEmail;

  /// Saves the resource and its PDF when the form is submitted.
  final ResourceStore store;

  /// Opens the file chooser (a fake one in tests).
  final PdfPicker pickPdf;

  @override
  State<UploadResourceScreen> createState() => _UploadResourceScreenState();
}

class _UploadResourceScreenState extends State<UploadResourceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _pagesController = TextEditingController();
  final _descriptionController = TextEditingController();

  ResourceType _type = ResourceType.notes;
  String _semester = kSemesters.first;
  DateTime? _materialDate;
  PickedResourceFile? _file; // the PDF the user chose, null until they pick one
  bool _saving = false;
  bool _confirmingExit = false;

  @override
  void dispose() {
    _titleController.dispose();
    _pagesController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  bool get _hasChanges =>
      _titleController.text.isNotEmpty ||
      _pagesController.text.isNotEmpty ||
      _descriptionController.text.isNotEmpty ||
      _materialDate != null ||
      _file != null || // picking a file counts as an unsaved change
      _type != ResourceType.notes ||
      _semester != kSemesters.first;

  Future<void> _confirmExit() async {
    if (_saving || _confirmingExit) return;
    _confirmingExit = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard upload?'),
        content: const Text('Your unsaved resource details will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    _confirmingExit = false;
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _materialDate ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked != null && mounted) setState(() => _materialDate = picked);
  }

  Future<void> _submit() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fix the highlighted fields')),
      );
      return;
    }

    setState(() => _saving = true);

    // Build the draft from the form fields (no id or saved path yet).
    final pagesText = _pagesController.text.trim();
    final draft = Resource(
      courseCode: widget.courseCode,
      title: _titleController.text.trim(),
      type: _type,
      semester: _semester,
      materialDate: _materialDate!,
      pageCount: _file!.isPhoto || pagesText.isEmpty
          ? null
          : int.parse(pagesText),
      description: _descriptionController.text.trim(),
      uploaderEmail: widget.userEmail,
      currentUserId: widget.userEmail,
    );

    try {
      final saved = await widget.store.add(draft, _file!);
      if (!mounted) return;
      // Hand the saved resource back to the hub so it appears in the list.
      Navigator.of(context).pop(saved);
    } catch (e) {
      // Keep the form filled in so the user can try again.
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is FormatException
                ? e.message
                : cloudStorageEnabled
                ? 'Could not confirm the upload. Check your connection and retry.'
                : 'Upload failed. Please try again.',
          ),
        ),
      );
    }
  }

  Future<void> _takePhoto() async {
    FocusScope.of(context).unfocus();
    try {
      while (mounted) {
        final photo = await ImagePicker().pickImage(
          source: ImageSource.camera,
          imageQuality: 90,
          maxWidth: 2400,
          maxHeight: 2400,
        );
        if (photo == null || !mounted) return;
        final size = await photo.length();
        if (!mounted) return;
        if (size > widget.store.maxUploadBytes) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This photo exceeds the upload limit.'),
            ),
          );
          return;
        }
        final approved = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Review photo'),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: Image.file(File(photo.path), fit: BoxFit.contain),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Retake'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Use photo'),
              ),
            ],
          ),
        );
        if (!mounted || approved == null) return;
        if (!approved) continue;
        setState(() {
          _file = PickedResourceFile(
            path: photo.path,
            name: 'Course photo.jpg',
            sizeBytes: size,
          );
          _pagesController.clear();
          if (_titleController.text.trim().isEmpty) {
            _titleController.text = 'Course photo';
          }
        });
        return;
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the camera.')),
        );
      }
    }
  }

  bool get _acceptsImages => widget.store is SharedResourceStore;

  Future<void> _chooseFile() async {
    FocusScope.of(context).unfocus();
    PickedResourceFile? result;
    try {
      result = await widget.pickPdf();
    } catch (e) {
      // e.g. the picker plugin isn't available on this platform.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the file picker.')),
      );
      return;
    }
    if (result == null || !mounted) return; // user cancelled
    final picked = result; // non-null from here on

    // Double-check the extension in case the picker let something else through.
    if (picked.extension != 'pdf' && !(_acceptsImages && picked.isPhoto)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _acceptsImages
                ? 'Choose a PDF, PNG, or JPEG file.'
                : 'Only PDF files can be uploaded.',
          ),
        ),
      );
      return;
    }
    if (picked.sizeBytes > widget.store.maxUploadBytes) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'That file is too big. The limit is '
            '${formatFileSize(widget.store.maxUploadBytes)}.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _file = picked;
      // Fill in the title from the file name if the user hasn't typed one.
      if (_titleController.text.trim().isEmpty) {
        final name = picked.name;
        _titleController.text = name.substring(0, name.lastIndexOf('.'));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Resource>(
      canPop: !_hasChanges && !_saving,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Upload resource')),
        body: Form(
          key: _formKey,
          onChanged: () => setState(() {}),
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Sharing to ${widget.courseCode}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              // Attachment picker. Wrapped in a FormField so "Upload" shows an error
              // under it when no file was chosen, like the other fields.
              FormField<PickedResourceFile>(
                validator: (_) => _file == null
                    ? _acceptsImages
                          ? 'Choose a PDF, PNG, or JPEG to upload'
                          : 'Choose a PDF to upload'
                    : null,
                builder: (field) => InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _saving
                      ? null
                      : () async {
                          await _chooseFile();
                          if (!mounted || !field.mounted) return;
                          // Re-run validation so the error clears after picking.
                          field.didChange(_file);
                        },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'File',
                      prefixIcon: Icon(
                        _file?.isPhoto == true
                            ? Icons.photo_outlined
                            : Icons.picture_as_pdf_outlined,
                      ),
                      suffixIcon: _file == null
                          ? const Icon(Icons.attach_file)
                          : const Icon(
                              Icons.swap_horiz,
                            ), // tap again to replace
                      errorText: field.errorText,
                    ),
                    child: Text(
                      _file == null
                          ? (_acceptsImages
                                ? 'Choose PDF, PNG, or JPEG'
                                : 'Choose PDF')
                          : '${_file!.name} (${formatFileSize(_file!.sizeBytes)})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              if (widget.store is SharedResourceStore && Platform.isAndroid)
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _saving ? null : _takePhoto,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Take photo'),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'Share files you created or have permission to share. Follow your course’s sharing rules.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                enabled: !_saving,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  hintText: 'e.g. Dart study notes',
                ),
                validator: (val) {
                  final text = val?.trim() ?? '';
                  if (text.isEmpty) return 'Enter a title';
                  if (text.length < 3) return 'Title is too short';
                  return null;
                },
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<ResourceType>(
                isExpanded: true,
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Type'),
                items: [
                  for (final type in ResourceType.uploadChoices)
                    DropdownMenuItem(value: type, child: Text(type.label)),
                ],
                onChanged: _saving ? null : (v) => setState(() => _type = v!),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _semester,
                decoration: const InputDecoration(labelText: 'Semester'),
                items: [
                  for (final s in kSemesters)
                    DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: _saving
                    ? null
                    : (v) => setState(() => _semester = v!),
              ),
              const SizedBox(height: 16),
              FormField<DateTime>(
                validator: (_) =>
                    _materialDate == null ? 'Choose a date' : null,
                builder: (field) => InkWell(
                  onTap: _saving
                      ? null
                      : () async {
                          await _pickDate();
                          if (!mounted || !field.mounted) return;
                          field.didChange(_materialDate);
                        },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Material date',
                      suffixIcon: const Icon(Icons.calendar_today),
                      errorText: field.errorText,
                    ),
                    child: Text(
                      _materialDate == null
                          ? 'Tap to choose'
                          : formatDate(_materialDate!),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_file?.isPhoto != true)
                TextFormField(
                  controller: _pagesController,
                  enabled: !_saving,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Number of pages (optional)',
                  ),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) return null;
                    final pages = int.tryParse(text);
                    return pages == null || pages <= 0
                        ? 'Enter a whole number greater than zero'
                        : null;
                  },
                ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descriptionController,
                enabled: !_saving,
                maxLines: 3,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Uploading PDF…' : 'Upload'),
              ),
              if (_saving) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }
}
