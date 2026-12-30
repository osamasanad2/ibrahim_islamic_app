import 'package:flutter/material.dart';
import '../../../core/constants/app_dimensions.dart';

class _HeirShare {
  final String title;
  final String fractionLabel;
  final double amount;
  final double percentage;

  const _HeirShare({
    required this.title,
    required this.fractionLabel,
    required this.amount,
    required this.percentage,
  });
}

class InheritanceCalculatorScreen extends StatefulWidget {
  const InheritanceCalculatorScreen({super.key});

  @override
  State<InheritanceCalculatorScreen> createState() =>
      _InheritanceCalculatorScreenState();
}

class _InheritanceCalculatorScreenState
    extends State<InheritanceCalculatorScreen> {
  final _estateController = TextEditingController(text: '100000');
  String _deceasedGender = 'male'; // male -> leaves wife, female -> leaves husband
  bool _hasSpouse = true;
  bool _hasFather = false;
  bool _hasMother = true;
  int _sons = 1;
  int _daughters = 2;

  List<_HeirShare> _results = [];

  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void dispose() {
    _estateController.dispose();
    super.dispose();
  }

  void _calculate() {
    final estate =
        double.tryParse(_estateController.text.replaceAll(',', '').trim()) ?? 0;
    if (estate <= 0) {
      setState(() => _results = []);
      return;
    }

    final hasChildren = _sons > 0 || _daughters > 0;
    final shares = <String, double>{};
    final labels = <String, String>{};

    // 1. Spouse fixed share (الفرض)
    if (_hasSpouse) {
      if (_deceasedGender == 'male') {
        final f = hasChildren ? 1 / 8 : 1 / 4;
        shares['الزوجة'] = f;
        labels['الزوجة'] = hasChildren ? 'الثمن (1/8)' : 'الربع (1/4)';
      } else {
        final f = hasChildren ? 1 / 4 : 1 / 2;
        shares['الزوج'] = f;
        labels['الزوج'] = hasChildren ? 'الربع (1/4)' : 'النصف (1/2)';
      }
    }

    // 2. Mother fixed share
    if (_hasMother) {
      final f = hasChildren ? 1 / 6 : 1 / 3;
      shares['الأم'] = f;
      labels['الأم'] = hasChildren ? 'السدس (1/6)' : 'الثلث (1/3)';
    }

    // 3. Father fixed share (if children exist)
    if (_hasFather && hasChildren) {
      shares['الأب'] = 1 / 6;
      labels['الأب'] = _sons == 0 ? 'السدس + الباقي تعصيباً' : 'السدس (1/6)';
    }

    // 4. Daughters only (no sons) fixed share
    if (_sons == 0 && _daughters > 0) {
      final f = _daughters == 1 ? 1 / 2 : 2 / 3;
      shares['البنات ($_daughters)'] = f;
      labels['البنات ($_daughters)'] =
          _daughters == 1 ? 'النصف (1/2)' : 'الثلثان (2/3)';
    }

    double totalFixed = shares.values.fold(0.0, (a, b) => a + b);

    // Handle Al-'Awl (العول) if fixed shares exceed 1.0
    if (totalFixed > 1.0) {
      for (final k in shares.keys.toList()) {
        shares[k] = shares[k]! / totalFixed;
      }
      totalFixed = 1.0;
    }

    final remainder = (1.0 - totalFixed).clamp(0.0, 1.0);

    // 5. Distribute Remainder (التعصيب)
    if (remainder > 0.0001) {
      if (_sons > 0) {
        final units = (_sons * 2) + _daughters;
        final sonTotal = remainder * (_sons * 2) / units;
        shares['الأبناء ($_sons)'] = sonTotal;
        labels['الأبناء ($_sons)'] = 'تعصيباً (للذكر مثل حظ الأنثيين)';
        if (_daughters > 0) {
          final daughterTotal = remainder * _daughters / units;
          shares['البنات ($_daughters)'] = daughterTotal;
          labels['البنات ($_daughters)'] = 'تعصيباً مع الأبناء';
        }
      } else if (_hasFather) {
        shares['الأب'] = (shares['الأب'] ?? 0) + remainder;
        labels['الأب'] = hasChildren ? 'السدس + الباقي تعصيباً' : 'الباقي تعصيباً';
      } else if (shares.isNotEmpty) {
        // Al-Radd (الرد) proportionally to non-spouse heirs if possible
        final nonSpouseKeys = shares.keys
            .where((k) => k != 'الزوج' && k != 'الزوجة')
            .toList();
        if (nonSpouseKeys.isNotEmpty) {
          final nonSpouseSum =
              nonSpouseKeys.fold(0.0, (s, k) => s + shares[k]!);
          for (final k in nonSpouseKeys) {
            shares[k] = shares[k]! + remainder * (shares[k]! / nonSpouseSum);
            labels[k] = '${labels[k]} + ردّاً';
          }
        }
      }
    }

    setState(() {
      _results = shares.entries
          .map(
            (e) => _HeirShare(
              title: e.key,
              fractionLabel: labels[e.key] ?? '',
              amount: estate * e.value,
              percentage: e.value * 100,
            ),
          )
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final onSurface = cs.onSurface;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text(
            'حاسبة الميراث الإسلامي',
            style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.bold),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppDimensions.lg),
          children: [
            Container(
              padding: const EdgeInsets.all(AppDimensions.md),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                border: Border.all(color: cs.primary.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'مبلغ التركة الإجمالي',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _estateController,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _calculate(),
                    decoration: InputDecoration(
                      prefixIcon: Icon(Icons.account_balance_wallet_rounded,
                          color: cs.primary),
                      hintText: 'أدخل قيمة التركة',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'male', label: Text('المتوفى رجل')),
                      ButtonSegment(
                          value: 'female', label: Text('المتوفاة امرأة')),
                    ],
                    selected: {_deceasedGender},
                    onSelectionChanged: (s) {
                      setState(() => _deceasedGender = s.first);
                      _calculate();
                    },
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      _deceasedGender == 'male'
                          ? 'وجود زوجة'
                          : 'وجود زوج',
                      style: const TextStyle(fontFamily: 'Amiri', fontSize: 16),
                    ),
                    value: _hasSpouse,
                    onChanged: (v) {
                      setState(() => _hasSpouse = v);
                      _calculate();
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('وجود الأب',
                        style: TextStyle(fontFamily: 'Amiri', fontSize: 16)),
                    value: _hasFather,
                    onChanged: (v) {
                      setState(() => _hasFather = v);
                      _calculate();
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('وجود الأم',
                        style: TextStyle(fontFamily: 'Amiri', fontSize: 16)),
                    value: _hasMother,
                    onChanged: (v) {
                      setState(() => _hasMother = v);
                      _calculate();
                    },
                  ),
                  const Divider(),
                  _buildCounterRow('عدد الأبناء (الذكور)', _sons, (v) {
                    setState(() => _sons = v);
                    _calculate();
                  }),
                  _buildCounterRow('عدد البنات (الإناث)', _daughters, (v) {
                    setState(() => _daughters = v);
                    _calculate();
                  }),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.lg),
            Text(
              'توزيع الأنصبة الشرعية',
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: AppDimensions.sm),
            if (_results.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'أدخل قيمة التركة وحدد الورثة لحساب الأنصبة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    color: onSurface.withValues(alpha: 0.65),
                  ),
                ),
              )
            else
              ..._results.map(
                (r) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: cs.outlineVariant.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.title,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: onSurface,
                              ),
                            ),
                            Text(
                              r.fractionLabel,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 13,
                                color: onSurface.withValues(alpha: 0.65),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            r.amount.toStringAsFixed(2),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: cs.primary,
                            ),
                          ),
                          Text(
                            '${r.percentage.toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontSize: 12,
                              color: onSurface.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'ملاحظة: هذه الحاسبة استرشادية للحالات الشائعة؛ يُرجى مراجعة أهل العلم أو المحكمة الشرعية في المسائل المركبة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 12,
                color: onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCounterRow(
    String label,
    int value,
    ValueChanged<int> onChanged,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(fontFamily: 'Amiri', fontSize: 16)),
          ),
          IconButton(
            onPressed: value > 0 ? () => onChanged(value - 1) : null,
            icon: Icon(Icons.remove_circle_outline, color: cs.primary),
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            onPressed: value < 20 ? () => onChanged(value + 1) : null,
            icon: Icon(Icons.add_circle_outline, color: cs.primary),
          ),
        ],
      ),
    );
  }
}
