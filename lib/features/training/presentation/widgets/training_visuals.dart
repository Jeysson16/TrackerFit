import 'package:flutter/material.dart';

import '../../models/exercise_model.dart';
import '../../models/sport_model.dart';
import '../../models/workout_day_model.dart';

/// Paleta moderna unificada para el módulo de entrenamiento.
class TrainingTheme {
  static const bgCanvas = Color(0xFFF6F5FA);
  static const surface = Colors.white;
  static const surfaceSoft = Color(0xFFFAF9FE);
  static const heroDark = Color(0xFF19152B);
  static const heroMid = Color(0xFF332959);
  static const accentPurple = Color(0xFF5B48B8);
  static const accentLavender = Color(0xFFCFC6FF);
  static const accentSoft = Color(0xFFF0EEFC);
  static const borderSoft = Color(0xFFE6E2F5);
  static const textPrimary = Color(0xFF1E1B30);
  static const textSecondary = Color(0xFF6B6580);
}

class SportVisual {
  const SportVisual({
    required this.icon,
    required this.color,
    required this.softBg,
    required this.gradient,
  });

  final IconData icon;
  final Color color;
  final Color softBg;
  final List<Color> gradient;
}

SportVisual sportVisualFor({SportModel? sport, String? sportId, String? name}) {
  final id = (sport?.id ?? sportId ?? '').toLowerCase();
  final iconName = (sport?.iconName ?? '').toLowerCase();
  final label = (sport?.name ?? name ?? '').toLowerCase();

  if (id.contains('calisthenics') ||
      iconName.contains('accessibility') ||
      label.contains('calistenia')) {
    return const SportVisual(
      icon: Icons.accessibility_new_rounded,
      color: Color(0xFF6D28D9),
      softBg: Color(0xFFF3E8FF),
      gradient: [Color(0xFF2E1065), Color(0xFF6D28D9)],
    );
  }
  if (id.contains('boxing') || label.contains('box')) {
    return const SportVisual(
      icon: Icons.sports_mma_rounded,
      color: Color(0xFFDC2626),
      softBg: Color(0xFFFEE2E2),
      gradient: [Color(0xFF450A0A), Color(0xFFB91C1C)],
    );
  }
  if (id.contains('karate') || label.contains('karate')) {
    return const SportVisual(
      icon: Icons.sports_martial_arts_rounded,
      color: Color(0xFFD97706),
      softBg: Color(0xFFFEF3C7),
      gradient: [Color(0xFF451A03), Color(0xFFB45309)],
    );
  }
  if (id.contains('judo') || label.contains('judo')) {
    return const SportVisual(
      icon: Icons.sports_kabaddi_rounded,
      color: Color(0xFF0284C7),
      softBg: Color(0xFFE0F2FE),
      gradient: [Color(0xFF0C4A6E), Color(0xFF0369A1)],
    );
  }
  if (id.contains('running') ||
      iconName.contains('run') ||
      label.contains('run') ||
      label.contains('correr')) {
    return const SportVisual(
      icon: Icons.directions_run_rounded,
      color: Color(0xFF059669),
      softBg: Color(0xFFD1FAE5),
      gradient: [Color(0xFF064E3B), Color(0xFF047857)],
    );
  }
  if (id.contains('hybrid') ||
      iconName.contains('bolt') ||
      label.contains('híbrido') ||
      label.contains('hibrido')) {
    return const SportVisual(
      icon: Icons.bolt_rounded,
      color: Color(0xFFEA580C),
      softBg: Color(0xFFFFEDD5),
      gradient: [Color(0xFF431407), Color(0xFFC2410C)],
    );
  }
  if (id.contains('office') ||
      iconName.contains('self_improvement') ||
      label.contains('movilidad') ||
      label.contains('yoga')) {
    return const SportVisual(
      icon: Icons.self_improvement_rounded,
      color: Color(0xFF0D9488),
      softBg: Color(0xFFCCFBF1),
      gradient: [Color(0xFF134E4A), Color(0xFF0F766E)],
    );
  }
  if (id.contains('gym') ||
      iconName.contains('fitness') ||
      label.contains('gimnasio') ||
      label.contains('fuerza')) {
    return const SportVisual(
      icon: Icons.fitness_center_rounded,
      color: Color(0xFF5B48B8),
      softBg: Color(0xFFF0EEFC),
      gradient: [Color(0xFF1E1B4B), Color(0xFF4F46E5)],
    );
  }
  return const SportVisual(
    icon: Icons.sports_score_rounded,
    color: TrainingTheme.accentPurple,
    softBg: TrainingTheme.accentSoft,
    gradient: [TrainingTheme.heroDark, TrainingTheme.heroMid],
  );
}

class ExerciseVisual {
  const ExerciseVisual({
    required this.icon,
    required this.accent,
    required this.gradient,
    required this.categoryLabel,
  });

  final IconData icon;
  final Color accent;
  final List<Color> gradient;
  final String categoryLabel;
}

