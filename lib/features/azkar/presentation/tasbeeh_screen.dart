import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/services/recent_activity_service.dart';
import '../../../core/storage/local_storage.dart';

class TasbeehScreen extends StatefulWidget {
  const TasbeehScreen({super.key});

  @override
  State<TasbeehScreen> createState() => _TasbeehScreenState();
}

class _TasbeehScreenState extends State<TasbeehScreen>
    with SingleTickerProviderStateMixin {
  static const int _maxCount = 30000;
  static const List<int> _targetPresets = [33, 99, 100, 1000, 10000, 30000];

  static const List<String> _dhikrList = [
    'سبحان الله',
    'الحمد لله',
    'الله أكبر',
    'لا إله إلا الله',
    'استغفر الله',
    'اللهم صل على محمد',
    'لا حول ولا قوة إلا بالله',
    'حسبي الله ونعم الوكيل',
    'سبحان الله وبحمده',
  ];

  final LocalStorage _storage = LocalStorage();
  late final List<int> _counts;
  int _selectedIndex = 0;
  int _target = _maxCount;
  bool _soundEnabled = true;

  late AnimationController _scaleController;
  late Animation<double> _scaleAnim;

  int get _count => _counts[_selectedIndex];

  @override
  void initState() {
    super.initState();
    recordActivity(
      id: 'tasbeeh',
      title: 'المسبحة',
      subtitle: 'تسبيح',
      route: '/tasbeeh',
      icon: '📿',
    );

    _counts = List<int>.generate(_dhikrList.length, (i) {
      final raw = _storage.getString('tasbeeh_count_$i', defaultValue: '0');
      final parsed = int.tryParse(raw) ?? 0;
      return parsed.clamp(0, _maxCount);
    });

    final savedIdx =
        int.tryParse(_storage.getString('tasbeeh_selected_idx', defaultValue: '0')) ?? 0;
    _selectedIndex = savedIdx.clamp(0, _dhikrList.length - 1);

    final savedTarget =
        int.tryParse(_storage.getString('tasbeeh_target', defaultValue: '$_maxCount')) ??
            _maxCount;
    _target = _targetPresets.contains(savedTarget) ? savedTarget : _maxCount;

    _soundEnabled = _storage.getBool('tasbeeh_sound_enabled', defaultValue: true);

    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 90),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.94).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  bool _isMilestone(int count) {
    if (count == 33 || count == 66 || count == 99) return true;
    if (count >= 1000 && count % 1000 == 0 && count <= _maxCount) return true;
    return false;
  }

  int _nextMilestone(int count) {
    if (count < 33) return 33;
    if (count < 66) return 66;
    if (count < 99) return 99;
    if (count < 1000) return 1000;
    if (count < _maxCount) return ((count ~/ 1000) + 1) * 1000;
    return _maxCount;
  }

  int _previousMilestone(int count) {
    if (count < 33) return 0;
    if (count < 66) return 33;
    if (count < 99) return 66;
    if (count < 1000) return 99;
    if (count < _maxCount) return (count ~/ 1000) * 1000;
    return 29000;
  }

  String _formatNumber(int value) {
    final str = value.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final posFromEnd = str.length - i;
      buffer.write(str[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) {
        buffer.write(',');
      }
    }
    return buffer.toString();
  }

  void _increment() {
    if (_count >= _maxCount) {
      if (_soundEnabled) {
        HapticFeedback.heavyImpact();
      }
      _showMilestoneBanner(_maxCount, reachedMax: true);
      return;
    }

    _scaleController.forward().then((_) {
      if (mounted) _scaleController.reverse();
    });

    final newCount = _count + 1;
    setState(() {
      _counts[_selectedIndex] = newCount;
    });
    _storage.saveString('tasbeeh_count_$_selectedIndex', '$newCount');

    if (_isMilestone(newCount)) {
      if (_soundEnabled) {
        SystemSound.play(SystemSoundType.alert);
        HapticFeedback.heavyImpact();
      }
      _showMilestoneBanner(newCount, reachedMax: newCount == _maxCount);
    } else if (_soundEnabled) {
      HapticFeedback.lightImpact();
    }
  }

  void _showMilestoneBanner(int milestone, {bool reachedMax = false}) {
    if (!mounted) return;
    final colorScheme = Theme.of(context).colorScheme;
    final formatted = _formatNumber(milestone);
    final message = reachedMax
        ? 'مبارك! أتممت $formatted تسبيحة 🏆'
        : 'ما شاء الله! وصلت إلى $formatted تسبيحة 🎉';

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          margin: const EdgeInsets.symmetric(
            horizontal: AppDimensions.lg,
            vertical: AppDimensions.md,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          ),
          backgroundColor: colorScheme.primary,
          content: Row(
            children: [
              Icon(
                reachedMax ? Icons.emoji_events_rounded : Icons.auto_awesome_rounded,
                color: colorScheme.onPrimary,
              ),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: colorScheme.onPrimary,
                    fontFamily: 'Amiri',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  void _resetCurrent() {
    if (_count == 0) return;
    setState(() {
      _counts[_selectedIndex] = 0;
    });
    _storage.saveString('tasbeeh_count_$_selectedIndex', '0');
    if (_soundEnabled) {
      HapticFeedback.mediumImpact();
    }
  }

  void _selectDhikr(int index) {
    setState(() {
      _selectedIndex = index;
    });
    _storage.saveString('tasbeeh_selected_idx', '$index');
  }

  void _selectTarget(int target) {
    setState(() {
      _target = target;
    });
    _storage.saveString('tasbeeh_target', '$target');
  }

  void _toggleSound() {
    setState(() {
      _soundEnabled = !_soundEnabled;
    });
    _storage.saveBool('tasbeeh_sound_enabled', _soundEnabled);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final nextMilestone = _nextMilestone(_count);
    final prevMilestone = _previousMilestone(_count);
    final milestoneSpan = (nextMilestone - prevMilestone).clamp(1, _maxCount);
    final milestoneProgress = _count >= _maxCount
        ? 1.0
        : ((_count - prevMilestone) / milestoneSpan).clamp(0.0, 1.0);
    final targetProgress = (_count / _target).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('المسبحة الذكية'),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: _soundEnabled ? 'كتم الصوت والاهتزاز' : 'تفعيل الصوت والاهتزاز',
            onPressed: _toggleSound,
            icon: Icon(
              _soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
              color: colorScheme.primary,
            ),
          ),
          IconButton(
            tooltip: 'تصفير العداد',
            onPressed: _resetCurrent,
            icon: Icon(Icons.refresh_rounded, color: colorScheme.primary),
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _increment,
        child: SafeArea(
          child: Column(
            children: [
              // Dhikr selector
              SizedBox(
                height: 52,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
                  itemCount: _dhikrList.length,
                  itemBuilder: (context, i) {
                    final selected = i == _selectedIndex;
                    return GestureDetector(
                      onTap: () => _selectDhikr(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(
                          left: AppDimensions.sm,
                          top: 8,
                          bottom: 8,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppDimensions.md,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? colorScheme.primary
                              : colorScheme.surfaceContainerHighest,
                          borderRadius:
                              BorderRadius.circular(AppDimensions.radiusFull),
                          border: Border.all(
                            color: selected
                                ? colorScheme.primary
                                : colorScheme.outline.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            _dhikrList[i],
                            style: TextStyle(
                              color: selected
                                  ? colorScheme.onPrimary
                                  : colorScheme.onSurface,
                              fontFamily: 'Amiri',
                              fontSize: 14,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // Target presets selector
              SizedBox(
                height: 40,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
                  itemCount: _targetPresets.length,
                  itemBuilder: (context, i) {
                    final preset = _targetPresets[i];
                    final selected = preset == _target;
                    return GestureDetector(
                      onTap: () => _selectTarget(preset),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.only(
                          left: AppDimensions.xs,
                          top: 4,
                          bottom: 4,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: selected
                              ? colorScheme.primary.withValues(alpha: 0.18)
                              : Colors.transparent,
                          borderRadius:
                              BorderRadius.circular(AppDimensions.radiusFull),
                          border: Border.all(
                            color: selected
                                ? colorScheme.primary
                                : colorScheme.outline.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Center(
                          child: Text(
                            _formatNumber(preset),
                            style: TextStyle(
                              color: selected
                                  ? colorScheme.primary
                                  : colorScheme.onSurface.withValues(alpha: 0.7),
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              const Spacer(),

              // Selected Dhikr title
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
                child: Text(
                  _dhikrList[_selectedIndex],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colorScheme.primary,
                    fontFamily: 'Amiri',
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

              const SizedBox(height: AppDimensions.lg),

              // Milestone Progress Ring + Counter
              ScaleTransition(
                scale: _scaleAnim,
                child: SizedBox(
                  width: 240,
                  height: 240,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 230,
                        height: 230,
                        child: CircularProgressIndicator(
                          value: milestoneProgress,
                          strokeWidth: 10,
                          strokeCap: StrokeCap.round,
                          backgroundColor:
                              colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                          valueColor:
                              AlwaysStoppedAnimation<Color>(colorScheme.primary),
                        ),
                      ),
                      Container(
                        width: 196,
                        height: 196,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colorScheme.surface,
                          boxShadow: [
                            BoxShadow(
                              color: colorScheme.primary.withValues(alpha: 0.14),
                              blurRadius: 24,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Text(
                                  _formatNumber(_count),
                                  style: TextStyle(
                                    color: colorScheme.onSurface,
                                    fontFamily: 'Inter',
                                    fontSize: 54,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'الهدف: ${_formatNumber(_target)}',
                              style: TextStyle(
                                color: colorScheme.onSurface.withValues(alpha: 0.65),
                                fontFamily: 'Amiri',
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: AppDimensions.lg),

              // Next milestone pill
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.md,
                  vertical: AppDimensions.xs,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                  border: Border.all(
                    color: colorScheme.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  _count >= _maxCount
                      ? 'تم بلوغ الحد الأقصى: ${_formatNumber(_maxCount)} 🏆'
                      : 'المحطة القادمة: ${_formatNumber(nextMilestone)}',
                  style: TextStyle(
                    color: colorScheme.primary,
                    fontFamily: 'Amiri',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

              const SizedBox(height: AppDimensions.md),

              // Overall target progress bar
              SizedBox(
                width: 220,
                height: 6,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                  child: LinearProgressIndicator(
                    value: targetProgress,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
                    minHeight: 6,
                  ),
                ),
              ),

              const Spacer(),

              // Tap anywhere hint
              Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.xl),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.touch_app_rounded,
                      size: 18,
                      color: colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'اضغط في أي مكان على الشاشة للتسبيح',
                      style: TextStyle(
                        color: colorScheme.onSurface.withValues(alpha: 0.55),
                        fontFamily: 'Amiri',
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
