import 'package:flutter/material.dart';

import '../features/courses/courses_screen.dart';
import '../features/courses/shared_pdf_screen.dart';
import '../features/account/account_screen.dart';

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
  int selected = 0;

  void select(int index) {
    if (index != selected) setState(() => selected = index);
  }

  static const destinations = [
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

  Widget bar(int index) => NavigationBar(
    selectedIndex: index,
    onDestinationSelected: select,
    destinations: destinations,
  );

  Widget courseBar(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (var i = 0; i < destinations.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == 0,
                  button: true,
                  child: InkWell(
                    onTap: () {
                      if (i == 0) {
                        courses.currentState!.popUntil(
                          (route) => route.isFirst,
                        );
                      } else {
                        select(i);
                      }
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: kMinInteractiveDimension,
                      ),
                      child: Center(
                        heightFactor: 1,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                destinations[i].label,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: i == 0
                                          ? colors.primary
                                          : colors.onSurfaceVariant,
                                    ),
                              ),
                              const SizedBox(height: 3),
                              Container(
                                width: 28,
                                height: 2,
                                color: i == 0
                                    ? colors.primary
                                    : Colors.transparent,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: selected == 0,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && selected != 0) select(0);
    },
    child: IndexedStack(
      index: selected,
      children: [
        NavigatorPopHandler<Object?>(
          enabled: selected == 0,
          onPopWithResult: (_) {
            if (selected == 0 && courses.currentState!.canPop()) {
              courses.currentState!.maybePop();
            }
          },
          child: Navigator(
            key: courses,
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (context) => CoursesScreen(
                userEmail: widget.userEmail,
                userDisplayName: widget.userDisplayName,
                bottomBar: bar(0),
                courseBottomBar: courseBar(context),
              ),
            ),
          ),
        ),
        // Read bookmarks again after returning from another tab.
        if (selected == 1)
          SavedResourcesScreen(bottomBar: bar(1))
        else
          const SizedBox.shrink(),
        if (selected == 2)
          AccountScreen(
            userEmail: widget.userEmail,
            userDisplayName: widget.userDisplayName,
            bottomBar: bar(2),
          )
        else
          const SizedBox.shrink(),
      ],
    ),
  );
}
