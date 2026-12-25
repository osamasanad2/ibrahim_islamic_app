import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/constants/explore_services.dart';
import '../../../core/services/recent_activity_service.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _selectedFilter = 0;

  final List<String> _filters = ['الكل', 'الأذكار', 'الأدعية', 'الأحاديث', 'العبادات', 'الكتب', 'التفسير', 'السيرة'];

  List<ExploreServiceItem> get _filtered {
    final filter = _filters[_selectedFilter];
    List<ExploreServiceItem> result = filter == 'الكل'
        ? kAllExploreServices
        : kAllExploreServices.where((i) => i.category == filter).toList();
    final q = _searchCtrl.text;
    if (q.isNotEmpty) {
      result = result.where((i) => i.name.contains(q) || i.detail.contains(q)).toList();
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final onPrimary = theme.colorScheme.onPrimary;
    final primaryMuted = primary.withValues(alpha: 0.3);
    final cardBg = theme.cardColor;
    final onSurface = theme.colorScheme.onSurface;
    final mutedText = onSurface.withValues(alpha: 0.65);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('استكشف'),
        elevation: 0,
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
              child: Column(
                children: [
                  // Search
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    textDirection: TextDirection.rtl,
                    style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 16),
                    decoration: InputDecoration(
                      hintText: 'ابحث في المكتبة...',
                      hintStyle: TextStyle(color: mutedText, fontFamily: 'Amiri', fontSize: 16),
                      prefixIcon: Icon(Icons.search, color: primary),
                      filled: true,
                      fillColor: cardBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                        borderSide: BorderSide(color: primaryMuted),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimensions.md),
                  // Filter chips
                  SizedBox(
                    height: 40,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _filters.length,
                      itemBuilder: (context, i) {
                        final selected = i == _selectedFilter;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedFilter = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.only(left: AppDimensions.sm),
                            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: AppDimensions.sm),
                            decoration: BoxDecoration(
                              color: selected ? primary : cardBg,
                              borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                              border: Border.all(color: selected ? primary : primaryMuted),
                            ),
                            child: Text(
                              _filters[i],
                              style: TextStyle(
                                color: selected ? onPrimary : onSurface,
                                fontFamily: 'Inter',
                                fontSize: 13,
                                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppDimensions.lg),
                  // AI Featured card
                  _FeaturedAICard(),
                  const SizedBox(height: AppDimensions.lg),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 1.3,
                crossAxisSpacing: AppDimensions.md,
                mainAxisSpacing: AppDimensions.md,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final item = _filtered[index];
                  return _ExploreCard(item: item);
                },
                childCount: _filtered.length,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: AppDimensions.xxl)),
        ],
      ),
    );
  }
}

class _FeaturedAICard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final cardBg = theme.cardColor;
    final mutedText = theme.colorScheme.onSurface.withValues(alpha: 0.65);

    return GestureDetector(
      onTap: () => context.push('/ai-assistant'),
      child: Container(
        padding: const EdgeInsets.all(AppDimensions.xl),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              cardBg,
              Color.lerp(cardBg, primary, 0.14) ?? cardBg,
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(AppDimensions.radiusXl),
          border: Border.all(color: primary, width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.16),
                shape: BoxShape.circle,
                border: Border.all(color: primary, width: 2),
              ),
              child: Icon(Icons.mosque, color: primary, size: 28),
            ),
            const SizedBox(width: AppDimensions.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'إبراهيم AI',
                    style: TextStyle(
                      color: primary,
                      fontFamily: 'Amiri',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'مساعدك الإسلامي الذكي — اسألني أي شيء',
                    style: TextStyle(
                      color: mutedText,
                      fontFamily: 'Amiri',
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: primary, size: 16),
          ],
        ),
      ),
    );
  }
}

class _ExploreCard extends StatelessWidget {
  final ExploreServiceItem item;
  const _ExploreCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final cardBg = theme.cardColor;
    final onSurface = theme.colorScheme.onSurface;
    final mutedText = onSurface.withValues(alpha: 0.65);

    return GestureDetector(
      onTap: () {
        recordActivity(
          id: 'explore-${item.id}',
          title: item.name,
          subtitle: item.detail,
          route: item.route,
          icon: '',
        );
        context.push(item.route);
      },
      child: Container(
        padding: const EdgeInsets.all(AppDimensions.md),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          border: Border.all(color: primary.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    item.color.withValues(alpha: 0.22),
                    item.color.withValues(alpha: 0.08),
                  ],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: item.color.withValues(alpha: 0.45),
                  width: 1.2,
                ),
              ),
              child: Icon(item.icon, color: item.color, size: 22),
            ),
            const SizedBox(height: AppDimensions.sm),
            Text(
              item.name,
              style: TextStyle(
                color: onSurface,
                fontFamily: 'Amiri',
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 2,
            ),
            Text(
              item.detail,
              style: TextStyle(
                color: mutedText,
                fontFamily: 'Inter',
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
