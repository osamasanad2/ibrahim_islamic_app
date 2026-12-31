import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../azkar/data/azkar_audio_service.dart';
import '../data/comprehensive_duas.dart';

/// تبويبة أدعية مرتبة بأقسام، بنفس هوية شاشة الأذكار:
/// بطاقة كحلية، نص ذهبي، زر تشغيل (نطق)، مصدر، وعداد تكرار.
class DuaCollectionTab extends ConsumerStatefulWidget {
  final List<DuaEntry> entries;
  final String intro;

  const DuaCollectionTab({
    super.key,
    required this.entries,
    required this.intro,
  });

  @override
  ConsumerState<DuaCollectionTab> createState() => _DuaCollectionTabState();
}

class _DuaCollectionTabState extends ConsumerState<DuaCollectionTab> {
  String _selectedSection = 'الكل';
  String _query = '';

  List<String> get _sections {
    final seen = <String>{};
    return [
      'الكل',
      for (final e in widget.entries)
        if (seen.add(e.section)) e.section,
    ];
  }

  List<DuaEntry> get _filtered => widget.entries.where((e) {
        if (_selectedSection != 'الكل' && e.section != _selectedSection) {
          return false;
        }
        if (_query.trim().isEmpty) return true;
        final q = _query.trim();
        return e.text.contains(q) ||
            e.section.contains(q) ||
            e.source.contains(q);
      }).toList();

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            widget.intro,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              color: AppColors.textOnDarkMuted,
              fontFamily: 'Amiri',
              fontSize: 14,
              height: 1.7,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            textDirection: TextDirection.rtl,
            onChanged: (v) => setState(() => _query = v),
            style: const TextStyle(
              color: AppColors.textOnDark,
              fontFamily: 'Amiri',
              fontSize: 15,
            ),
            decoration: InputDecoration(
              hintText: 'ابحث في الأدعية أو المصدر…',
              hintStyle: const TextStyle(
                color: AppColors.textOnDarkMuted,
                fontFamily: 'Amiri',
                fontSize: 14,
              ),
              prefixIcon: Icon(Icons.search_rounded, color: AppColors.gold),
              filled: true,
              fillColor: AppColors.navyLight,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.goldMuted),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.goldMuted),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: AppColors.gold),
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            itemCount: _sections.length,
            itemBuilder: (context, index) {
              final section = _sections[index];
              final selected = section == _selectedSection;
              return GestureDetector(
                onTap: () {
                  setState(() => _selectedSection = section);
                  ref.read(azkarAudioServiceProvider).stop();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(left: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.gold : AppColors.navyLight,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: selected ? AppColors.gold : AppColors.goldMuted),
                  ),
                  child: Text(
                    section,
                    style: TextStyle(
                      color: selected ? AppColors.navy : AppColors.textOnDark,
                      fontFamily: 'Amiri',
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                '${filtered.length} دعاء',
                style: TextStyle(
                    color: AppColors.goldLight,
                    fontFamily: 'Inter',
                    fontSize: 12),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text(
                    'لا توجد أدعية مطابقة',
                    style: TextStyle(
                      color: AppColors.textOnDarkMuted,
                      fontFamily: 'Amiri',
                      fontSize: 16,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(
                      left: 16, right: 16, top: 12, bottom: 80),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final entry = filtered[index];
                    final showHeader = index == 0 ||
                        filtered[index - 1].section != entry.section;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showHeader)
                          Padding(
                            padding: const EdgeInsets.only(top: 8, bottom: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Divider(
                                      color: AppColors.goldMuted, height: 1),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  child: Text(
                                    entry.section,
                                    style: TextStyle(
                                      color: AppColors.gold,
                                      fontFamily: 'Amiri',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Divider(
                                      color: AppColors.goldMuted, height: 1),
                                ),
                              ],
                            ),
                          ),
                        _DuaEntryCard(entry: entry),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _DuaEntryCard extends ConsumerStatefulWidget {
  final DuaEntry entry;
  const _DuaEntryCard({required this.entry});

  @override
  ConsumerState<_DuaEntryCard> createState() => _DuaEntryCardState();
}

class _DuaEntryCardState extends ConsumerState<_DuaEntryCard> {
  late int _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = widget.entry.count;
  }

  @override
  void didUpdateWidget(_DuaEntryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entry != widget.entry) {
      _remaining = widget.entry.count;
    }
  }

  void _tap() {
    if (_remaining > 0) setState(() => _remaining--);
  }

  @override
  Widget build(BuildContext context) {
    final done = _remaining == 0;

    return GestureDetector(
      onTap: _tap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        margin: const EdgeInsets.only(bottom: AppDimensions.md),
        padding: const EdgeInsets.all(AppDimensions.lg),
        decoration: BoxDecoration(
          color: done
              ? AppColors.success.withValues(alpha: 0.1)
              : AppColors.navyLight,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          border: Border.all(
            color: done
                ? AppColors.success.withValues(alpha: 0.5)
                : AppColors.goldMuted,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    widget.entry.text,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      color: done ? AppColors.textOnDarkMuted : AppColors.gold,
                      fontFamily: 'Amiri',
                      fontSize: 20,
                      height: 2.0,
                    ),
                  ),
                ),
                const SizedBox(width: AppDimensions.sm),
                GestureDetector(
                  onTap: () {
                    final service = ref.read(azkarAudioServiceProvider);
                    service.setQueue([widget.entry.text]);
                    service.playAt(0);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.goldMuted.withValues(alpha: 0.2),
                      borderRadius:
                          BorderRadius.circular(AppDimensions.radiusMd),
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: AppColors.gold,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    widget.entry.source,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      color: AppColors.textOnDarkMuted,
                      fontFamily: 'Amiri',
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: AppDimensions.sm),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: done ? AppColors.success : AppColors.goldMuted,
                    borderRadius:
                        BorderRadius.circular(AppDimensions.radiusFull),
                  ),
                  child: Text(
                    done ? '✓' : '$_remaining/${widget.entry.count}',
                    style: TextStyle(
                      color: done ? AppColors.white : AppColors.gold,
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