ExerciseVisual exerciseVisualFor(ExerciseModel exercise) {
  final text =
      '${exercise.name} ${exercise.sportId} ${exercise.primaryMuscles.join(' ')} ${exercise.trainingTypes.join(' ')}'
          .toLowerCase();

  if (text.contains('karate') ||
      text.contains('kihon') ||
      text.contains('kata') ||
      text.contains('kumite') ||
      text.contains('geri') ||
      text.contains('zuki')) {
    return const ExerciseVisual(
      icon: Icons.sports_martial_arts_rounded,
      accent: Color(0xFFFBBF24),
      gradient: [Color(0xFF2B1C0E), Color(0xFF78350F)],
      categoryLabel: 'Karate',
    );
  }
  if (text.contains('judo') ||
      text.contains('uchikomi') ||
      text.contains('nagekomi') ||
      text.contains('randori') ||
      text.contains('newaza') ||
      text.contains('gatame') ||
      text.contains('osoto') ||
      text.contains('shrimp') ||
      text.contains('grip')) {
    return const ExerciseVisual(
      icon: Icons.sports_kabaddi_rounded,
      accent: Color(0xFF38BDF8),
      gradient: [Color(0xFF0C2340), Color(0xFF0369A1)],
      categoryLabel: 'Judo',
    );
  }
  if (text.contains('box') ||
      text.contains('mitt') ||
      text.contains('footwork') ||
      text.contains('stance')) {
    return const ExerciseVisual(
      icon: Icons.sports_mma_rounded,
      accent: Color(0xFFF87171),
      gradient: [Color(0xFF2E1014), Color(0xFF991B1B)],
      categoryLabel: 'Boxeo',
    );
  }
  if (text.contains('run') ||
      text.contains('stride') ||
      text.contains('rodaje') ||
      text.contains('sprint') ||
      text.contains('cardio')) {
    return const ExerciseVisual(
      icon: Icons.directions_run_rounded,
      accent: Color(0xFF34D399),
      gradient: [Color(0xFF0B2922), Color(0xFF047857)],
      categoryLabel: 'Cardio',
    );
  }
  if (text.contains('mobility') ||
      text.contains('stretch') ||
      text.contains('movilidad') ||
      text.contains('wall_slide') ||
      text.contains('wall slide')) {
    return const ExerciseVisual(
      icon: Icons.self_improvement_rounded,
      accent: Color(0xFF2DD4BF),
      gradient: [Color(0xFF0F2929), Color(0xFF0F766E)],
      categoryLabel: 'Movilidad',
    );
  }
  if (text.contains('calisthenics') ||
      text.contains('cal_') ||
      text.contains('pull') ||
      text.contains('push') ||
      text.contains('dip') ||
      text.contains('hang') ||
      text.contains('planche')) {
    return const ExerciseVisual(
      icon: Icons.accessibility_new_rounded,
      accent: Color(0xFFC4B5FD),
      gradient: [Color(0xFF1F1638), Color(0xFF5B21B6)],
      categoryLabel: 'Calistenia',
    );
  }
  if (text.contains('squat') ||
      text.contains('lunge') ||
      text.contains('leg') ||
      text.contains('pierna') ||
      text.contains('quad') ||
      text.contains('glute') ||
      text.contains('hip') ||
      text.contains('calf') ||
      text.contains('sled')) {
    return const ExerciseVisual(
      icon: Icons.directions_walk_rounded,
      accent: Color(0xFFA78BFA),
      gradient: [Color(0xFF1E1B3A), Color(0xFF4338CA)],
      categoryLabel: 'Tren inferior',
    );
  }
  if (text.contains('core') ||
      text.contains('abs') ||
      text.contains('plank') ||
      text.contains('crunch')) {
    return const ExerciseVisual(
      icon: Icons.shield_outlined,
      accent: Color(0xFFFB923C),
      gradient: [Color(0xFF2C1810), Color(0xFF9A3412)],
      categoryLabel: 'Core',
    );
  }
  return const ExerciseVisual(
    icon: Icons.fitness_center_rounded,
    accent: Color(0xFFCFC6FF),
    gradient: [Color(0xFF1F1B2E), Color(0xFF483A7A)],
    categoryLabel: 'Fuerza',
  );
}

/// Tira visual de los 7 días de la semana para previsualizar plantillas/rutinas.
class WeekDaysIndicator extends StatelessWidget {
  const WeekDaysIndicator({
    super.key,
    required this.days,
    this.activeColor = TrainingTheme.accentPurple,
  });

  final List<WorkoutDayModel> days;
  final Color activeColor;

  static const _labels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final activeWeekdays = days
        .where((d) => !d.isRestDay && d.weekday != null)
        .map((d) => d.weekday!)
        .toSet();
    final fallbackCount = activeWeekdays.isEmpty
        ? days.where((d) => !d.isRestDay).length
        : 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(7, (index) {
        final weekday = index + 1;
        final isActive = activeWeekdays.isNotEmpty
            ? activeWeekdays.contains(weekday)
            : index < fallbackCount;
        return Container(
          width: 22,
          height: 22,
          margin: const EdgeInsets.only(right: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isActive ? activeColor : const Color(0xFFF1EFF9),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            _labels[index],
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: isActive ? Colors.white : const Color(0xFF9B95B0),
            ),
          ),
        );
      }),
    );
  }
}
