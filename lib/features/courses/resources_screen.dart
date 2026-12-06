import 'package:flutter/material.dart';

import '../../app/supabase_setup.dart';
import '../discussion/discussion_view.dart';
import 'course_models.dart';
import 'resource_pdf_preview.dart';
import 'resource_store.dart';
import 'shared_pdf_screen.dart';
import 'shared_resource_store.dart';
import 'upload_resource_screen.dart';

class ResourcesScreen extends StatefulWidget {
  static const routeName = '/course';
  const ResourcesScreen({
    super.key,
    required this.courseCode,
    required this.courseName,
    required this.userEmail,
    this.userDisplayName,
    this.store,
    this.pickPdf,
  });

  final String courseCode;
  final String courseName;
  final String userEmail;
  final String? userDisplayName;

  /// Where resources are saved. Defaults to SQLite on Android; tests pass a
  /// MemoryResourceStore.
  final ResourceStore? store;

  /// How the upload form chooses a PDF. Defaults to the real file picker;
  /// tests pass a fake.
  final PdfPicker? pickPdf;

  @override
  State<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends State<ResourcesScreen> {
  // Filled once the store finishes loading.
  final List<Resource> _resources = [];
  bool _loading = true;
  String? _loadError;

  final _searchController = TextEditingController();
  String _query = '';
  ResourceType? _typeFilter;
  bool _showDiscussion = false;

  // The store to use: the one passed in, or the app-wide default.
  ResourceStore get _store =>
      widget.store ??
      (cloudStorageEnabled
          ? SharedResourceStore.instance
          : ResourceStore.instance);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadResources();
  }

