import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:mushaf_text/mushaf_text.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/storage/local_storage.dart';

class _JournalEntry {
  final String id;
  final int surahNumber;
  final String surahName;
  final int ayahNumber;
  final String title;
  final String note;
  final String createdAtIso;

  const _JournalEntry({
    required this.id,
    required this.surahNumber,
    required this.surahName,
    required this.ayahNumber,
    required this.title,
    required this.note,
    required this.createdAtIso,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'surahNumber': surahNumber,
        'surahName': surahName,
        'ayahNumber': ayahNumber,
        'title': title,
        'note': note,
        'createdAtIso': createdAtIso,
      };

  factory _JournalEntry.fromJson(Map<String, dynamic> json) {
    return _JournalEntry(
      id: (json['id'] ?? '').toString(),
      surahNumber: (json['surahNumber'] as num?)?.toInt() ?? 1,
      surahName: (json['surahName'] ?? 'الفاتحة').toString(),
      ayahNumber: (json['ayahNumber'] as num?)?.toInt() ?? 1,
      title: (json['title'] ?? '').toString(),
      note: (json['note'] ?? '').toString(),
      createdAtIso:
          (json['createdAtIso'] ?? DateTime.now().toIso8601String()).toString(),
    );
  }
}

/// مُفكّرة التدبر والخواطر القرآنية
class QuranJournalScreen extends StatefulWidget {
  const QuranJournalScreen({super.key});

  @override
  State<QuranJournalScreen> createState() => _QuranJournalScreenState();
}

class _QuranJournalScreenState extends State<QuranJournalScreen> {
  static const String _storageKey = 'quran_journal_entries';

  final LocalStorage _storage = LocalStorage();
  final TextEditingController _searchController = TextEditingController();
  List<_JournalEntry> _entries = [];
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _loadEntries() {
    final raw = _storage.getString(_storageKey);
    if (raw.isEmpty) {
      setState(() => _entries = []);
      return;
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final loaded = decoded
          .whereType<Map<String, dynamic>>()
          .map(_JournalEntry.fromJson)
          .toList();
      setState(() => _entries = loaded);
    } catch (_) {
      setState(() => _entries = []);
    }
  }

  Future<void> _saveEntries() async {
    final encoded = jsonEncode(_entries.map((e) => e.toJson()).toList());
    await _storage.saveString(_storageKey, encoded);
  }

  List<_JournalEntry> get _filteredEntries {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _entries;
    return _entries.where((e) {
      return e.surahName.toLowerCase().contains(q) ||
          e.title.toLowerCase().contains(q) ||
          e.note.toLowerCase().contains(q) ||
          e.ayahNumber.toString().contains(q);
    }).toList();
  }

  String _formatDate(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    final y = dt.year.toString();
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y/$m/$d';
  }

  void _shareEntry(_JournalEntry entry) {
    final buffer = StringBuffer();
    buffer.writeln('📖 خاطرة تدبر قرآنية');
    buffer.writeln('سورة ${entry.surahName} — آية ${entry.ayahNumber}');
    if (entry.title.trim().isNotEmpty) {
      buffer.writeln('\n${entry.title.trim()}');
    }
    buffer.writeln('\n${entry.note.trim()}');
    buffer.writeln('\n— من مُفكّرة التدبر في تطبيق إبراهيم');
    Share.share(buffer.toString());
  }

  Future<void> _confirmDelete(_JournalEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('حذف الخاطرة'),
          content: const Text('هل أنت متأكد من حذف هذه الخاطرة التدبرية؟'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      setState(() {
        _entries.removeWhere((e) => e.id == entry.id);
      });
      await _saveEntries();
    }
  }

