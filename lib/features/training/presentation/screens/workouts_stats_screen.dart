import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/local_storage_service.dart';
import '../../models/exercise_model.dart';
import '../../models/training_cycle_plan.dart';
import '../../models/training_progress_models.dart';
import '../../models/workout_session_model.dart';
import '../../repositories/seed_data.dart';
import '../../repositories/training_repository.dart';
import '../../services/periodization_service.dart';
import '../../services/training_progress_service.dart';
import '../widgets/exercise_evidence_sheet.dart';

class WorkoutsStatsScreen extends ConsumerStatefulWidget {
  const WorkoutsStatsScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<WorkoutsStatsScreen> createState() =>
      _WorkoutsStatsScreenState();
}

class _WorkoutsStatsScreenState extends ConsumerState<WorkoutsStatsScreen> {
  int _selectedDays = 30;

  @override
  Widget build(BuildContext context) {
    final repoExercises = ref.watch(trainingRepositoryProvider).getExercises();
    final exercises = [
      ...repoExercises,
      ...buildInitialTrainingSeedBundle().exercises,
    ];
    final exerciseNames = {for (final e in exercises) e.id: e.name};
    final summaries = ref.watch(trainingProgressServiceProvider).getSummaries();
    final records = ref
        .watch(trainingProgressServiceProvider)
        .getPersonalRecords();
    final workouts = ref.watch(localStorageProvider).getAllWorkouts()
      ..sort((a, b) => b.startTime.compareTo(a.startTime));
    final evidences = ref
        .watch(localStorageProvider)
        .getAllExerciseEvidence()
        .map(ExerciseEvidenceRecord.fromJson)
        .toList();
    final stats = _TrainingStats.from(
      exercises,
      summaries,
      records,
      _selectedDays == 0 ? null : _selectedDays,
    );

    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab.clamp(0, 2),
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F3FA),
        appBar: AppBar(
          backgroundColor: const Color(0xFFF4F3FA),
          elevation: 0,
          title: const Text(
            'Progreso y Reporte',
            style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
          ),
          bottom: const TabBar(
            labelColor: Color(0xFF19152B),
            indicatorColor: Color(0xFF5B48B8),
            tabs: [
              Tab(text: 'Estadísticas'),
              Tab(text: 'Historial'),
              Tab(text: 'Reporte'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildStatsTab(stats, summaries),
            _buildHistoryTab(workouts, exerciseNames, evidences),
            _buildReportTab(stats, workouts, evidences),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsTab(
    _TrainingStats stats,
    List<WorkoutSummaryModel> summaries,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF19152B), Color(0xFF2E2450)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Rendimiento reciente',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  stats.dateRangeLabel,
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _metricTile(
                        'Sesiones',
                        '${stats.totalWorkouts}',
                        'registradas',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _metricTile(
                        'Volumen',
                        stats.totalVolume.toStringAsFixed(0),
                        'kg movidos',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _summaryCard(
                  'Series',
                  '${stats.totalSets}',
                  Icons.fitness_center,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _summaryCard(
                  'Promedio / sesión',
                  stats.avgSetsPerWorkout.toStringAsFixed(1),
                  Icons.insights_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _rangeChip('7D', 7),
              _rangeChip('30D', 30),
              _rangeChip('90D', 90),
              _rangeChip('Todo', 0),
            ],
          ),
          const SizedBox(height: 16),
          FutureBuilder(
            future: ref.read(periodizationServiceProvider).getActivePlan(),
            builder: (context, snapshot) {
              final plan = snapshot.data;
              if (plan == null) return const SizedBox.shrink();
              final cycleInsights = _CycleInsights.from(plan, summaries);
              final cycleComparisons = _CycleComparisons.from(plan, summaries);
              return Column(
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Progreso del ciclo',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(plan.planName),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            value: cycleInsights.progressRatio,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _phaseBadge(cycleInsights.weekLabel),
                              _phaseBadge(cycleInsights.mesocycleLabel),
                              _phaseBadge(cycleInsights.adherenceLabel),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Adherencia ${(plan.adherenceScore * 100).toStringAsFixed(0)}% · ${plan.completedSessionCount}/${cycleInsights.sessionsTarget} sesiones del ciclo',
                          ),
                          const SizedBox(height: 6),
                          Text(
                            plan.latestRecommendation,
                            style: const TextStyle(color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildCycleInsights(cycleInsights),
                  const SizedBox(height: 12),
                  _buildMesocycleOverview(plan),
                  const SizedBox(height: 12),
                  _buildMicrocycleComparisons(cycleComparisons),
                  const SizedBox(height: 12),
                  _buildMesocycleComparisons(cycleComparisons),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          const Text(
            'Carga reciente',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                height: 180,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: stats.last7Days
                      .map(
                        (item) => _bar(item, item.value, stats.maxDailyVolume),
                      )
                      .toList(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Marcas y progreso',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (stats.personalRecords.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Aún no hay suficiente historial para detectar PRs.',
                ),
              ),
            ),
          ...stats.personalRecords.map(
            (item) => Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: item.trendKg >= 0
                      ? Colors.green.shade100
                      : Colors.orange.shade100,
                  child: Icon(
                    item.trendKg >= 0 ? Icons.trending_up : Icons.tune,
                    color: Colors.black87,
                  ),
                ),
                title: Text(item.name),
                subtitle: Text(item.summary),
                trailing: Text(
                  '${item.trendKg >= 0 ? '+' : ''}${item.trendKg.toStringAsFixed(1)} kg',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: item.trendKg >= 0
                        ? Colors.green.shade700
                        : Colors.orange.shade700,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Top ejercicios',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (stats.topExercises.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Aún no hay sesiones guardadas para calcular progreso.',
                ),
              ),
            ),
          ...stats.topExercises.map(
            (item) => Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.black12,
                  child: Text(
                    item.rank.toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                title: Text(item.name),
                subtitle: Text(
                  '${item.sets} series · ${item.volume.toStringAsFixed(0)} kg · ${item.sessions} sesiones',
                ),
                trailing: Text(
                  '${item.bestWeight.toStringAsFixed(0)} kg',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ],
      );
  }

  Widget _buildHistoryTab(
    List<WorkoutSessionModel> workouts,
    Map<String, String> exerciseNames,
    List<ExerciseEvidenceRecord> evidences,
  ) {
    final completed = workouts.where((w) => w.endTime != null).toList();
    if (completed.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Aún no tienes entrenamientos finalizados en tu historial.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: completed.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final session = completed[index];
        final completedSets = session.exercises.fold<int>(
          0,
          (sum, e) => sum + e.sets.where((s) => s.isCompleted).length,
        );
        final durationMin = session.endTime != null
            ? session.endTime!.difference(session.startTime).inMinutes.clamp(
                1,
                300,
              )
            : 0;
        final sessionEvidences = evidences
            .where((ev) => ev.sessionId == session.id || ev.sessionId == session.localId)
            .toList();
        final dateLabel =
            '${session.startTime.day.toString().padLeft(2, '0')}/${session.startTime.month.toString().padLeft(2, '0')}/${session.startTime.year} · ${session.startTime.hour.toString().padLeft(2, '0')}:${session.startTime.minute.toString().padLeft(2, '0')}';

        return Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFEDE9FE),
              child: Icon(
                Icons.fitness_center_rounded,
                color: Color(0xFF5B48B8),
                size: 19,
              ),
            ),
            title: Text(
              session.name ?? 'Entrenamiento',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            subtitle: Text(
              '$dateLabel · $completedSets series · $durationMin min${sessionEvidences.isNotEmpty ? ' · ${sessionEvidences.length} evidencia(s)' : ''}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            children: [
              for (final ex in session.exercises)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${exerciseNames[ex.exerciseId] ?? ex.exerciseId}${ex.notes != null && ex.notes!.isNotEmpty ? ' · ${ex.notes}' : ''}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: ex.sets
                            .where((s) => s.isCompleted)
                            .map(
                              (s) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF4F3FA),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${s.weightKg != null && s.weightKg! > 0 ? '+${s.weightKg!.toStringAsFixed(0)}kg × ' : ''}${s.reps ?? 0} reps${s.rir != null ? ' (RIR ${s.rir})' : ''}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReportTab(
    _TrainingStats stats,
    List<WorkoutSessionModel> workouts,
    List<ExerciseEvidenceRecord> evidences,
  ) {
    final verifiedCount = evidences.where((e) => e.verified).length;
    final scored = evidences.where((e) => e.formScore != null).toList();
    final avgForm = scored.isEmpty
        ? null
        : scored.fold<double>(0, (sum, e) => sum + e.formScore!) /
              scored.length;

    final reportText = [
      'REPORTE DE ENTRENAMIENTO · TrackerFit',
      'Periodo: ${stats.dateRangeLabel}',
      'Sesiones completadas: ${stats.totalWorkouts}',
      'Series totales: ${stats.totalSets} (prom. ${stats.avgSetsPerWorkout.toStringAsFixed(1)}/sesión)',
      if (stats.totalVolume > 0)
        'Volumen con carga: ${stats.totalVolume.toStringAsFixed(0)} kg',
      'Evidencias registradas: ${evidences.length} ($verifiedCount verificadas IA)',
      if (avgForm != null)
        'Técnica promedio IA: ${avgForm.toStringAsFixed(1)}/10',
      if (stats.topExercises.isNotEmpty) ...[
        '',
        'Top ejercicios:',
        ...stats.topExercises.take(5).map(
          (e) => '- ${e.name}: ${e.sets} series (${e.sessions} sesiones)',
        ),
      ],
    ].join('\n');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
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
            border: Border.all(color: const Color(0xFFE7E4F3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(0xFFEDE9FE),
                    child: Icon(
                      Icons.assessment_rounded,
                      color: Color(0xFF5B48B8),
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Reporte de Entrenamiento',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF19152B),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                stats.dateRangeLabel,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
              const Divider(height: 24),
              _reportRow('Sesiones registradas', '${stats.totalWorkouts}'),
              _reportRow('Series completadas', '${stats.totalSets}'),
              _reportRow(
                'Promedio por sesión',
                '${stats.avgSetsPerWorkout.toStringAsFixed(1)} series',
              ),
              _reportRow(
                'Volumen con carga',
                '${stats.totalVolume.toStringAsFixed(0)} kg',
              ),
              _reportRow(
                'Evidencias / verificadas IA',
                '${evidences.length} ($verifiedCount verificadas)',
              ),
              if (avgForm != null)
                _reportRow(
                  'Calidad técnica promedio IA',
                  '${avgForm.toStringAsFixed(1)} / 10',
                ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF19152B),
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
                        content: Text('Reporte de entrenamiento copiado.'),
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
              color: Color(0xFF19152B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rangeChip(String label, int days) {
    final selected = _selectedDays == days;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() {
          _selectedDays = days;
        });
      },
      selectedColor: Colors.black,
      labelStyle: TextStyle(
        color: selected ? Colors.white : Colors.black87,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _metricTile(String label, String value, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(subtitle, style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _summaryCard(String label, String value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.black87),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: Colors.black54)),
          ],
        ),
      ),
    );
  }

  Widget _buildCycleInsights(_CycleInsights insights) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Lectura del bloque',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              insights.focusSummary,
              style: const TextStyle(color: Colors.black54, height: 1.35),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _summaryCard(
                    'Sesiones del bloque',
                    '${insights.sessionsCompleted}/${insights.sessionsTarget}',
                    Icons.stacked_line_chart,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _summaryCard(
                    'Cumplimiento medio',
                    '${insights.avgCompletionRate.toStringAsFixed(0)}%',
                    Icons.task_alt,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _summaryCard(
                    'PRs del ciclo',
                    '${insights.prHits}',
                    Icons.emoji_events_outlined,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _summaryCard(
                    'Volumen semana',
                    insights.currentWeekVolume.toStringAsFixed(0),
                    Icons.local_fire_department_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.blueGrey.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tendencia de volumen: ${insights.volumeTrendLabel}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    insights.nextDeloadLabel,
                    style: const TextStyle(color: Colors.black54),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMesocycleOverview(TrainingCyclePlan plan) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Fases del ciclo',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ...plan.mesocycles.map((mesocycle) {
              final isCurrent =
                  plan.currentWeek >= mesocycle.startWeek &&
                  plan.currentWeek <= mesocycle.endWeek;
              final isCompleted = plan.completedMicrocycles.contains(
                mesocycle.endWeek,
              );
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isCurrent ? Colors.black : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isCurrent ? Colors.black : Colors.grey.shade300,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: isCurrent
                          ? Colors.white.withValues(alpha: 0.18)
                          : Colors.black12,
                      child: Icon(
                        isCompleted
                            ? Icons.check
                            : isCurrent
                            ? Icons.play_arrow
                            : Icons.timeline,
                        color: isCurrent ? Colors.white : Colors.black87,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mesocycle.name,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isCurrent ? Colors.white : Colors.black,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${mesocycle.focus} · semanas ${mesocycle.startWeek}-${mesocycle.endWeek}',
                            style: TextStyle(
                              color: isCurrent
                                  ? Colors.white70
                                  : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildMicrocycleComparisons(_CycleComparisons comparisons) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Comparativa por microciclo',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (comparisons.microcycles.isEmpty)
              const Text(
                'Aún no hay suficientes sesiones para comparar semanas.',
              ),
            ...comparisons.microcycles.map((item) {
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.label,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        _phaseBadge(item.statusLabel),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.summary,
                      style: const TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _phaseBadge('${item.sessions} sesiones'),
                        _phaseBadge(
                          '${item.avgCompletion.toStringAsFixed(0)}% cumplimiento',
                        ),
                        _phaseBadge('${item.volume.toStringAsFixed(0)} kg'),
                        _phaseBadge('${item.prHits} PRs'),
                        _phaseBadge(item.deltaLabel),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildMesocycleComparisons(_CycleComparisons comparisons) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Comparativa por mesociclo',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (comparisons.mesocycles.isEmpty)
              const Text(
                'Aún no hay suficiente recorrido para comparar mesociclos.',
              ),
            ...comparisons.mesocycles.map((item) {
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.label,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        _phaseBadge(item.phaseState),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.focus,
                      style: const TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _summaryCard(
                            'Sesiones',
                            '${item.sessions}',
                            Icons.event_repeat,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _summaryCard(
                            'Cumplimiento',
                            '${item.avgCompletion.toStringAsFixed(0)}%',
                            Icons.task_alt,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _summaryCard(
                            'Volumen',
                            item.volume.toStringAsFixed(0),
                            Icons.monitor_weight_outlined,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _summaryCard(
                            'PRs',
                            '${item.prHits}',
                            Icons.emoji_events_outlined,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      item.comparisonLabel,
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _phaseBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _bar(_DailyVolume item, double value, double maxValue) {
    final normalized = maxValue == 0
        ? 0.05
        : (value / maxValue).clamp(0.05, 1.0);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(value.toStringAsFixed(0), style: const TextStyle(fontSize: 11)),
        const SizedBox(height: 8),
        Container(
          width: 28,
          height: 120 * normalized,
          decoration: BoxDecoration(
            color: value == 0 ? Colors.grey.shade300 : Colors.blueAccent,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        const SizedBox(height: 8),
        Text(item.label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

class _TrainingStats {
  final int totalWorkouts;
  final int totalSets;
  final double totalVolume;
  final double avgSetsPerWorkout;
  final String dateRangeLabel;
  final List<_DailyVolume> last7Days;
  final List<_PersonalRecord> personalRecords;
  final List<_TopExercise> topExercises;

  _TrainingStats({
    required this.totalWorkouts,
    required this.totalSets,
    required this.totalVolume,
    required this.avgSetsPerWorkout,
    required this.dateRangeLabel,
    required this.last7Days,
    required this.personalRecords,
    required this.topExercises,
  });

  double get maxDailyVolume => last7Days.fold<double>(
    0,
    (prev, item) => item.value > prev ? item.value : prev,
  );

  factory _TrainingStats.from(
    List<ExerciseModel> exercises,
    List<WorkoutSummaryModel> summaries,
    List<PersonalRecordModel> records,
    int? daysRange,
  ) {
    final now = DateTime.now();
    final filteredSummaries = daysRange == null
        ? summaries
        : summaries.where((summary) {
            final diff = now.difference(summary.completedAt).inDays;
            return diff <= daysRange;
          }).toList();
    final sorted = [...filteredSummaries]
      ..sort((a, b) => a.completedAt.compareTo(b.completedAt));
    final totalSets = filteredSummaries.fold<int>(
      0,
      (prev, summary) => prev + summary.totalSets,
    );
    final totalVolume = filteredSummaries.fold<double>(
      0,
      (prev, summary) => prev + summary.totalVolume,
    );

    final daily = List<_DailyVolume>.generate(7, (index) {
      final day = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: 6 - index));
      final label = _shortWeekday(day);
      final dayVolume = filteredSummaries.fold<double>(0, (prev, summary) {
        final workoutDay = DateTime(
          summary.completedAt.year,
          summary.completedAt.month,
          summary.completedAt.day,
        );
        if (workoutDay != day) return prev;

        return prev + summary.totalVolume;
      });
      return _DailyVolume(label, dayVolume);
    });

    final exerciseMap = <String, _TopExerciseAccumulator>{};
    for (final summary in filteredSummaries) {
      for (final metric in summary.exerciseMetrics) {
        final matchedExercises = exercises
            .where((e) => e.id == metric.exerciseId)
            .toList();
        final name = matchedExercises.isNotEmpty
            ? matchedExercises.first.name
            : 'Ejercicio';
        final entry = exerciseMap.putIfAbsent(
          metric.exerciseId,
          () => _TopExerciseAccumulator(name: name),
        );
        entry.sessions.add(summary.id);
        entry.sets += metric.sets;
        entry.volume += metric.volume;
        if (entry.firstWeight == 0 && metric.bestWeight > 0) {
          entry.firstWeight = metric.bestWeight;
        }
        if (metric.bestWeight > entry.bestWeight) {
          entry.bestWeight = metric.bestWeight;
        }
      }
    }

    final topExercises = exerciseMap.values.toList()
      ..sort((a, b) => b.volume.compareTo(a.volume));

    final personalRecords = records
        .map((record) {
          final matchedExercises = exercises
              .where((e) => e.id == record.exerciseId)
              .toList();
          final name = matchedExercises.isNotEmpty
              ? matchedExercises.first.name
              : record.exerciseId;
          final accumulator = exerciseMap[record.exerciseId];
          final firstWeight = accumulator?.firstWeight ?? 0;
          return _PersonalRecord(
            name: name,
            trendKg: record.bestWeight - firstWeight,
            summary:
                'Mejor marca ${record.bestWeight.toStringAsFixed(0)} kg · volumen récord ${record.bestVolume.toStringAsFixed(0)} kg',
          );
        })
        .take(5)
        .toList();

    final rangeLabel = sorted.isEmpty
        ? 'Sin historial aún'
        : '${_formatRangeDate(sorted.first.completedAt)} - ${_formatRangeDate(sorted.last.completedAt, includeYear: true)}';

    return _TrainingStats(
      totalWorkouts: filteredSummaries.length,
      totalSets: totalSets,
      totalVolume: totalVolume,
      avgSetsPerWorkout: filteredSummaries.isEmpty
          ? 0
          : totalSets / filteredSummaries.length,
      dateRangeLabel: rangeLabel,
      last7Days: daily,
      personalRecords: personalRecords,
      topExercises: topExercises.take(5).toList().asMap().entries.map((entry) {
        final value = entry.value;
        return _TopExercise(
          rank: entry.key + 1,
          name: value.name,
          sets: value.sets,
          volume: value.volume,
          bestWeight: value.bestWeight,
          sessions: value.sessions.length,
        );
      }).toList(),
    );
  }
}

String _shortWeekday(DateTime date) {
  const weekdays = ['lun', 'mar', 'mie', 'jue', 'vie', 'sab', 'dom'];
  return weekdays[date.weekday - 1];
}

String _formatRangeDate(DateTime date, {bool includeYear = false}) {
  const months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  final base = '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]}';
  return includeYear ? '$base ${date.year}' : base;
}

class _CycleInsights {
  final String weekLabel;
  final String mesocycleLabel;
  final String adherenceLabel;
  final String focusSummary;
  final int sessionsCompleted;
  final int sessionsTarget;
  final double progressRatio;
  final double avgCompletionRate;
  final int prHits;
  final double currentWeekVolume;
  final String volumeTrendLabel;
  final String nextDeloadLabel;

  _CycleInsights({
    required this.weekLabel,
    required this.mesocycleLabel,
    required this.adherenceLabel,
    required this.focusSummary,
    required this.sessionsCompleted,
    required this.sessionsTarget,
    required this.progressRatio,
    required this.avgCompletionRate,
    required this.prHits,
    required this.currentWeekVolume,
    required this.volumeTrendLabel,
    required this.nextDeloadLabel,
  });

  factory _CycleInsights.from(
    TrainingCyclePlan plan,
    List<WorkoutSummaryModel> summaries,
  ) {
    final cycleSummaries =
        summaries
            .where((summary) => !summary.completedAt.isBefore(plan.startDate))
            .toList()
          ..sort((a, b) => a.completedAt.compareTo(b.completedAt));
    final currentMesocycle = plan.mesocycles.where((mesocycle) {
      return plan.currentWeek >= mesocycle.startWeek &&
          plan.currentWeek <= mesocycle.endWeek;
    }).toList();
    final nextDeload = plan.microcycles.where((microcycle) {
      return microcycle.isDeload && microcycle.weekNumber >= plan.currentWeek;
    }).toList();
    final avgCompletionRate = cycleSummaries.isEmpty
        ? 0.0
        : cycleSummaries.fold<double>(
                0,
                (prev, summary) => prev + summary.completionRate,
              ) /
              cycleSummaries.length;
    final prHits = cycleSummaries.fold<int>(
      0,
      (prev, summary) => prev + summary.achievedPrExerciseIds.length,
    );
    final currentWeekVolume = cycleSummaries.fold<double>(0, (prev, summary) {
      final weekNumber =
          ((summary.completedAt.difference(plan.startDate).inDays) ~/ 7) + 1;
      if (weekNumber != plan.currentWeek) return prev;
      return prev + summary.totalVolume;
    });
    final trailing = cycleSummaries.reversed.take(2).toList();
    final leading = cycleSummaries.length > 2
        ? cycleSummaries.sublist(
            cycleSummaries.length > 4 ? cycleSummaries.length - 4 : 0,
            cycleSummaries.length - 2,
          )
        : <WorkoutSummaryModel>[];
    final trailingAvg = trailing.isEmpty
        ? 0.0
        : trailing.fold<double>(0, (prev, item) => prev + item.totalVolume) /
              trailing.length;
    final leadingAvg = leading.isEmpty
        ? 0.0
        : leading.fold<double>(0, (prev, item) => prev + item.totalVolume) /
              leading.length;
    final trendPercent = leadingAvg == 0
        ? (trailingAvg > 0 ? 1.0 : 0.0)
        : (trailingAvg - leadingAvg) / leadingAvg;

    return _CycleInsights(
      weekLabel: 'Semana ${plan.currentWeek}/${plan.totalWeeks}',
      mesocycleLabel: currentMesocycle.isEmpty
          ? 'Sin mesociclo'
          : currentMesocycle.first.name,
      adherenceLabel: plan.adherenceScore >= 1.05
          ? 'Por delante'
          : plan.adherenceScore >= 0.85
          ? 'En ritmo'
          : 'Recuperar ritmo',
      focusSummary: currentMesocycle.isEmpty
          ? plan.latestRecommendation
          : '${currentMesocycle.first.focus} · ${plan.latestRecommendation}',
      sessionsCompleted: plan.completedSessionCount,
      sessionsTarget: plan.totalWeeks * plan.expectedSessionsPerWeek,
      progressRatio:
          (plan.completedSessionCount /
                  (plan.totalWeeks * plan.expectedSessionsPerWeek))
              .clamp(0.0, 1.0),
      avgCompletionRate: avgCompletionRate * 100,
      prHits: prHits,
      currentWeekVolume: currentWeekVolume,
      volumeTrendLabel: trendPercent > 0.08
          ? 'subiendo'
          : trendPercent < -0.08
          ? 'bajando'
          : 'estable',
      nextDeloadLabel: nextDeload.isEmpty
          ? 'No hay descarga próxima registrada en este bloque.'
          : 'Próxima descarga planificada: semana ${nextDeload.first.weekNumber}.',
    );
  }
}

class _CycleComparisons {
  final List<_MicrocycleComparison> microcycles;
  final List<_MesocycleComparison> mesocycles;

  const _CycleComparisons({
    required this.microcycles,
    required this.mesocycles,
  });

  factory _CycleComparisons.from(
    TrainingCyclePlan plan,
    List<WorkoutSummaryModel> summaries,
  ) {
    final cycleSummaries =
        summaries
            .where(
              (summary) =>
                  !summary.completedAt.isBefore(plan.startDate) &&
                  !summary.completedAt.isAfter(plan.endDate),
            )
            .toList()
          ..sort((a, b) => a.completedAt.compareTo(b.completedAt));

    final microcycles = <_MicrocycleComparison>[];
    double? previousWeekVolume;
    for (final microcycle in plan.microcycles) {
      final weekSummaries = cycleSummaries.where((summary) {
        final week = _weekNumberFor(plan, summary.completedAt);
        return week == microcycle.weekNumber;
      }).toList();
      final volume = weekSummaries.fold<double>(
        0,
        (prev, item) => prev + item.totalVolume,
      );
      final avgCompletion = weekSummaries.isEmpty
          ? 0.0
          : weekSummaries.fold<double>(
                  0,
                  (prev, item) => prev + item.completionRate,
                ) /
                weekSummaries.length;
      final prHits = weekSummaries.fold<int>(
        0,
        (prev, item) => prev + item.achievedPrExerciseIds.length,
      );
      final delta = previousWeekVolume == null || previousWeekVolume == 0
          ? 0.0
          : (volume - previousWeekVolume) / previousWeekVolume;
      final statusLabel =
          plan.completedMicrocycles.contains(microcycle.weekNumber)
          ? 'Cerrado'
          : plan.currentWeek == microcycle.weekNumber
          ? 'Actual'
          : microcycle.weekNumber > plan.currentWeek
          ? 'Pendiente'
          : 'Abierto';

      microcycles.add(
        _MicrocycleComparison(
          label: microcycle.name,
          summary: microcycle.objectiveSummary,
          sessions: weekSummaries.length,
          avgCompletion: avgCompletion * 100,
          volume: volume,
          prHits: prHits,
          deltaLabel: delta > 0.08
              ? 'Volumen +${(delta * 100).toStringAsFixed(0)}%'
              : delta < -0.08
              ? 'Volumen ${(delta * 100).toStringAsFixed(0)}%'
              : 'Volumen estable',
          statusLabel: statusLabel,
        ),
      );
      previousWeekVolume = volume > 0 ? volume : previousWeekVolume;
    }

    final mesocycles = <_MesocycleComparison>[];
    _MesocycleComparison? previousMesocycle;
    for (final mesocycle in plan.mesocycles) {
      final phaseSummaries = cycleSummaries.where((summary) {
        final week = _weekNumberFor(plan, summary.completedAt);
        return week >= mesocycle.startWeek && week <= mesocycle.endWeek;
      }).toList();
      final volume = phaseSummaries.fold<double>(
        0,
        (prev, item) => prev + item.totalVolume,
      );
      final avgCompletion = phaseSummaries.isEmpty
          ? 0.0
          : phaseSummaries.fold<double>(
                  0,
                  (prev, item) => prev + item.completionRate,
                ) /
                phaseSummaries.length;
      final prHits = phaseSummaries.fold<int>(
        0,
        (prev, item) => prev + item.achievedPrExerciseIds.length,
      );
      final comparisonLabel = previousMesocycle == null
          ? 'Primer bloque registrado del ciclo.'
          : _buildMesocycleComparisonLabel(
              previousMesocycle,
              volume,
              avgCompletion,
            );
      final isCurrent =
          plan.currentWeek >= mesocycle.startWeek &&
          plan.currentWeek <= mesocycle.endWeek;
      final isCompleted = plan.completedMicrocycles.contains(mesocycle.endWeek);

      final current = _MesocycleComparison(
        label: mesocycle.name,
        focus:
            '${mesocycle.focus} · semanas ${mesocycle.startWeek}-${mesocycle.endWeek}',
        sessions: phaseSummaries.length,
        avgCompletion: avgCompletion * 100,
        volume: volume,
        prHits: prHits,
        phaseState: isCompleted
            ? 'Completado'
            : isCurrent
            ? 'Actual'
            : 'Pendiente',
        comparisonLabel: comparisonLabel,
      );
      mesocycles.add(current);
      previousMesocycle = current;
    }

    return _CycleComparisons(microcycles: microcycles, mesocycles: mesocycles);
  }

  static int _weekNumberFor(TrainingCyclePlan plan, DateTime date) {
    final normalizedStart = DateTime(
      plan.startDate.year,
      plan.startDate.month,
      plan.startDate.day,
    );
    final normalizedDate = DateTime(date.year, date.month, date.day);
    return ((normalizedDate.difference(normalizedStart).inDays) ~/ 7) + 1;
  }

  static String _buildMesocycleComparisonLabel(
    _MesocycleComparison previous,
    double volume,
    double avgCompletion,
  ) {
    final volumeDelta = previous.volume == 0
        ? 0.0
        : (volume - previous.volume) / previous.volume;
    final completionDelta = avgCompletion - previous.avgCompletion;

    final volumeText = volumeDelta > 0.08
        ? 'más volumen'
        : volumeDelta < -0.08
        ? 'menos volumen'
        : 'volumen similar';
    final completionText = completionDelta > 6
        ? 'mejor cumplimiento'
        : completionDelta < -6
        ? 'menor cumplimiento'
        : 'cumplimiento estable';
    return 'Vs. bloque anterior: $volumeText y $completionText.';
  }
}

class _MicrocycleComparison {
  final String label;
  final String summary;
  final int sessions;
  final double avgCompletion;
  final double volume;
  final int prHits;
  final String deltaLabel;
  final String statusLabel;

  const _MicrocycleComparison({
    required this.label,
    required this.summary,
    required this.sessions,
    required this.avgCompletion,
    required this.volume,
    required this.prHits,
    required this.deltaLabel,
    required this.statusLabel,
  });
}

class _MesocycleComparison {
  final String label;
  final String focus;
  final int sessions;
  final double avgCompletion;
  final double volume;
  final int prHits;
  final String phaseState;
  final String comparisonLabel;

  const _MesocycleComparison({
    required this.label,
    required this.focus,
    required this.sessions,
    required this.avgCompletion,
    required this.volume,
    required this.prHits,
    required this.phaseState,
    required this.comparisonLabel,
  });
}

class _DailyVolume {
  final String label;
  final double value;

  _DailyVolume(this.label, this.value);
}

class _TopExerciseAccumulator {
  final String name;
  int sets = 0;
  double volume = 0;
  double bestWeight = 0;
  double firstWeight = 0;
  final Set<String> sessions = {};

  _TopExerciseAccumulator({required this.name});
}

class _TopExercise {
  final int rank;
  final String name;
  final int sets;
  final double volume;
  final double bestWeight;
  final int sessions;

  _TopExercise({
    required this.rank,
    required this.name,
    required this.sets,
    required this.volume,
    required this.bestWeight,
    required this.sessions,
  });
}

class _PersonalRecord {
  final String name;
  final double trendKg;
  final String summary;

  _PersonalRecord({
    required this.name,
    required this.trendKg,
    required this.summary,
  });
}
