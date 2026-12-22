import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/training_progress_models.dart';
import '../../repositories/seed_data.dart';
import '../../repositories/training_repository.dart';

class WorkoutCompleteScreen extends ConsumerWidget {
  final WorkoutCompletionResult result;

  const WorkoutCompleteScreen({super.key, required this.result});

  static const _bgCanvas = Color(0xFFF4F3FA);
  static const _heroDark = Color(0xFF19152B);
  static const _heroMid = Color(0xFF2E2450);
  static const _accentLavender = Color(0xFFCFC6FF);
  static const _accentPurple = Color(0xFF5B48B8);

  Map<String, String> _exerciseNames(WidgetRef ref) {
    final names = <String, String>{};
    for (final ex in buildInitialTrainingSeedBundle().exercises) {
      names[ex.id] = ex.name;
    }
    try {
      for (final ex in ref.read(trainingRepositoryProvider).getExercises()) {
        names[ex.id] = ex.name;
      }
    } catch (_) {
    }
    return names;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final namesById = _exerciseNames(ref);
    final summary = result.summary;
    final completionPct = summary.totalSets == 0
        ? 100
        : ((summary.completedSets / summary.totalSets) * 100).round().clamp(
            0,
            100,
          );

    return Scaffold(
      backgroundColor: _bgCanvas,
      body: Column(
        children: [
          _buildHeroHeader(context, summary, completionPct),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                if (result.achievedRecords.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 10),
                    child: Text(
                      'Nuevas marcas personales',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _heroDark,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 126,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: result.achievedRecords.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final record = result.achievedRecords[index];
                        final exName =
                            namesById[record.exerciseId] ?? record.exerciseId;
                        final valueLabel = record.bestWeight > 0
                            ? '${record.bestWeight.toStringAsFixed(record.bestWeight % 1 == 0 ? 0 : 1)} kg'
                            : '${record.bestReps} reps';
                        return _buildRecordCard(
                          exerciseName: exName,
                          value: valueLabel,
                          subtitle: record.bestWeight > 0
                              ? 'Mejor carga'
                              : 'Mejor serie',
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                _buildCycleCard(),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () =>
                      Navigator.popUntil(context, (route) => route.isFirst),
                  style: FilledButton.styleFrom(
                    backgroundColor: _heroDark,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  icon: const Icon(Icons.home_rounded, size: 20),
                  label: const Text('Volver a Entrenamiento'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroHeader(
    BuildContext context,
    WorkoutSummaryModel summary,
    int completionPct,
  ) {
    final hasVolume = summary.totalVolume > 0;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_heroDark, _heroMid],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF16A34A).withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: const Color(0xFF4ADE80).withValues(alpha: 0.5),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          color: Color(0xFF4ADE80),
                          size: 16,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Sesión completada',
                          style: TextStyle(
                            color: Color(0xFFBBF7D0),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Cerrar',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.12),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () =>
                        Navigator.popUntil(context, (route) => route.isFirst),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                '¡Buen trabajo!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${summary.totalExercises} ejercicios · ${summary.completedSets} de ${summary.totalSets} series completadas',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.74),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _heroMetric(
                      label: 'Cumplimiento',
                      value: '$completionPct%',
                      icon: const Icon(
                        Icons.verified_rounded,
                        color: Color(0xFF4ADE80),
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _heroMetric(
                      label: 'Series',
                      value: '${summary.completedSets}/${summary.totalSets}',
                      icon: const Icon(
                        Icons.fitness_center_rounded,
                        color: _accentLavender,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _heroMetric(
                      label: hasVolume ? 'Volumen' : 'Ejercicios',
                      value: hasVolume
                          ? '${summary.totalVolume.toStringAsFixed(0)} kg'
                          : '${summary.totalExercises}',
                      icon: Icon(
                        hasVolume
                            ? Icons.bolt_rounded
                            : Icons.format_list_numbered_rounded,
                        color: const Color(0xFFFBBF24),
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroMetric({
    required String label,
    required String value,
    required Widget icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          icon,
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordCard({
    required String exerciseName,
    required String value,
    required String subtitle,
  }) {
    return Container(
      width: 168,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7E4F3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: Color(0xFFFEF3C7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  color: Color(0xFFD97706),
                  size: 18,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDE9FE),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: _accentPurple,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            exerciseName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: _heroDark,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCycleCard() {
    return Container(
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
                radius: 16,
                backgroundColor: Color(0xFFEDE9FE),
                child: Icon(
                  Icons.trending_up_rounded,
                  color: _accentPurple,
                  size: 18,
                ),
              ),
              SizedBox(width: 10),
              Text(
                'Ajuste del ciclo',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _heroDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            result.recommendation,
            style: TextStyle(
              color: Colors.grey.shade800,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _cycleMetricPill(
                  label: 'Próxima semana',
                  value: 'Semana ${result.nextSuggestedWeek}',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _cycleMetricPill(
                  label: 'Adherencia',
                  value: '${(result.adherenceScore * 100).toStringAsFixed(0)}%',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cycleMetricPill({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F3FA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _heroDark,
            ),
          ),
        ],
      ),
    );
  }
}
