import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../state/providers.dart';
import 'builder/builder_screen.dart';
import 'builds/my_builds_screen.dart';
import 'catalog/catalog_screen.dart';
import 'marketplace/marketplace_screen.dart';

/// Glavni okvir aplikacije sa BottomNavigationBar-om (4 ekrana).
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  static const _screens = [
    BuilderScreen(),
    CatalogScreen(),
    MyBuildsScreen(),
    MarketplaceScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(navIndexProvider);
    final partCount = ref.watch(currentBuildProvider.select((s) => s.parts.length));

    return Scaffold(
      body: IndexedStack(index: index, children: _screens),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
        child: BottomNavigationBar(
          currentIndex: index,
          onTap: (i) => ref.read(navIndexProvider.notifier).state = i,
          type: BottomNavigationBarType.fixed,
          backgroundColor: AppColors.background,
          selectedItemColor: AppColors.accentLight,
          unselectedItemColor: AppColors.textMuted,
          selectedLabelStyle: AppText.body(11, weight: FontWeight.w600),
          unselectedLabelStyle: AppText.body(11),
          elevation: 0,
          items: [
            BottomNavigationBarItem(
              icon: Badge(
                isLabelVisible: partCount > 0,
                backgroundColor: AppColors.accent,
                label: Text('$partCount'),
                child: const Icon(Icons.build_outlined),
              ),
              activeIcon: const Icon(Icons.build),
              label: 'Builder',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.grid_view_outlined),
              activeIcon: Icon(Icons.grid_view_rounded),
              label: 'Katalog',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.bookmarks_outlined),
              activeIcon: Icon(Icons.bookmarks),
              label: 'My Builds',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.storefront_outlined),
              activeIcon: Icon(Icons.storefront),
              label: 'Oglasi',
            ),
          ],
        ),
      ),
    );
  }
}
