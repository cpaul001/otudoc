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

  Widget bar(int index) => NavigationBar(
    selectedIndex: index,
    onDestinationSelected: select,
    destinations: const [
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
    ],
  );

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
              builder: (_) => CoursesScreen(
                userEmail: widget.userEmail,
                userDisplayName: widget.userDisplayName,
                bottomBar: bar(0),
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
