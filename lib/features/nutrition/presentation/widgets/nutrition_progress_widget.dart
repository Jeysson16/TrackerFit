import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/meal_log.dart';
import '../providers/nutrition_provider.dart';
import '../screens/nutrition_history_screen.dart';

class NutritionProgressWidget extends ConsumerWidget {
  const NutritionProgressWidget({super.key});

  static const _deepGreen = Color(0xFF123C32);
  static const _midGreen = Color(0xFF245441);
  static const _softMint = Color(0xFFE6F3E9);
  static const _surface = Color(0xFFF6F9F6);
  static const _border = Color(0xFFDFE8E1);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recentAsync = ref.watch(recentDaysLogsProvider);
    final targetsAsync = ref.watch(nutritionTargetsProvider);

    final logs = recentAsync.valueOrNull ?? const <MealLog>[];
    final targets = targetsAsync.valueOrNull;

    final now = DateUtils.dateOnly(DateTime.now());
    final last7Dates = List.generate(
      7,
      (i) => now.subtract(Duration(days: 6 - i)),
    );

    final kcalByDay = <String, double>{};
    final proteinByDay = <String, double>{};
    for (final log in logs) {
      final key = DateUtils.dateOnly(log.date).toIso8601String().split('T')[0];
      kcalByDay[key] = (kcalByDay[key] ?? 0) + (log.totalCalories ?? 0);
      proteinByDay[key] = (proteinByDay[key] ?? 0) + (log.totalProtein ?? 0);
    }

    final dailyKcals = last7Dates.map((d) {
      final key = d.toIso8601String().split('T')[0];
      return kcalByDay[key] ?? 0.0;
    }).toList();
    final dailyProteins = last7Dates.map((d) {
      final key = d.toIso8601String().split('T')[0];
      return proteinByDay[key] ?? 0.0;
    }).toList();

    final loggedDays = dailyKcals.where((k) => k > 0).length;
    final avgKcal = loggedDays == 0
        ? 0.0
        : dailyKcals.reduce((a, b) => a + b) / loggedDays;
    final avgProtein = loggedDays == 0
        ? 0.0
        : dailyProteins.reduce((a, b) => a + b) / loggedDays;
    final goalKcal = (targets?.calories ?? 2200).toDouble();
    final daysOnTarget = dailyKcals
        .where((k) => k >= goalKcal * 0.85 && k <= goalKcal * 1.15)
        .length;

    final maxVal = [
      goalKcal,
      ...dailyKcals,
    ].fold<double>(1, (m, v) => v > m ? v : m);
    const weekdayInitials = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

    void openHistory(int tab) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => NutritionHistoryScreen(initialTab: tab),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _softMint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  color: _midGreen,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Progreso nutricional (7d)',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _deepGreen,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: _midGreen,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => openHistory(0),
                child: const Text('Ver todo'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _kpiTile(
                  'Prom. kcal',
                  avgKcal.round().toString(),
                  highlighted: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpiTile(
                  'Prom. Prot',
                  '${avgProtein.round()} g',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpiTile(
                  'Días meta',
                  '$daysOnTarget/7',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 62,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          width: 18,
                          height: dailyKcals[i] <= 0
                              ? 6
                              : ((dailyKcals[i] / maxVal) * 34).clamp(
                                  6.0,
                                  34.0,
                                ),
                          decoration: BoxDecoration(
                            color: dailyKcals[i] <= 0
                                ? const Color(0xFFE7EDE9)
                                : (dailyKcals[i] >= goalKcal * 0.85 &&
                                      dailyKcals[i] <= goalKcal * 1.15)
                                ? _midGreen
                                : const Color(0xFFD98B2B),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          weekdayInitials[last7Dates[i].weekday - 1],
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: i == 6
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: i == 6 ? _deepGreen : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _deepGreen,
                    side: const BorderSide(color: _border),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => openHistory(1),
                  icon: const Icon(Icons.history_rounded, size: 17),
                  label: const Text(
                    'Historial',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _softMint,
                    foregroundColor: _deepGreen,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => openHistory(2),
                  icon: const Icon(Icons.assessment_outlined, size: 17),
                  label: const Text(
                    'Reporte',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kpiTile(String label, String value, {bool highlighted = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: highlighted ? _softMint : _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlighted ? const Color(0xFFC5E1CE) : _border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: _deepGreen,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _midGreen.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}
