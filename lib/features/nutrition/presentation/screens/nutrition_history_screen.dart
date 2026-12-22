import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/nutrition_calculator.dart';
import '../../models/meal_log.dart';
import '../../models/nutrition_targets.dart';
import '../providers/nutrition_provider.dart';

class NutritionHistoryScreen extends ConsumerStatefulWidget {
  const NutritionHistoryScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<NutritionHistoryScreen> createState() =>
      _NutritionHistoryScreenState();
}

class _NutritionHistoryScreenState extends ConsumerState<NutritionHistoryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _selectedDays = 7;

  static const _deepGreen = Color(0xFF123C32);
  static const _midGreen = Color(0xFF245441);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recentLogsAsync = ref.watch(recentDaysLogsProvider);
    final allLogsAsync = ref.watch(allMealLogsProvider);
    final targetsAsync = ref.watch(nutritionTargetsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F2),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F7F2),
        title: const Text(
          'Progreso y Nutrición',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: _deepGreen,
          indicatorColor: _midGreen,
          tabs: const [
            Tab(text: 'Estadísticas'),
            Tab(text: 'Historial'),
            Tab(text: 'Reporte'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          allLogsAsync.when(
            data: (logs) => _buildStatsTab(logs, targetsAsync.valueOrNull),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('No se pudo cargar: $e')),
          ),
          _HistoryContainer(
            recentAsync: recentLogsAsync,
            allAsync: allLogsAsync,
          ),
          allLogsAsync.when(
            data: (logs) => _buildReportTab(logs, targetsAsync.valueOrNull),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('No se pudo cargar: $e')),
          ),
        ],
      ),
    );
  }

  _NutritionStats _computeStats(List<MealLog> logs, NutritionTargets? targets) {
    final now = DateUtils.dateOnly(DateTime.now());
    final filtered = _selectedDays == 0
        ? logs
        : logs
              .where(
                (l) => !DateUtils.dateOnly(
                  l.date,
                ).isBefore(now.subtract(Duration(days: _selectedDays - 1))),
              )
              .toList();

    final byDay = <String, Map<String, double>>{};
    for (final log in filtered) {
      final key = DateUtils.dateOnly(log.date).toIso8601String().split('T')[0];
      final entry = byDay.putIfAbsent(
        key,
        () => {'kcal': 0, 'protein': 0, 'carbs': 0, 'fat': 0},
      );
      entry['kcal'] = entry['kcal']! + (log.totalCalories ?? 0);
      entry['protein'] = entry['protein']! + (log.totalProtein ?? 0);
      entry['carbs'] = entry['carbs']! + (log.totalCarbs ?? 0);
      entry['fat'] = entry['fat']! + (log.totalFat ?? 0);
    }

    final daysCount = byDay.length;
    double sum(String k) =>
        byDay.values.fold<double>(0, (acc, d) => acc + (d[k] ?? 0));
    final avgKcal = daysCount == 0 ? 0.0 : sum('kcal') / daysCount;
    final avgProt = daysCount == 0 ? 0.0 : sum('protein') / daysCount;
    final avgCarbs = daysCount == 0 ? 0.0 : sum('carbs') / daysCount;
    final avgFat = daysCount == 0 ? 0.0 : sum('fat') / daysCount;

    final goalKcal = (targets?.calories ?? 2200).toDouble();
    final goalProt = (targets?.protein ?? 140).toDouble();
    final daysOnKcalGoal = byDay.values
        .where(
          (d) =>
              (d['kcal'] ?? 0) >= goalKcal * 0.85 &&
              (d['kcal'] ?? 0) <= goalKcal * 1.15,
        )
        .length;
    final daysOnProtGoal = byDay.values
        .where((d) => (d['protein'] ?? 0) >= goalProt * 0.90)
        .length;

    final last7 = List.generate(7, (i) {
      final d = now.subtract(Duration(days: 6 - i));
      final key = d.toIso8601String().split('T')[0];
      return (d, byDay[key]?['kcal'] ?? 0.0);
    });

    return _NutritionStats(
      daysLogged: daysCount,
      totalMeals: filtered.length,
      avgKcal: avgKcal,
      avgProtein: avgProt,
      avgCarbs: avgCarbs,
      avgFat: avgFat,
      goalKcal: goalKcal,
      goalProtein: goalProt,
      daysOnKcalGoal: daysOnKcalGoal,
      daysOnProtGoal: daysOnProtGoal,
      last7Days: last7,
    );
  }

  Widget _buildStatsTab(List<MealLog> logs, NutritionTargets? targets) {
    final stats = _computeStats(logs, targets);
    final adherencePct = stats.daysLogged == 0
        ? 0
        : ((stats.daysOnKcalGoal / stats.daysLogged) * 100).round();
    final maxKcal = [
      stats.goalKcal,
      ...stats.last7Days.map((e) => e.$2),
    ].fold<double>(1, (m, v) => v > m ? v : m);
    const weekdayShort = ['Lu', 'Ma', 'Mi', 'Ju', 'Vi', 'Sá', 'Do'];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_deepGreen, _midGreen],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Rendimiento nutricional',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${stats.daysLogged} día(s) registrados · ${stats.totalMeals} comidas',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _heroTile(
                      'Prom. kcal',
                      '${stats.avgKcal.round()}',
                      'meta ${stats.goalKcal.round()}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _heroTile(
                      'Prom. Prot',
                      '${stats.avgProtein.round()} g',
                      'meta ${stats.goalProtein.round()} g',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _heroTile(
                      'En meta',
                      '$adherencePct%',
                      '${stats.daysOnKcalGoal}/${stats.daysLogged} días',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          children: [
            _rangeChip('7D', 7),
            _rangeChip('30D', 30),
            _rangeChip('90D', 90),
            _rangeChip('Todo', 0),
          ],
        ),
        const SizedBox(height: 14),
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Calorías últimos 7 días',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 150,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final item in stats.last7Days)
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                item.$2 > 0 ? '${item.$2.round()}' : '',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey.shade700,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                width: 22,
                                height: item.$2 <= 0
                                    ? 8
                                    : ((item.$2 / maxKcal) * 96).clamp(8, 96),
                                decoration: BoxDecoration(
                                  color: item.$2 <= 0
                                      ? const Color(0xFFE5ECE7)
                                      : (item.$2 >= stats.goalKcal * 0.85 &&
                                            item.$2 <= stats.goalKcal * 1.15)
                                      ? _midGreen
                                      : const Color(0xFFF59E0B),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                weekdayShort[item.$1.weekday - 1],
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Promedio diario de macros',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _macroBox(
                        'Proteína',
                        '${stats.avgProtein.round()} g',
                        const Color(0xFF15803D),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _macroBox(
                        'Carbs',
                        '${stats.avgCarbs.round()} g',
                        const Color(0xFF1D4ED8),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _macroBox(
                        'Grasas',
                        '${stats.avgFat.round()} g',
                        const Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReportTab(List<MealLog> logs, NutritionTargets? targets) {
    final stats = _computeStats(logs, targets);
    final periodLabel = _selectedDays == 0
        ? 'Histórico completo'
        : 'Últimos $_selectedDays días';
    final adherencePct = stats.daysLogged == 0
        ? 0
        : ((stats.daysOnKcalGoal / stats.daysLogged) * 100).round();

    final idealDay = targets != null
        ? NutritionCalculator.buildIdealDay(
            calories: targets.calories,
            protein: targets.protein,
            carbs: targets.carbs,
            fat: targets.fat,
            creatineGrams: targets.creatineGrams ?? 5,
          )
        : const <MealDistributionSlot>[];

    final reportText = [
      'REPORTE NUTRICIONAL · TrackerFit',
      'Periodo: $periodLabel',
      'Días registrados: ${stats.daysLogged} (${stats.totalMeals} comidas)',
      'Calorías promedio: ${stats.avgKcal.round()} kcal / meta ${stats.goalKcal.round()} kcal',
      'Proteína promedio: ${stats.avgProtein.round()} g / meta ${stats.goalProtein.round()} g',
      'Carbohidratos promedio: ${stats.avgCarbs.round()} g',
      'Grasas promedio: ${stats.avgFat.round()} g',
      'Días en meta calórica: ${stats.daysOnKcalGoal}/${stats.daysLogged} ($adherencePct%)',
      'Días en meta proteica: ${stats.daysOnProtGoal}/${stats.daysLogged}',
      if (targets != null && targets.hasMetabolicBreakdown) ...[
        '',
        'PLAN METABÓLICO (Mifflin-St Jeor):',
        'Metabolismo basal (BMR): ${targets.bmrCalories} kcal',
        'Gasto total diario (TDEE): ${targets.tdeeCalories} kcal',
        if (targets.creatineGrams != null)
          'Creatina: ${targets.creatineGrams} g post entreno',
        if (targets.hydrationLiters != null)
          'Hidratación mínima: ${targets.hydrationLiters!.toStringAsFixed(1)} L / día',
      ],
      if (idealDay.isNotEmpty) ...[
        '',
        'TU DÍA IDEAL:',
        for (final slot in idealDay)
          '- ${slot.name} (${slot.percent}%): ${slot.calories} kcal · ${slot.proteinGrams}g P · ${slot.guidance}',
      ],
    ].join('\n');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          children: [
            _rangeChip('7D', 7),
            _rangeChip('30D', 30),
            _rangeChip('90D', 90),
            _rangeChip('Todo', 0),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFDCE7DF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(0xFFE1F2E6),
                    child: Icon(Icons.assessment_rounded, color: _midGreen),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Reporte Nutricional',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: _deepGreen,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                periodLabel,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
              const Divider(height: 24),
              _reportRow(
                'Días registrados',
                '${stats.daysLogged} (${stats.totalMeals} comidas)',
              ),
              _reportRow(
                'Calorías promedio',
                '${stats.avgKcal.round()} / ${stats.goalKcal.round()} kcal',
              ),
              _reportRow(
                'Proteína promedio',
                '${stats.avgProtein.round()} / ${stats.goalProtein.round()} g',
              ),
              _reportRow('Carbohidratos promedio', '${stats.avgCarbs.round()} g'),
              _reportRow('Grasas promedio', '${stats.avgFat.round()} g'),
              _reportRow(
                'Cumplimiento calórico',
                '${stats.daysOnKcalGoal}/${stats.daysLogged} días ($adherencePct%)',
              ),
              _reportRow(
                'Cumplimiento proteico',
                '${stats.daysOnProtGoal}/${stats.daysLogged} días',
              ),
              if (targets != null && targets.hasMetabolicBreakdown) ...[
                const Divider(height: 22),
                _reportRow(
                  'Metabolismo basal (BMR)',
                  '${targets.bmrCalories} kcal',
                ),
                _reportRow(
                  'Gasto total diario (TDEE)',
                  '${targets.tdeeCalories} kcal',
                ),
                if (targets.creatineGrams != null)
                  _reportRow(
                    'Creatina diaria',
                    '${targets.creatineGrams} g post entreno',
                  ),
                if (targets.hydrationLiters != null)
                  _reportRow(
                    'Hidratación mínima',
                    '${targets.hydrationLiters!.toStringAsFixed(1)} L / día',
                  ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _deepGreen,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    await Clipboard.setData(ClipboardData(text: reportText));
                    if (!mounted) return;
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('Reporte nutricional copiado.'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copiar reporte'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rangeChip(String label, int days) {
    final selected = _selectedDays == days;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: _deepGreen,
      labelStyle: TextStyle(
        color: selected ? Colors.white : _deepGreen,
        fontWeight: FontWeight.w700,
      ),
      onSelected: (_) => setState(() => _selectedDays = days),
    );
  }

  Widget _heroTile(String label, String value, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _macroBox(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _reportRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: _deepGreen,
            ),
          ),
        ],
      ),
    );
  }
}

class _NutritionStats {
  const _NutritionStats({
    required this.daysLogged,
    required this.totalMeals,
    required this.avgKcal,
    required this.avgProtein,
    required this.avgCarbs,
    required this.avgFat,
    required this.goalKcal,
    required this.goalProtein,
    required this.daysOnKcalGoal,
    required this.daysOnProtGoal,
    required this.last7Days,
  });

  final int daysLogged;
  final int totalMeals;
  final double avgKcal;
  final double avgProtein;
  final double avgCarbs;
  final double avgFat;
  final double goalKcal;
  final double goalProtein;
  final int daysOnKcalGoal;
  final int daysOnProtGoal;
  final List<(DateTime, double)> last7Days;
}

class _HistoryContainer extends StatefulWidget {
  const _HistoryContainer({
    required this.recentAsync,
    required this.allAsync,
  });

  final AsyncValue<List<MealLog>> recentAsync;
  final AsyncValue<List<MealLog>> allAsync;

  @override
  State<_HistoryContainer> createState() => _HistoryContainerState();
}

class _HistoryContainerState extends State<_HistoryContainer> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Por día')),
              ButtonSegment(value: true, label: Text('Todas las comidas')),
            ],
            selected: {_showAll},
            onSelectionChanged: (v) => setState(() => _showAll = v.first),
          ),
        ),
        Expanded(
          child: _showAll
              ? widget.allAsync.when(
                  data: (logs) => _AllLogsView(logs: logs),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) =>
                      Center(child: Text('No se pudo cargar: $e')),
                )
              : widget.recentAsync.when(
                  data: (logs) => _RecentDaysView(logs: logs),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) =>
                      Center(child: Text('No se pudo cargar: $e')),
                ),
        ),
      ],
    );
  }
}

