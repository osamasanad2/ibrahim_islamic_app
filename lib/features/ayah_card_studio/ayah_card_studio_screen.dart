import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:mushaf_text/mushaf_text.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:ibrahim/core/constants/app_colors.dart';

class _CardTheme {
  const _CardTheme({
    required this.name,
    required this.gradientColors,
    required this.textColor,
    required this.accentColor,
    required this.borderColor,
    required this.watermarkColor,
    required this.swatchColor,
  });

  final String name;
  final List<Color> gradientColors;
  final Color textColor;
  final Color accentColor;
  final Color borderColor;
  final Color watermarkColor;
  final Color swatchColor;
}

const List<_CardTheme> _cardThemes = [
  _CardTheme(
    name: 'ذهبي ملكي',
    gradientColors: [Color(0xFF1F190D), Color(0xFF332610), Color(0xFF1A140A)],
    textColor: Color(0xFFFFF8E7),
    accentColor: Color(0xFFE8C97A),
    borderColor: Color(0x99C9A84C),
    watermarkColor: Color(0x99E8C97A),
    swatchColor: Color(0xFFC9A84C),
  ),
  _CardTheme(
    name: 'أخضر زمردي',
    gradientColors: [Color(0xFF0A2E22), Color(0xFF134E3A), Color(0xFF09241B)],
    textColor: Color(0xFFF3FBF7),
    accentColor: Color(0xFFD9C077),
    borderColor: Color(0x88D9C077),
    watermarkColor: Color(0x99A7E0C8),
    swatchColor: Color(0xFF134E3A),
  ),
  _CardTheme(
    name: 'كحلي ليلي',
    gradientColors: [AppColors.navy, AppColors.navyLight, Color(0xFF0B142B)],
    textColor: AppColors.textOnDark,
    accentColor: AppColors.goldLight,
    borderColor: Color(0x88C9A84C),
    watermarkColor: Color(0x99C9A84C),
    swatchColor: AppColors.navy,
  ),
  _CardTheme(
    name: 'ورقي عتيق',
    gradientColors: [Color(0xFFF7EEDB), Color(0xFFEFE1C4), Color(0xFFE8D5B0)],
    textColor: Color(0xFF2D2114),
    accentColor: Color(0xFF8C622B),
    borderColor: Color(0x998C622B),
    watermarkColor: Color(0x996B4B22),
    swatchColor: Color(0xFFE8D5B0),
  ),
  _CardTheme(
    name: 'غروب دافئ',
    gradientColors: [Color(0xFF3D1426), Color(0xFF7A2834), Color(0xFFB55233)],
    textColor: Color(0xFFFFF6EE),
    accentColor: Color(0xFFFFD399),
    borderColor: Color(0x88FFD399),
    watermarkColor: Color(0xAAFFD399),
    swatchColor: Color(0xFF9C3D34),
  ),
  _CardTheme(
    name: 'أبيض نقي',
    gradientColors: [Color(0xFFFFFFFF), Color(0xFFFAF8F3), Color(0xFFF4F0E6)],
    textColor: Color(0xFF162238),
    accentColor: Color(0xFFB08A33),
    borderColor: Color(0x88C9A84C),
    watermarkColor: Color(0x996B7280),
    swatchColor: Color(0xFFFFFFFF),
  ),
];

class AyahCardStudioScreen extends StatefulWidget {
  const AyahCardStudioScreen({
    super.key,
    this.initialSurahNumber = 1,
    this.initialAyahNumber = 1,
  });

  final int initialSurahNumber;
  final int initialAyahNumber;

  @override
  State<AyahCardStudioScreen> createState() => _AyahCardStudioScreenState();
}

class _AyahCardStudioScreenState extends State<AyahCardStudioScreen> {
  final GlobalKey _cardKey = GlobalKey();
  final Random _random = Random();

  late List<Surah> _surahs;
  late Surah _selectedSurah;
  List<Ayah> _ayahs = const [];
  Ayah? _selectedAyah;

