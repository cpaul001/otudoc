import 'package:flutter/material.dart';

import '../../app/supabase_setup.dart';
import '../settings/settings_screen.dart';
import 'course_models.dart';
import 'resources_screen.dart';
import 'shared_resource_store.dart';

class CoursesScreen extends StatefulWidget {
  const CoursesScreen({
    super.key,
    required this.userEmail,
    this.userDisplayName,
  });

  final String userEmail;
  final String? userDisplayName;

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  final List<Course> _courses = [
    Course(code: 'CSCI 3101U', name: 'Mobile Devices', isJoined: true),
    Course(code: 'CSCI 2010U', name: 'Data Structures', isJoined: false),
    Course(
      code: 'INFR 2820U',
      name: 'Algorithms & Data Structures',
      isJoined: true,
    ),
    Course(
      code: 'CSCI 3070U',
      name: 'Analysis & Design of Algorithms',
      isJoined: false,
    ),
  ];

  String _searchQuery = '';
  bool _showJoinedOnly = false;

  List<Course> get _filteredCourses {
    return _courses.where((c) {
      final matchesFilter = !_showJoinedOnly || c.isJoined;
      final matchesQuery =
          _searchQuery.isEmpty ||
          c.code.toLowerCase().contains(_searchQuery) ||
          c.name.toLowerCase().contains(_searchQuery);
      return matchesFilter && matchesQuery;
    }).toList();
  }

  bool _membershipBusy = false;
  bool _membershipError = false;

  @override
  void initState() {
    super.initState();
    if (cloudStorageEnabled) _loadMembership();
  }

  Future<void> _loadMembership() async {
    setState(() {
      _membershipBusy = true;
      _membershipError = false;
    });
    try {
      final joined = await SharedResourceStore.instance.joined();
      if (mounted) {
        setState(() {
          for (final course in _courses) {
            course.isJoined = joined.contains(course.code);
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _membershipError = true);
    } finally {
      if (mounted) setState(() => _membershipBusy = false);
    }
  }

  Future<void> _changeMembership(
    Course course,
    bool join, {
    bool undo = false,
  }) async {
    if (_membershipBusy) return;
    final previousValue = course.isJoined;
    if (cloudStorageEnabled) {
      setState(() => _membershipBusy = true);
      try {
        await SharedResourceStore.instance.setJoined(course.code, join);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not update course membership. Try again.'),
            ),
          );
          await _loadMembership();
        }
        return;
      } finally {
        if (mounted) setState(() => _membershipBusy = false);
      }
    }
    if (!mounted) return;
    setState(() => course.isJoined = join);
    if (undo) return;

    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(join ? 'Joined ${course.code}' : 'Left ${course.code}'),
          duration: const Duration(seconds: 6),
          persist: false,
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              _changeMembership(course, previousValue, undo: true);
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      drawer: const CourseDrawer(),
      appBar: AppBar(title: const Text('Courses')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Search courses', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Code or course name',
                  ),
                  onChanged: (val) =>
                      setState(() => _searchQuery = val.trim().toLowerCase()),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('All')),
                          ButtonSegment(value: true, label: Text('Joined')),
                        ],
                        selected: {_showJoinedOnly},
                        onSelectionChanged: (set) {
                          setState(() => _showJoinedOnly = set.first);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _membershipBusy
                ? const Center(child: CircularProgressIndicator())
                : _membershipError
                ? Center(
                    child: TextButton(
                      onPressed: _loadMembership,
                      child: const Text('Could not load your courses. Retry'),
                    ),
                  )
                : _filteredCourses.isEmpty
                ? const Center(child: Text('No courses found.'))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredCourses.length,
                    itemBuilder: (context, index) {
                      final course = _filteredCourses[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                course.code,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                course.name,
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              if (course.isJoined)
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 8,
                                  children: [
                                    TextButton(
                                      onPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            settings: const RouteSettings(
                                              name: ResourcesScreen.routeName,
                                            ),
                                            builder: (_) => ResourcesScreen(
                                              courseCode: course.code,
                                              courseName: course.name,
                                              userEmail: widget.userEmail,
                                              userDisplayName:
                                                  widget.userDisplayName,
                                            ),
                                          ),
                                        );
                                      },
                                      child: const Text('Open course'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () =>
                                          _changeMembership(course, false),
                                      icon: const Icon(Icons.logout),
                                      label: const Text('Leave course'),
                                    ),
                                  ],
                                )
                              else
                                FilledButton.icon(
                                  onPressed: () =>
                                      _changeMembership(course, true),
                                  icon: const Icon(Icons.add),
                                  label: const Text('Join course'),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Search by course code or course name.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