class _RecentDaysView extends ConsumerWidget {
  final List<MealLog> logs;

  const _RecentDaysView({required this.logs});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalsByDate = <String, Map<String, double>>{};

    for (final log in logs) {
      final key = log.date.toIso8601String().split('T')[0];
      totalsByDate.putIfAbsent(
        key,
        () => {'calories': 0, 'protein': 0, 'carbs': 0, 'fat': 0},
      );
      totalsByDate[key]!['calories'] =
          (totalsByDate[key]!['calories'] ?? 0) + (log.totalCalories ?? 0);
      totalsByDate[key]!['protein'] =
          (totalsByDate[key]!['protein'] ?? 0) + (log.totalProtein ?? 0);
      totalsByDate[key]!['carbs'] =
          (totalsByDate[key]!['carbs'] ?? 0) + (log.totalCarbs ?? 0);
      totalsByDate[key]!['fat'] =
          (totalsByDate[key]!['fat'] ?? 0) + (log.totalFat ?? 0);
    }

    final sortedKeys = totalsByDate.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    if (sortedKeys.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Text(
            'Aún no hay registros.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: sortedKeys.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final key = sortedKeys[index];
        final totals = totalsByDate[key]!;
        final date = DateTime.tryParse(key) ?? DateTime.now();

        return InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            ref.read(selectedDateProvider.notifier).state = date;
            Navigator.pop(context);
          },
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF123C32),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${date.day}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          key,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _miniStat('kcal', totals['calories'] ?? 0),
                            _miniStat('P', totals['protein'] ?? 0),
                            _miniStat('C', totals['carbs'] ?? 0),
                            _miniStat('G', totals['fat'] ?? 0),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _miniStat(String label, double value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$label ${value.round()}',
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}

class _AllLogsView extends StatelessWidget {
  final List<MealLog> logs;

