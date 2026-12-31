import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/storage/local_storage.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingStep> _steps = [
    _OnboardingStep(
      icon: Icons.mosque,
      title: 'مرحباً بك في إبراهيم',
      description: 'مرافقك الروحي اليومي — كل ما تحتاجه لرحلة إيمانية متكاملة في تطبيق واحد.',
    ),
    _OnboardingStep(
      icon: Icons.access_time,
      title: 'مواقيت الصلاة',
      description: 'تتبع أوقات الصلاة بدقة مع إشعارات مخصصة، واتجاه القبلة في أي مكان.',
    ),
    _OnboardingStep(
      icon: Icons.menu_book,
      title: 'القرآن الكريم',
      description: 'اقرأ المصحف كاملاً، استمع للتلاوة، وتابع آياتك مع التفسير والإشارات.',
    ),
    _OnboardingStep(
      icon: Icons.auto_stories,
      title: 'أذكار وأدعية',
      description: 'أذكار الصباح والمساء، أدعية متنوعة تناسب حالتك، وتسبيح ذكي.',
    ),
  ];

  void _onDone() {
    final storage = LocalStorage();
    storage.saveBool('onboarding_done', true);
    context.go('/');
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              theme.scaffoldBackgroundColor,
              Color.alphaBlend(
                  primary.withValues(alpha: 0.10), theme.scaffoldBackgroundColor),
              theme.scaffoldBackgroundColor,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemCount: _steps.length,
                itemBuilder: (context, i) {
                  final step = _steps[i];
                  return Padding(
                    padding: const EdgeInsets.all(AppDimensions.xxl),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 132, height: 132,
                              decoration: BoxDecoration(
                                color: theme.cardColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: primary.withValues(alpha: 0.55),
                                    width: 1.6),
                              ),
                              child: Icon(step.icon, color: primary, size: 58),
                            ),
                            Positioned(
                              top: 2,
                              right: 6,
                              child: Icon(Icons.nightlight_round,
                                  color: primary.withValues(alpha: 0.85),
                                  size: 22),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppDimensions.xxl),
                        Text(step.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 28, fontWeight: FontWeight.w700)),
                        const SizedBox(height: AppDimensions.lg),
                        Text(step.description,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.75), fontFamily: 'Amiri', fontSize: 18, height: 1.8)),
                      ],
                    ),
                  );
                },
              ),
            ),
            // Progress dots
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_steps.length, (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: _currentPage == i ? 24 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _currentPage == i ? primary : primary.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(4),
                ),
              )),
            ),
            const SizedBox(height: AppDimensions.xl),
            // Buttons
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.xxl),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _onDone,
                    child: Text('تخطي', style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.7), fontFamily: 'Amiri', fontSize: 16)),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      if (_currentPage == _steps.length - 1) {
                        _onDone();
                      } else {
                        _pageController.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: theme.colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.xl, vertical: AppDimensions.md),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusFull)),
                    ),
                    child: Text(
                      _currentPage == _steps.length - 1 ? 'ابدأ الرحلة' : 'التالي',
                      style: const TextStyle(fontFamily: 'Amiri', fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.xl),
          ],
        ),
        ),
      ),
    );
  }
}

class _OnboardingStep {
  final IconData icon;
  final String title;
  final String description;
  const _OnboardingStep({required this.icon, required this.title, required this.description});
}