  /// Reads this course's resources from the store.
  Future<void> _loadResources() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final loaded = await _store.loadFor(widget.courseCode, widget.userEmail);
      if (!mounted) return;
      setState(() {
        _resources
          ..clear()
          ..addAll(loaded);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError =
            'Could not load resources. Check your connection and retry.';
      });
    }
  }

  String _uploaderLabel(Resource resource) {
    final displayName = widget.userDisplayName?.trim();
    if (resource.isMine && displayName != null && displayName.isNotEmpty) {
      return displayName;
    }
    return resource.uploaderEmail.split('@').first;
  }

  /// Opens the resource's PDF, or explains why it can't be opened.
  Future<void> _openFile(Resource resource) async {
    if (resource.cloudKey != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SharedPdfScreen(resource: resource),
        ),
      );
      return;
    }
    final filePath = resource.filePath;
    if (filePath == null) {
      _showSnackBar('This sample resource has no file attached.');
      return;
    }
    Uri uri;
    try {
      uri = await _store.previewUri(resource);
    } catch (_) {
      if (mounted) _showSnackBar('Could not open this PDF. Try again.');
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ResourcePdfPreview(
          title: resource.title,
          uri: uri,
          courseCode: resource.courseCode,
          resourceType: resource.type.label,
          uploader: _uploaderLabel(resource),
          fileSize: resource.fileSizeBytes == null
              ? null
              : formatFileSize(resource.fileSizeBytes!),
        ),
      ),
    );
  }

  List<Resource> get _visibleResources {
    return _resources.where((r) {
      final matchesType = _typeFilter == null || r.type == _typeFilter;
      final matchesQuery =
          _query.isEmpty || r.title.toLowerCase().contains(_query);
      return matchesType && matchesQuery;
    }).toList()..sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _openUploadForm() async {
    FocusScope.of(context).unfocus();
    final newResource = await Navigator.of(context).push<Resource>(
      MaterialPageRoute(
        builder: (_) => UploadResourceScreen(
          courseCode: widget.courseCode,
          userEmail: widget.userEmail,
          store: _store,
          pickPdf:
              widget.pickPdf ??
              () => pickPdfFromDevice(
                includeImages: _store is SharedResourceStore,
              ),
        ),
      ),
    );
    if (newResource == null || !mounted) return;

    setState(() {
      _resources.removeWhere(
        (r) => r.id == newResource.id && r.cloudKey == newResource.cloudKey,
      );
      _resources.add(newResource);
      _searchController.clear();
      _query = '';
      _typeFilter = null;
    });
    _showSnackBar('"${newResource.title}" uploaded');
    if (_loadError != null) await _loadResources();
  }

  Future<void> _confirmDelete(Resource resource) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete resource?'),
        content: Text(
          resource.cloudKey == null
              ? '"${resource.title}" will be removed from this device.'
              : '"${resource.title}" will be removed from the course and everyone’s Saved list. Downloaded copies stay on their devices.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Remove from the screen right away, then from the store.
    setState(() => _resources.remove(resource));
    try {
      await _store.remove(resource);
    } catch (_) {
      // Store failed: put it back so the screen matches what's saved.
      if (!mounted) return;
      setState(() => _resources.add(resource));
      _showSnackBar('Could not delete "${resource.title}". Try again.');
      return;
    }
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
    final snackBar = messenger.showSnackBar(
      SnackBar(
        content: const Text('Resource deleted'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 6),
        persist: false,
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () async {
            // Undo: put the record back in the store and on screen.
            try {
              await _store.restore(resource);
              if (mounted) setState(() => _resources.add(resource));
            } catch (_) {
              if (mounted) {
                _showSnackBar(
                  'Could not undo deletion. Refresh the course to check.',
                );
              }
            }
          },
        ),
      ),
    );
    // The PDF is only deleted once the snackbar closes without "Undo",
    // otherwise Undo would bring back a record with no file.
    snackBar.closed.then((reason) async {
      if (reason == SnackBarClosedReason.action) return;
      try {
        await _store.deleteFile(resource);
      } catch (_) {
        if (mounted) _showSnackBar('Resource hidden. File cleanup failed.');
      }
    });
  }

  void _showDetails(Resource resource) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              resource.title,
              style: Theme.of(sheetContext).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(resource.summary),
            if (resource.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(resource.description),
            ],
            const SizedBox(height: 12),
            _DetailRow(label: 'Semester', value: resource.semester),
            _DetailRow(
              label: 'Material date',
              value: formatDate(resource.materialDate),
            ),
            if (resource.hasFile)
              _DetailRow(label: 'Uploaded by', value: _uploaderLabel(resource))
            else
              const Text('Sample resource. No PDF attached.'),
            _DetailRow(
              label: 'Uploaded on',
              value: formatDate(resource.uploadedAt),
            ),
            // File info only exists for real uploads, not sample data.
            if (resource.fileName != null)
              _DetailRow(label: 'File', value: resource.fileName!),
            const SizedBox(height: 16),
            Row(
              children: [
                if (resource.isMine)
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _confirmDelete(resource);
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                const Spacer(),
                if (resource.hasFile)
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _openFile(resource);
                    },
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Open'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resources = _visibleResources;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Course hub'),
        actions: [
          if (cloudStorageEnabled)
            IconButton(
              tooltip: 'Refresh resources',
              icon: const Icon(Icons.refresh),
              onPressed: _loading ? null : _loadResources,
            ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.courseCode,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${widget.courseName} | Joined',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Resources')),
                ButtonSegment(value: true, label: Text('Discussion')),
              ],
              selected: {_showDiscussion},
              onSelectionChanged: (set) {
                FocusScope.of(context).unfocus();
                setState(() => _showDiscussion = set.first);
              },
            ),
          ),
          if (_showDiscussion)
            Expanded(
              child: DiscussionView(
                courseCode: widget.courseCode,
                userEmail: widget.userEmail,
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Search resources',
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() {
                            _searchController.clear();
                            _query = '';
                          }),
                        ),
                ),
                onChanged: (text) =>
                    setState(() => _query = text.trim().toLowerCase()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: DropdownButtonFormField<ResourceType?>(
                isExpanded: true,
                key: ValueKey(_typeFilter),
                initialValue: _typeFilter,
                decoration: const InputDecoration(labelText: 'Type'),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('All resources'),
                  ),
                  for (final type in ResourceType.uploadChoices)
                    DropdownMenuItem(value: type, child: Text(type.label)),
                ],
                onChanged: (value) => setState(() => _typeFilter = value),
              ),
            ),
            Expanded(
              // Spinner while loading, retry on error, otherwise the list.
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _loadError != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_loadError!),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _loadResources,
                            child: const Text('Try again'),
                          ),
                        ],
                      ),
                    )
                  : resources.isEmpty
                  ? _EmptyView(
                      message: _query.isNotEmpty || _typeFilter != null
                          ? 'No resources match your search.'
                          : 'No resources yet.\nBe the first to upload one!',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: resources.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final resource = resources[index];
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              child: Icon(resource.type.icon),
                            ),
                            title: Text(
                              resource.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              resource.hasFile
                                  ? resource.cloudKey == null
                                        ? '${resource.summary} · On this device'
                                        : resource.summary
                                  : '${resource.type.label} | Sample · No PDF',
                            ),
                            trailing: resource.isMine
                                ? const Chip(label: Text('Yours'))
                                : const Icon(Icons.chevron_right),
                            onTap: resource.hasFile
                                ? () => _openFile(resource)
                                : () => _showDetails(resource),
                            onLongPress: resource.hasFile
                                ? () => _showDetails(resource)
                                : resource.isMine
                                ? () => _confirmDelete(resource)
                                : null,
                          ),
                        );
                      },
                    ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: ElevatedButton.icon(
                  onPressed: _loading ? null : _openUploadForm,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Upload resource'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.folder_open, size: 48, color: color),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
