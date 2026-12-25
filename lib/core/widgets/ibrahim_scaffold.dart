import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../constants/app_strings.dart';

final currentTabProvider = StateProvider<int>((ref) => 0);

class IbrahimScaffold extends ConsumerStatefulWidget {
  final Widget child;
  const IbrahimScaffold({super.key, required this.child});

  @override
  ConsumerState<IbrahimScaffold> createState() => _IbrahimScaffoldState();
}

class _IbrahimScaffoldState extends ConsumerState<IbrahimScaffold> {
  DateTime? _lastBackPress;

  void _onTabTapped(int index) {
    ref.read(currentTabProvider.notifier).state = index;
    switch (index) {
      case 0: context.go('/'); break;
      case 1: context.go('/quran'); break;
      case 2: context.go('/books'); break;
      case 3: context.push('/surah-audio'); break;
      case 4: context.go('/explore'); break;
      case 5: context.go('/profile'); break;
    }
  }

  void _handleBackPress() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    final currentTab = ref.read(currentTabProvider);
    if (currentTab != 0) {
      ref.read(currentTabProvider.notifier).state = 0;
      context.go('/');
      return;
    }
    final now = DateTime.now();
    if (_lastBackPress == null ||
        now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
      _lastBackPress = now;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'اضغط مرة أخرى للخروج من التطبيق',
            textDirection: TextDirection.rtl,
          ),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackPress();
      },
      child: Scaffold(
        body: widget.child,
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: ref.watch(currentTabProvider),
          onTap: _onTabTapped,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: AppStrings.home_ar,
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.menu_book_outlined),
              activeIcon: Icon(Icons.menu_book),
              label: AppStrings.quran_ar,
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.library_books_outlined),
              activeIcon: Icon(Icons.library_books),
              label: AppStrings.books_ar,
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.headphones_rounded),
              activeIcon: Icon(Icons.headphones_rounded),
              label: 'الاستماع',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.explore_outlined),
              activeIcon: Icon(Icons.explore),
              label: AppStrings.explore_ar,
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: AppStrings.profile_ar,
            ),
          ],
        ),
      ),
    );
  }
}
