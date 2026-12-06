import 'package:flutter/material.dart';
import 'package:otudoc/features/news_feed/news_feed_screen.dart';

import '../features/courses/courses_screen.dart';
import '../features/courses/shared_pdf_screen.dart';
import '../features/account/account_screen.dart';
import '../features/account/my_uploads_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({
    super.key,
    required this.userEmail,
    this.userDisplayName,
  });
  final String userEmail;
  final String? userDisplayName;

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  final courses = GlobalKey<NavigatorState>();
  static const coursesIndex = 1;
  static const accountIndex = 3;
  int selected = 0;
  bool showingUploads = false;

  void select(int index) {
    if (index != selected) setState(() => selected = index);
  }

  static const destinations = [
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home),
      label: 'Home',
    ),
    NavigationDestination(
      icon: Icon(Icons.menu_book_outlined),
      selectedIcon: Icon(Icons.menu_book),
      label: 'Courses',
    ),
    NavigationDestination(
      icon: Icon(Icons.bookmark_outline),
      selectedIcon: Icon(Icons.bookmark),
      label: 'Saved',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: 'Account',
    ),
  ];

  String? courseRoute = Navigator.defaultRouteName;
  late final observer = _CourseRouteObserver((name) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && courseRoute != name) setState(() => courseRoute = name);
    });
  });

  bool get compact =>
      selected == coursesIndex && courseRoute == ResourcesScreen.routeName;

  void selectDestination(int index) {
    if (compact && index == coursesIndex) {
      courses.currentState!.popUntil((route) => route.isFirst);
    } else {
      select(index);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: selected == 0 || selected == coursesIndex,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && selected == accountIndex && showingUploads) {
        setState(() => showingUploads = false);
      } else if (!popped && selected != 0) {
        select(0);
      }
    },
    child: Column(
      children: [
        Expanded(
          child: IndexedStack(
            index: selected,
            children: [
              const NewsFeedScreen(),
              NavigatorPopHandler<Object?>(
                enabled: selected == coursesIndex,
                onPopWithResult: (_) {
                  if (selected == coursesIndex &&
                      courses.currentState!.canPop()) {
                    courses.currentState!.maybePop();
                  }
                },
                child: Navigator(
                  key: courses,
                  observers: [observer],
                  onGenerateRoute: (settings) => MaterialPageRoute<void>(
                    settings: settings,
                    builder: (context) => CoursesScreen(
                      userEmail: widget.userEmail,
                      userDisplayName: widget.userDisplayName,
                    ),
                  ),
                ),
              ),
              // Read bookmarks again after returning from another tab.
              if (selected == 2)
                const SavedResourcesScreen()
              else
                const SizedBox.shrink(),
              if (selected == accountIndex && showingUploads)
                MyUploadsScreen(
                  onBack: () => setState(() => showingUploads = false),
                )
              else if (selected == accountIndex)
                AccountScreen(
                  onMyUploads: () => setState(() => showingUploads = true),
                  userEmail: widget.userEmail,
                  userDisplayName: widget.userDisplayName,
                )
              else
                const SizedBox.shrink(),
            ],
          ),
        ),
        if (selected != coursesIndex ||
            compact ||
            courseRoute == Navigator.defaultRouteName)
          _SectionBar(
            key: const ValueKey('section-navigation'),
            selected: selected,
            compact: compact,
            onSelected: selectDestination,
            destinations: destinations,
          ),
      ],
    ),
  );
}

class _CourseRouteObserver extends NavigatorObserver {
  _CourseRouteObserver(this.onChange);
  final ValueChanged<String?> onChange;
  @override
  void didChangeTop(
    Route<dynamic> topRoute,
    Route<dynamic>? previousTopRoute,
  ) => onChange(topRoute.settings.name);
}

// Keep one bar mounted so an interrupted transition reverses from its current height.
class _SectionBar extends StatelessWidget {
  const _SectionBar({
    super.key,
    required this.selected,
    required this.compact,
    required this.onSelected,
    required this.destinations,
  });
  final int selected;
  final bool compact;
  final ValueChanged<int> onSelected;
  final List<NavigationDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainer,
      child: SafeArea(
        top: false,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: compact ? 0 : 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 240),
          curve: Curves.easeInOutCubic,
          builder: (context, expanded, _) => Row(
            children: [
              for (var i = 0; i < destinations.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: selected == i,
                    child: InkWell(
                      splashFactory: NoSplash.splashFactory,
                      highlightColor: Colors.transparent,
                      hoverColor: Colors.transparent,
                      onTap: () => onSelected(i),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: kMinInteractiveDimension + 32 * expanded,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ClipRect(
                              child: Align(
                                heightFactor: expanded,
                                child: Opacity(
                                  opacity: expanded,
                                  child: Container(
                                    width: 64,
                                    height: 32,
                                    alignment: Alignment.center,
                                    child: IconTheme(
                                      data: IconThemeData(
                                        color: selected == i
                                            ? colors.primary
                                            : colors.onSurfaceVariant,
                                      ),
                                      child: selected == i
                                          ? destinations[i].selectedIcon ??
                                                destinations[i].icon
                                          : destinations[i].icon,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: 3 * expanded),
                            Text(
                              destinations[i].label,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: selected == i
                                        ? colors.primary
                                        : colors.onSurfaceVariant,
                                  ),
                            ),
                            SizedBox(height: 3 * (1 - expanded)),
                            Container(
                              width: 28 * (1 - expanded),
                              height: 2 * (1 - expanded),
                              color: selected == i
                                  ? colors.primary
                                  : Colors.transparent,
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
      ),
    );
  }
}