  int _selectedThemeIndex = 0;
  double _fontSize = 24.0;
  bool _isLoadingAyahs = true;
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    _surahs = Quran.surahs;
    _selectedSurah = _surahs.firstWhere(
      (s) => s.number == widget.initialSurahNumber,
      orElse: () => _surahs.first,
    );
    _loadSurahAyahs(
      _selectedSurah.number,
      preferredAyahNumber: widget.initialAyahNumber,
    );
  }

  Future<void> _loadSurahAyahs(
    int surahNumber, {
    int? preferredAyahNumber,
    bool pickRandomAyah = false,
  }) async {
    setState(() => _isLoadingAyahs = true);
    try {
      final ayahs = await Quran.surahAyahs(surahNumber);
      if (!mounted) return;
      Ayah? chosen;
      if (ayahs.isNotEmpty) {
        if (pickRandomAyah) {
          chosen = ayahs[_random.nextInt(ayahs.length)];
        } else if (preferredAyahNumber != null) {
          chosen = ayahs.firstWhere(
            (a) => a.number == preferredAyahNumber,
            orElse: () => ayahs.first,
          );
        } else {
          chosen = ayahs.first;
        }
      }
      setState(() {
        _ayahs = ayahs;
        _selectedAyah = chosen;
        _isLoadingAyahs = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingAyahs = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'تعذر تحميل آيات السورة',
            textDirection: TextDirection.rtl,
          ),
        ),
      );
    }
  }

  Future<void> _pickRandomAyah() async {
    if (_surahs.isEmpty) return;
    final randomSurah = _surahs[_random.nextInt(_surahs.length)];
    setState(() => _selectedSurah = randomSurah);
    await _loadSurahAyahs(randomSurah.number, pickRandomAyah: true);
  }

  Future<void> _shareCardAsImage() async {
    if (_isSharing || _selectedAyah == null) return;
    setState(() => _isSharing = true);

    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('Card preview boundary not ready');
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();

      if (byteData == null) {
        throw StateError('Failed to encode card image');
      }

      final bytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final fileName =
          'ayah_card_${_selectedSurah.number}_${_selectedAyah!.number}_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File('${tempDir.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);

      final shareText =
          '﴿${_selectedAyah!.text}﴾\nسورة ${_selectedSurah.nameArabic} - الآية ${_selectedAyah!.number}\nعبر تطبيق إبراهيم';

      await Share.shareXFiles(
        [XFile(file.path)],
        text: shareText,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تعذر تجهيز البطاقة للمشاركة، حاول مرة أخرى',
              textDirection: TextDirection.rtl,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  String _toArabicDigits(int value) {
    const western = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const eastern = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var result = value.toString();
    for (var i = 0; i < western.length; i++) {
      result = result.replaceAll(western[i], eastern[i]);
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final theme = _cardThemes[_selectedThemeIndex];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.navy,
        appBar: AppBar(
          backgroundColor: AppColors.navy,
          foregroundColor: AppColors.textOnDark,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'استوديو بطاقات الآيات',
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppColors.goldLight,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'آية عشوائية',
              onPressed: _isLoadingAyahs ? null : _pickRandomAyah,
              icon: const Icon(Icons.shuffle_rounded, color: AppColors.gold),
            ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildLivePreviewCard(theme),
                const SizedBox(height: 20),
                _buildAyahPickerSection(),
                const SizedBox(height: 18),
                _buildThemeSelectorSection(),
                const SizedBox(height: 18),
                _buildFontSizeSection(),
                const SizedBox(height: 24),
                _buildShareButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLivePreviewCard(_CardTheme theme) {
    final ayahText = _selectedAyah?.text ?? '';
    final ayahNumber = _selectedAyah?.number ?? 1;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: RepaintBoundary(
          key: _cardKey,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: theme.gradientColors,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: theme.borderColor, width: 1.5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x55000000),
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: theme.borderColor.withValues(alpha: 0.45),
                  width: 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildOrnamentalDivider(theme.accentColor),
                  const SizedBox(height: 20),
                  if (_isLoadingAyahs)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: theme.accentColor,
                        ),
                      ),
                    )
                  else
                    Text(
                      '﴿ $ayahText ﴾',
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: _fontSize,
                        height: 2.0,
                        color: theme.textColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  const SizedBox(height: 20),
                  _buildOrnamentalDivider(theme.accentColor),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: theme.accentColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: theme.accentColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      'سورة ${_selectedSurah.nameArabic}  •  الآية ${_toArabicDigits(ayahNumber)}',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: theme.accentColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        size: 12,
                        color: theme.watermarkColor,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'تطبيق إبراهيم',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 12,
                          letterSpacing: 0.4,
                          color: theme.watermarkColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrnamentalDivider(Color color) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: 0.0),
                  color.withValues(alpha: 0.7),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            '✦  ❖  ✦',
            style: TextStyle(
              color: color,
              fontSize: 12,
              letterSpacing: 2,
            ),
          ),
        ),
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: 0.7),
                  color.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAyahPickerSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.goldMuted),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.menu_book_rounded, color: AppColors.gold, size: 18),
              const SizedBox(width: 8),
              const Text(
                'اختيار الآية',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.goldLight,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _isLoadingAyahs ? null : _pickRandomAyah,
                icon: const Icon(Icons.casino_outlined, size: 18),
                label: const Text(
                  'آية عشوائية',
                  style: TextStyle(fontFamily: 'Amiri', fontSize: 14),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.gold,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  backgroundColor: AppColors.goldMuted,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: InputDecorator(
                  decoration: _dropdownDecoration('السورة'),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: _selectedSurah.number,
                      isExpanded: true,
                      isDense: true,
                      dropdownColor: AppColors.navyLight,
                      style: const TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 15,
                        color: AppColors.textOnDark,
                      ),
                      items: _surahs.map((surah) {
                        return DropdownMenuItem<int>(
                          value: surah.number,
                          child: Text(
                            '${_toArabicDigits(surah.number)}. ${surah.nameArabic}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        final surah = _surahs.firstWhere(
                          (s) => s.number == value,
                        );
                        setState(() => _selectedSurah = surah);
                        _loadSurahAyahs(surah.number);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: InputDecorator(
                  decoration: _dropdownDecoration('الآية'),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: _selectedAyah?.number,
                      isExpanded: true,
                      isDense: true,
                      dropdownColor: AppColors.navyLight,
                      style: const TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 15,
                        color: AppColors.textOnDark,
                      ),
                      items: _ayahs.map((ayah) {
                        return DropdownMenuItem<int>(
                          value: ayah.number,
                          child: Text(
                            'آية ${_toArabicDigits(ayah.number)}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: _isLoadingAyahs
                          ? null
                          : (value) {
                              if (value == null) return;
                              final ayah = _ayahs.firstWhere(
                                (a) => a.number == value,
                              );
                              setState(() => _selectedAyah = ayah);
                            },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  InputDecoration _dropdownDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(
        fontFamily: 'Amiri',
        color: AppColors.gold,
        fontSize: 14,
      ),
      filled: true,
      fillColor: AppColors.navy,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.goldMuted),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.gold),
      ),
    );
  }

  Widget _buildThemeSelectorSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.goldMuted),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.palette_outlined, color: AppColors.gold, size: 18),
              SizedBox(width: 8),
              Text(
                'تصميم البطاقة',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.goldLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _cardThemes.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final item = _cardThemes[index];
                final isSelected = index == _selectedThemeIndex;
                return ChoiceChip(
                  selected: isSelected,
                  onSelected: (_) => setState(() => _selectedThemeIndex = index),
                  backgroundColor: AppColors.navy,
                  selectedColor: AppColors.gold.withValues(alpha: 0.22),
                  side: BorderSide(
                    color: isSelected ? AppColors.gold : AppColors.goldMuted,
                    width: isSelected ? 1.5 : 1,
                  ),
                  avatar: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: item.swatchColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.goldLight.withValues(alpha: 0.8),
                        width: 1,
                      ),
                    ),
                  ),
                  label: Text(
                    item.name,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 14,
                      color: isSelected
                          ? AppColors.goldLight
                          : AppColors.textOnDark,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFontSizeSection() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.goldMuted),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.format_size_rounded,
                  color: AppColors.gold, size: 18),
              const SizedBox(width: 8),
              const Text(
                'حجم الخط',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.goldLight,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.goldMuted,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _toArabicDigits(_fontSize.round()),
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.goldLight,
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppColors.gold,
              inactiveTrackColor: AppColors.goldMuted,
              thumbColor: AppColors.goldLight,
              overlayColor: AppColors.gold.withValues(alpha: 0.2),
            ),
            child: Slider(
              min: 18,
              max: 32,
              divisions: 14,
              value: _fontSize,
              onChanged: (value) => setState(() => _fontSize = value),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShareButton() {
    return SizedBox(
      height: 54,
      child: ElevatedButton.icon(
        onPressed: (_isSharing || _isLoadingAyahs || _selectedAyah == null)
            ? null
            : _shareCardAsImage,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.navy,
          disabledBackgroundColor: AppColors.goldMuted,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 4,
        ),
        icon: _isSharing
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppColors.navy,
                ),
              )
            : const Icon(Icons.share_rounded),
        label: Text(
          _isSharing ? 'جاري تجهيز البطاقة...' : 'مشاركة البطاقة كصورة',
          style: const TextStyle(
            fontFamily: 'Amiri',
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
