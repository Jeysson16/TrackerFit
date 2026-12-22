import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/local_storage_service.dart';
import '../../services/training_progress_service.dart';
import '../screens/workouts_stats_screen.dart';
import 'exercise_evidence_sheet.dart';

class TrainingProgressWidget extends ConsumerWidget {
  const TrainingProgressWidget({super.key});

  static const _heroDark = Color(0xFF19152B);
  static const _accentPurple = Color(0xFF5B48B8);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(trainingProgressServiceProvider).getSummaries();
    final evidences = ref
        .watch(localStorageProvider)
        .getAllExerciseEvidence()
        .map(ExerciseEvidenceRecord.fromJson)
        .toList();

    final now = DateUtils.dateOnly(DateTime.now());
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final weekAgo = now.subtract(const Duration(days: 6));

    final recent7 = summaries
        .where((s) => !DateUtils.dateOnly(s.completedAt).isBefore(weekAgo))
        .toList();
    final totalSets7 = recent7.fold<int>(0, (sum, s) => sum + s.completedSets);

    final setsByWeekday = List<int>.filled(7, 0);
    for (final s in summaries) {
      final d = DateUtils.dateOnly(s.completedAt);
      final diff = d.difference(monday).inDays;
      if (diff >= 0 && diff < 7) {
        setsByWeekday[diff] += s.completedSets;
      }
    }
    final maxSets = setsByWeekday.fold<int>(0, (m, v) => v > m ? v : m);
    const dayLabels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

    final scoredEvidences = evidences
        .where((e) => e.formScore != null)
        .toList();
    final avgForm = scoredEvidences.isEmpty
        ? null
        : scoredEvidences.fold<double>(0, (sum, e) => sum + e.formScore!) /
              scoredEvidences.length;

    void openStats(int tab) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WorkoutsStatsScreen(initialTab: tab),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE7E4F3)),
        boxShadow: [
          BoxShadow(
            color: _heroDark.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 16,
                backgroundColor: Color(0xFFEDE9FE),
                child: Icon(
                  Icons.insights_rounded,
                  color: _accentPurple,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Tu progreso semanal',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _heroDark,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => openStats(0),
                child: const Text('Ver todo'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _kpiTile(
                  'Sesiones 7d',
                  '${recent7.length}',
                  const Color(0xFFF3F0FF),
                  _accentPurple,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpiTile(
                  'Series 7d',
                  '$totalSets7',
                  const Color(0xFFECFDF5),
                  const Color(0xFF15803D),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpiTile(
                  avgForm != null ? 'Técnica IA' : 'Evidencias',
                  avgForm != null
                      ? '${avgForm.toStringAsFixed(1)}/10'
                      : '${evidences.length}',
                  const Color(0xFFE0F2FE),
                  const Color(0xFF0369A1),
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
                          height: maxSets == 0
                              ? 6
                              : ((setsByWeekday[i] / maxSets) * 34).clamp(
                                  6.0,
                                  34.0,
                                ),
                          decoration: BoxDecoration(
                            color: setsByWeekday[i] > 0
                                ? _accentPurple
                                : const Color(0xFFECEAF5),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          dayLabels[i],
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: i == now.weekday - 1
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: i == now.weekday - 1
                                ? _heroDark
                                : Colors.grey.shade600,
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
                    foregroundColor: _heroDark,
                    side: const BorderSide(color: Color(0xFFE2DFF0)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => openStats(1),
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
                    backgroundColor: const Color(0xFFF3F0FF),
                    foregroundColor: _accentPurple,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => openStats(2),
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

  Widget _kpiTile(String label, String value, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: fg,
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
              color: fg.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}
