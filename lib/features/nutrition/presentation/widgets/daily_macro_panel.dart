import 'package:flutter/material.dart';
import '../../../home/presentation/widgets/cover_panel.dart';
import '../../models/nutrition_targets.dart';

class DailyMacroPanel extends StatefulWidget {
  const DailyMacroPanel({
    super.key,
    required this.totals,
    required this.targets,
  });

  final Map<String, double> totals;
  final NutritionTargets targets;

  @override
  State<DailyMacroPanel> createState() => _DailyMacroPanelState();
}

class _DailyMacroPanelState extends State<DailyMacroPanel> {
  int selected = 0;

  @override
  Widget build(BuildContext context) {
    final options = [
      ('Energía', 'calories', widget.targets.calories, 'kcal'),
      ('Proteína', 'protein', widget.targets.protein, 'g'),
      ('Carbos', 'carbs', widget.targets.carbs, 'g'),
      ('Grasas', 'fat', widget.targets.fat, 'g'),
    ];
    final metric = options[selected];
    final value = widget.totals[metric.$2] ?? 0;
    final goal = metric.$3;
    final ratio = goal <= 0 ? 0.0 : (value / goal).clamp(0.0, 1.0).toDouble();
    final pct = goal <= 0 ? 0 : ((value / goal) * 100).round();
    const accent = Color(0xFFB2E9AA);

    return CoverPanel(
      training: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${metric.$1} del día',
                  style: const TextStyle(
                    color: Color(0xFFD5E8DD),
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$pct%',
                  style: const TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Align(
              key: ValueKey(metric.$2),
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  TextSpan(
                    text: '${value.round()}',
                    style: const TextStyle(
                      fontSize: 44,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.8,
                      color: Colors.white,
                    ),
                    children: [
                      TextSpan(
                        text: ' / ${goal.round()} ${metric.$4}',
                        style: const TextStyle(
                          fontSize: 16,
                          color: Color(0xFFCEE3D8),
                          letterSpacing: 0,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(end: ratio),
            duration: const Duration(milliseconds: 300),
            builder: (_, v, __) => LinearProgressIndicator(
              value: v,
              semanticsLabel: metric.$1,
              minHeight: 7,
              borderRadius: BorderRadius.circular(6),
              color: accent,
              backgroundColor: const Color(0xFF2D5749),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            goal <= 0
                ? 'Meta pendiente'
                : value > goal
                ? '${(value - goal).round()} ${metric.$4} sobre la meta'
                : 'Quedan ${(goal - value).round()} ${metric.$4}',
            style: const TextStyle(
              color: Color(0xFFD0E3D9),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                for (final (index, option) in options.indexed)
                  Expanded(
                    child: _MacroSegmentTab(
                      label: option.$1,
                      compactValue: option.$2 == 'calories'
                          ? '${(widget.totals[option.$2] ?? 0).round()}'
                          : '${(widget.totals[option.$2] ?? 0).round()}/${option.$3.round()}g',
                      selected: selected == index,
                      accent: accent,
                      onTap: () => setState(() => selected = index),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroSegmentTab extends StatelessWidget {
  const _MacroSegmentTab({
    required this.label,
    required this.compactValue,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final String compactValue;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? accent : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: selected ? const Color(0xFF123C32) : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    compactValue,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? const Color(0xFF123C32).withValues(alpha: 0.78)
                          : const Color(0xFFBBD6C8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
