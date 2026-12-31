import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../generated/app_localizations.dart';

final currentTabProvider = StateProvider<int>((ref) => 0);

class IbrahimScaffold extends ConsumerStatefulWidget {
  final Widget child;
  const IbrahimScaffold({super.key, required this.child});

  @override
  ConsumerState<IbrahimScaffold> createState() => _IbrahimScaffoldState();
}

class _IbrahimScaffoldState extends ConsumerState<IbrahimScaffold> {
  DateTime? _lastBackPress;

  List<_NavTabItem> _tabs(BuildContext context) { final l = AppLocalizations.of(context)!; return [
    _NavTabItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: l.navHome,
    ),
    _NavTabItem(
      icon: Icons.menu_book_outlined,
      activeIcon: Icons.menu_book_rounded,
      label: l.navQuran,
    ),
    _NavTabItem(
      icon: Icons.library_books_outlined,
      activeIcon: Icons.library_books_rounded,
      label: l.navBooks,
    ),
    _NavTabItem(
      icon: Icons.headphones_outlined,
      activeIcon: Icons.headphones_rounded,
      label: l.navListen,
    ),
    _NavTabItem(
      icon: Icons.explore_outlined,
      activeIcon: Icons.explore_rounded,
      label: l.navExplore,
    ),
    _NavTabItem(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: l.navProfile,
    ),
  ]; }

  void _onTabTapped(int index) {
    ref.read(currentTabProvider.notifier).state = index;
    switch (index) {
      case 0:
        context.go('/');
        break;
      case 1:
        context.go('/quran');
        break;
      case 2:
        context.go('/books');
        break;
      case 3:
        context.go('/surah-audio');
        break;
      case 4:
        context.go('/explore');
        break;
      case 5:
        context.go('/profile');
        break;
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
    final currentIndex = ref.watch(currentTabProvider);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackPress();
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        extendBody: false,
        body: widget.child,
        bottomNavigationBar: _GlassyWaveNavBar(
          tabs: _tabs(context),
          currentIndex: currentIndex,
          onTap: _onTabTapped,
        ),
      ),
    );
  }
}

class _NavTabItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavTabItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

class _GlassyWaveNavBar extends StatelessWidget {
  final List<_NavTabItem> tabs;
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _GlassyWaveNavBar({
    required this.tabs,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final glowColor = theme.colorScheme.primary;
    final surfaceColor = isDark
        ? theme.cardColor.withValues(alpha: 0.78)
        : Colors.white.withValues(alpha: 0.85);
    final unselectedColor = isDark
        ? Colors.white.withValues(alpha: 0.62)
        : Colors.black.withValues(alpha: 0.55);
    final selectedColor = isDark ? Colors.white : theme.colorScheme.primary;

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final targetVisualIndex = isRtl
        ? (tabs.length - 1 - currentIndex).toDouble()
        : currentIndex.toDouble();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              height: 66,
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(
                  color: isDark
                      ? glowColor.withValues(alpha: 0.55)
                      : glowColor.withValues(alpha: 0.35),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: glowColor.withValues(alpha: isDark ? 0.26 : 0.14),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.40 : 0.10),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: targetVisualIndex),
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                builder: (context, animatedIndex, child) {
                  return CustomPaint(
                    painter: _NeonWaveNavPainter(
                      activeVisualIndex: animatedIndex,
                      itemCount: tabs.length,
                      glowColor: glowColor,
                    ),
                    child: child,
                  );
                },
                child: Row(
                  children: List.generate(tabs.length, (i) {
                    final tab = tabs[i];
                    final selected = i == currentIndex;
                    return Expanded(
                      child: InkWell(
                        onTap: () => onTap(i),
                        splashColor: glowColor.withValues(alpha: 0.18),
                        highlightColor: Colors.transparent,
                        borderRadius: BorderRadius.circular(28),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedScale(
                              scale: selected ? 1.14 : 1.0,
                              duration: const Duration(milliseconds: 220),
                              child: Icon(
                                selected ? tab.activeIcon : tab.icon,
                                size: 22,
                                color: selected ? selectedColor : unselectedColor,
                                shadows: selected
                                    ? [
                                        Shadow(
                                          color: glowColor.withValues(alpha: 0.85),
                                          blurRadius: 12,
                                        ),
                                      ]
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              tab.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 11,
                                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                                color: selected ? selectedColor : unselectedColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the Glassy Nav #1 glowing bottom neon line that arches smoothly up
/// behind the active tab in the current theme's primary color.
class _NeonWaveNavPainter extends CustomPainter {
  final double activeVisualIndex;
  final int itemCount;
  final Color glowColor;

  const _NeonWaveNavPainter({
    required this.activeVisualIndex,
    required this.itemCount,
    required this.glowColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (itemCount <= 0) return;
    final slotWidth = size.width / itemCount;
    final cx = (activeVisualIndex + 0.5) * slotWidth;
    final halfWave = (slotWidth * 0.72).clamp(28.0, 56.0);
    final bottomY = size.height - 1.5;
    final peakY = 8.0;

    final path = Path()
      ..moveTo(18, bottomY)
      ..lineTo((cx - halfWave).clamp(18.0, size.width - 18.0), bottomY)
      ..cubicTo(
        cx - halfWave * 0.42,
        bottomY,
        cx - halfWave * 0.36,
        peakY,
        cx,
        peakY,
      )
      ..cubicTo(
        cx + halfWave * 0.36,
        peakY,
        cx + halfWave * 0.42,
        bottomY,
        (cx + halfWave).clamp(18.0, size.width - 18.0),
        bottomY,
      )
      ..lineTo(size.width - 18, bottomY);

    // Soft dome fill under the arch
    final fillPath = Path.from(path)
      ..lineTo(size.width - 18, size.height)
      ..lineTo(18, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment((cx / size.width) * 2 - 1, 0.2),
        radius: 0.42,
        colors: [
          glowColor.withValues(alpha: 0.34),
          glowColor.withValues(alpha: 0.12),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(fillPath, fillPaint);

    // Outer neon bloom
    final bloomPaint = Paint()
      ..color = glowColor.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawPath(path, bloomPaint);

    // Crisp bright neon line
    final linePaint = Paint()
      ..color = Color.lerp(glowColor, Colors.white, 0.35) ?? glowColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _NeonWaveNavPainter oldDelegate) {
    return oldDelegate.activeVisualIndex != activeVisualIndex ||
        oldDelegate.glowColor != glowColor ||
        oldDelegate.itemCount != itemCount;
  }
}
