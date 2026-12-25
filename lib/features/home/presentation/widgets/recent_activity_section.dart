import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/constants/explore_services.dart';
import '../../../../core/services/recent_activity_service.dart';

class RecentActivitySection extends StatelessWidget {
  const RecentActivitySection({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.6);

    return ValueListenableBuilder(
      valueListenable: Hive.box('settings').listenable(keys: ['recent_activities']),
      builder: (context, Box box, _) {
        final activities = RecentActivityService().getActivities();
        if (activities.isEmpty) return const SizedBox.shrink();

        final displayList = activities.take(5).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'مؤخراً',
                  style: TextStyle(
                    color: onSurface,
                    fontFamily: 'Amiri',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => box.delete('recent_activities'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'مسح',
                    style: TextStyle(
                      color: muted,
                      fontFamily: 'Amiri',
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.sm),
            ...displayList.map((a) => _ActivityItem(activity: a)),
          ],
        );
      },
    );
  }
}

class _ActivityItem extends StatelessWidget {
  final RecentActivity activity;
  const _ActivityItem({required this.activity});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final onSurface = theme.colorScheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.65);

    final matched = kAllExploreServices.where((s) => s.route == activity.route).firstOrNull;
    final iconData = matched?.icon ?? Icons.history_rounded;
    final iconColor = matched?.color ?? primary;

    return GestureDetector(
      onTap: () {
        if (activity.extra != null && activity.extra!.isNotEmpty) {
          context.push(activity.route, extra: activity.extra);
        } else {
          context.push(activity.route);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: primary.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: iconColor.withValues(alpha: 0.4)),
              ),
              child: Icon(iconData, color: iconColor, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activity.title,
                    style: TextStyle(
                      color: onSurface,
                      fontFamily: 'Amiri',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (activity.subtitle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        activity.subtitle,
                        style: TextStyle(
                          color: muted,
                          fontFamily: 'Inter',
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_back_ios_new,
              color: muted,
              size: 14,
            ),
          ],
        ),
      ),
    );
  }
}