  Future<void> _openEditor({_JournalEntry? existing}) async {
    final surahs = Quran.surahs;
    Surah selectedSurah = existing != null
        ? surahs.firstWhere(
            (s) => s.number == existing.surahNumber,
            orElse: () => surahs.first,
          )
        : surahs.first;

    final ayahController = TextEditingController(
      text: (existing?.ayahNumber ?? 1).toString(),
    );
    final titleController = TextEditingController(text: existing?.title ?? '');
    final noteController = TextEditingController(text: existing?.note ?? '');
    String? errorText;

    final saved = await showModalBottomSheet<_JournalEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final theme = Theme.of(ctx);
            final colorScheme = theme.colorScheme;
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;

            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        existing == null
                            ? 'إضافة خاطرة تدبر جديدة'
                            : 'تعديل الخاطرة التدبرية',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<Surah>(
                        initialValue: selectedSurah,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'السورة',
                          border: OutlineInputBorder(),
                        ),
                        items: surahs.map((surah) {
                          return DropdownMenuItem<Surah>(
                            value: surah,
                            child: Text(
                              '${surah.number}. سورة ${surah.nameArabic} (${surah.ayahCount} آية)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (surah) {
                          if (surah == null) return;
                          setSheetState(() {
                            selectedSurah = surah;
                            final currentAyah =
                                int.tryParse(ayahController.text.trim()) ?? 1;
                            if (currentAyah > surah.ayahCount ||
                                currentAyah < 1) {
                              ayahController.text = '1';
                            }
                            errorText = null;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: ayahController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'رقم الآية (1 - ${selectedSurah.ayahCount})',
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: titleController,
                        decoration: const InputDecoration(
                          labelText: 'عنوان الخاطرة (اختياري)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: noteController,
                        maxLines: 5,
                        decoration: const InputDecoration(
                          labelText: 'خاطرتك وتدبرك',
                          hintText: 'اكتب ما استوقفتك عنده الآية من معانٍ وفوائد...',
                          border: OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                      ),
                      if (errorText != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          errorText!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () {
                          final ayah = int.tryParse(ayahController.text.trim());
                          if (ayah == null ||
                              ayah < 1 ||
                              ayah > selectedSurah.ayahCount) {
                            setSheetState(() {
                              errorText =
                                  'يرجى إدخال رقم آية صحيح بين 1 و ${selectedSurah.ayahCount}';
                            });
                            return;
                          }
                          final note = noteController.text.trim();
                          if (note.isEmpty) {
                            setSheetState(() {
                              errorText = 'يرجى كتابة نص الخاطرة التدبرية';
                            });
                            return;
                          }

                          final entry = _JournalEntry(
                            id: existing?.id ??
                                DateTime.now().microsecondsSinceEpoch.toString(),
                            surahNumber: selectedSurah.number,
                            surahName: selectedSurah.nameArabic,
                            ayahNumber: ayah,
                            title: titleController.text.trim(),
                            note: note,
                            createdAtIso: existing?.createdAtIso ??
                                DateTime.now().toIso8601String(),
                          );
                          Navigator.of(ctx).pop(entry);
                        },
                        icon: const Icon(Icons.check_rounded),
                        label: Text(existing == null ? 'حفظ الخاطرة' : 'تحديث'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    ayahController.dispose();
    titleController.dispose();
    noteController.dispose();

    if (saved != null) {
      setState(() {
        if (existing == null) {
          _entries.insert(0, saved);
        } else {
          final idx = _entries.indexWhere((e) => e.id == existing.id);
          if (idx >= 0) {
            _entries[idx] = saved;
          }
        }
      });
      await _saveEntries();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final visibleEntries = _filteredEntries;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('مُفكّرة التدبر والخواطر'),
          centerTitle: true,
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openEditor(),
          icon: const Icon(Icons.edit_note_rounded),
          label: const Text('خاطرة جديدة'),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val),
                decoration: InputDecoration(
                  hintText: 'ابحث بالسورة أو الآية أو نص الخاطرة...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            Expanded(
              child: visibleEntries.isEmpty
                  ? _buildEmptyState(theme, colorScheme)
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                      itemCount: visibleEntries.length,
                      itemBuilder: (context, index) => _buildEntryCard(
                        theme,
                        colorScheme,
                        visibleEntries[index],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, ColorScheme colorScheme) {
    final isSearching = _searchQuery.trim().isNotEmpty;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSearching ? Icons.search_off_rounded : Icons.menu_book_rounded,
              size: 64,
              color: colorScheme.primary.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 16),
            Text(
              isSearching
                  ? 'لا توجد نتائج مطابقة للبحث'
                  : 'ابدأ تدوين خواطرك التدبرية',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              isSearching
                  ? 'جرّب كلمات بحث أخرى أو اسم سورة مختلف'
                  : 'اربط تأملاتك بالآيات القرآنية وشاركها مع من تحب',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            if (!isSearching) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => _openEditor(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('أضف أول خاطرة'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEntryCard(
    ThemeData theme,
    ColorScheme colorScheme,
    _JournalEntry entry,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'سورة ${entry.surahName} • آية ${entry.ayahNumber}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  _formatDate(entry.createdAtIso),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            if (entry.title.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                entry.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              entry.note,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: 'مشاركة',
                  onPressed: () => _shareEntry(entry),
                  icon: const Icon(Icons.share_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'تعديل',
                  onPressed: () => _openEditor(existing: entry),
                  icon: const Icon(Icons.edit_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'حذف',
                  onPressed: () => _confirmDelete(entry),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: colorScheme.error,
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