  const _AllLogsView({required this.logs});

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Text(
            'Aún no hay registros.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      );
    }

    final grouped = <String, List<MealLog>>{};
    for (final log in logs) {
      final key = log.date.toIso8601String().split('T')[0];
      grouped.putIfAbsent(key, () => []);
      grouped[key]!.add(log);
    }

    final keys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    final ordered = <_RowItem>[];
    for (final key in keys) {
      ordered.add(_RowItem.header(key));
      for (final log in grouped[key]!) {
        ordered.add(_RowItem.log(log));
      }
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: ordered.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final item = ordered[index];
        if (item.header != null) {
          return Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 2),
            child: Text(
              item.header!,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
          );
        }

        final log = item.log!;
        final name =
            log.customName ?? log.foodName ?? log.foodProductBarcode ?? 'Alimento';
        return Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE1F2E6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _mealTypeInitial(log.mealType),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF123C32),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${(log.totalCalories ?? 0).round()} kcal • ${(log.totalProtein ?? 0).round()}P • ${(log.totalCarbs ?? 0).round()}C • ${(log.totalFat ?? 0).round()}G',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  log.formattedQuantity,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _mealTypeInitial(MealType type) {
    switch (type) {
      case MealType.breakfast:
        return 'D';
      case MealType.lunch:
        return 'A';
      case MealType.dinner:
        return 'C';
      case MealType.snack:
        return 'S';
    }
  }
}

class _RowItem {
  final String? header;
  final MealLog? log;

  const _RowItem._({this.header, this.log});
  const _RowItem.header(String title) : this._(header: title);
  const _RowItem.log(MealLog item) : this._(log: item);
}
