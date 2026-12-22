import 'package:flutter/material.dart';

import '../../../../core/services/health_connect_service.dart';
import '../../../home/presentation/widgets/cover_panel.dart';

class TrainedSessionEntry {
  const TrainedSessionEntry({
    required this.title,
    this.durationMinutes = 0,
    this.completedSets = 0,
    this.caloriesBurned,
    this.sourceLabel,
  });

  final String title;
  final int durationMinutes;
  final int completedSets;
  final double? caloriesBurned;
  final String? sourceLabel;
}

class ScheduledRoutineSummary {
  const ScheduledRoutineSummary({
    required this.routineId,
    required this.routineName,
    required this.sportNames,
    required this.sessionTitle,
    required this.exerciseCount,
    required this.isRestDay,
    this.primaryActionLabel,
    this.onPrimaryAction,
  });

  final String routineId;
  final String routineName;
  final List<String> sportNames;
  final String sessionTitle;
  final int exerciseCount;
  final bool isRestDay;
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;
}

class DailyTrainingHeroPanel extends StatefulWidget {
  const DailyTrainingHeroPanel({
    super.key,
    required this.dayName,
    this.weekLabel,
    required this.scheduledRoutines,
    required this.trainedSessions,
    this.healthSnapshot,
    this.isHealthConnected = false,
    this.caloriesGoal = 500,
    this.stepsGoal = 8000,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.onOpenHealthSync,
  });

  final String dayName;
  final String? weekLabel;
  final List<ScheduledRoutineSummary> scheduledRoutines;
  final List<TrainedSessionEntry> trainedSessions;
  final HealthDailySnapshot? healthSnapshot;
  final bool isHealthConnected;
  final double caloriesGoal;
  final int stepsGoal;
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;
  final VoidCallback? onOpenHealthSync;

  @override
  State<DailyTrainingHeroPanel> createState() => _DailyTrainingHeroPanelState();
}

class _DailyTrainingHeroPanelState extends State<DailyTrainingHeroPanel> {
  static const _accent = Color(0xFFCFC6FF);
  static const _darkInk = Color(0xFF222038);
  static const _mutedText = Color(0xFFDCD9EC);
  static const _trackBg = Color(0xFF393458);

  int _selectedTab = 0;
  int _routineSlideIndex = 0;
  final PageController _slideController = PageController();

  @override
  void dispose() {
    _slideController.dispose();
    super.dispose();
  }

  double get _totalCaloriesBurned {
    final fitKcal = widget.healthSnapshot?.activeCaloriesKcal ?? 0;
    if (fitKcal > 0) return fitKcal;
    return widget.trainedSessions.fold<double>(
      0,
      (acc, item) =>
          acc +
          (item.caloriesBurned ??
              (item.durationMinutes > 0
                  ? item.durationMinutes * 6.0
                  : item.completedSets * 8.0)),
    );
  }

  int get _steps => widget.healthSnapshot?.steps ?? 0;
  double get _distanceKm => widget.healthSnapshot?.distanceKm ?? 0;
  double get _sleepHours => widget.healthSnapshot?.sleepHours ?? 0;
  double? get _avgHr => widget.healthSnapshot?.avgHeartRateBpm;

  int get _totalTrainedMinutes => widget.trainedSessions.fold<int>(
    0,
    (acc, item) => acc + item.durationMinutes,
  );

  int get _totalCompletedSets => widget.trainedSessions.fold<int>(
    0,
    (acc, item) => acc + item.completedSets,
  );

  String _formatStepsCompact(int steps) {
    if (steps >= 1000) {
      return '${(steps / 1000).toStringAsFixed(1)}k';
    }
    return '$steps';
  }

  String _formatInt(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final posFromEnd = s.length - i;
      if (i > 0 && posFromEnd % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final activeScheduled = widget.scheduledRoutines
        .where((r) => !r.isRestDay)
        .toList();
    final trainedCount = widget.trainedSessions.length;
    final kcal = _totalCaloriesBurned;
    final steps = _steps;

    final workoutCompact = trainedCount > 0
        ? '$trainedCount ${trainedCount == 1 ? 'hecho' : 'hechos'}'
        : activeScheduled.isNotEmpty
        ? '${activeScheduled.length} hoy'
        : 'Descanso';

    final activityCompact = _distanceKm > 0
        ? '${_distanceKm.toStringAsFixed(1)} km'
        : _sleepHours > 0
        ? '${_sleepHours.toStringAsFixed(1)} h'
        : _totalTrainedMinutes > 0
        ? '$_totalTrainedMinutes min'
        : 'Fit';

    final tabs = [
      ('Entreno', workoutCompact),
      ('Calorías', '${kcal.round()} kcal'),
      ('Pasos', _formatStepsCompact(steps)),
      ('Actividad', activityCompact),
    ];

    return CoverPanel(
      training: true,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: KeyedSubtree(
              key: ValueKey(_selectedTab),
              child: switch (_selectedTab) {
                0 => _buildWorkoutTab(activeScheduled),
                1 => _buildCaloriesTab(kcal),
                2 => _buildStepsTab(steps),
                _ => _buildActivityTab(),
              },
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                for (final (index, tab) in tabs.indexed)
                  Expanded(
                    child: _TrainingSegmentTab(
                      label: tab.$1,
                      compactValue: tab.$2,
                      selected: _selectedTab == index,
                      accent: _accent,
                      darkInk: _darkInk,
                      onTap: () => setState(() => _selectedTab = index),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _shortenTitle(String raw) {
    final trimmed = raw.trim();
    final paren = trimmed.indexOf('(');
    if (paren > 6) {
      return trimmed.substring(0, paren).trim();
    }
    return trimmed;
  }

  Widget _buildWorkoutTab(List<ScheduledRoutineSummary> activeScheduled) {
    final trained = widget.trainedSessions;
    final hasTrained = trained.isNotEmpty;
    final routines = widget.scheduledRoutines;

    if (routines.length > 1) {
      final safeIndex = _routineSlideIndex.clamp(0, routines.length - 1);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 76,
            child: PageView.builder(
              controller: _slideController,
              itemCount: routines.length,
              onPageChanged: (index) =>
                  setState(() => _routineSlideIndex = index),
              itemBuilder: (context, index) => _buildSingleRoutineSlide(
                routine: routines[index],
                trained: trained,
                slideNumber: index + 1,
                totalSlides: routines.length,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < routines.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 5,
                  width: safeIndex == i ? 16 : 5,
                  decoration: BoxDecoration(
                    color: safeIndex == i
                        ? _accent
                        : Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
            ],
          ),
        ],
      );
    }

    if (routines.length == 1) {
      return _buildSingleRoutineSlide(
        routine: routines.first,
        trained: trained,
        slideNumber: 1,
        totalSlides: 1,
      );
    }

    final headerLabel = widget.weekLabel != null
        ? '${widget.dayName} · ${widget.weekLabel}'
        : widget.dayName;

    final badgeText = hasTrained
        ? '${trained.length} ${trained.length == 1 ? 'entrenado' : 'entrenados'}'
        : 'Sin plan';

    final heroTitle = _shortenTitle(
      hasTrained
          ? (trained.length == 1
                ? trained.first.title
                : '${trained.length} sesiones completadas')
          : 'Sin rutinas activas',
    );

    final subtitleText = hasTrained
        ? (trained.length == 1
              ? [
                  'Completado',
                  if (trained.first.completedSets > 0)
                    '${trained.first.completedSets} series',
                  if (trained.first.durationMinutes > 0)
                    '${trained.first.durationMinutes} min',
                  if (trained.first.caloriesBurned != null &&
                      trained.first.caloriesBurned! > 0)
                    '${trained.first.caloriesBurned!.round()} kcal',
                ].join(' · ')
              : trained
                    .take(2)
                    .map((item) => _shortenTitle(item.title))
                    .join(' + '))
        : 'Agrega uno o más deportes para empezar';

    return _buildWorkoutSlideBody(
      headerLabel: headerLabel,
      heroTitle: heroTitle,
      subtitleText: subtitleText,
      actionLabel: widget.primaryActionLabel,
      onAction: widget.onPrimaryAction,
      fallbackBadge: badgeText,
      isTrained: hasTrained,
    );
  }

  Widget _buildSingleRoutineSlide({
    required ScheduledRoutineSummary routine,
    required List<TrainedSessionEntry> trained,
    required int slideNumber,
    required int totalSlides,
  }) {
    final sportLabel = routine.sportNames.isNotEmpty
        ? routine.sportNames.join(' + ')
        : 'Entrenamiento';
    final headerLabel = [
      widget.dayName,
      sportLabel,
      if (totalSlides > 1) '$slideNumber/$totalSlides',
    ].join(' · ');

    final matchedTrained = trained.where((t) {
      final tLower = t.title.toLowerCase();
      final rLower = _shortenTitle(routine.routineName).toLowerCase();
      final sLower = _shortenTitle(routine.sessionTitle).toLowerCase();
      return tLower.contains(sLower) ||
          sLower.contains(tLower) ||
          tLower.contains(rLower);
    }).toList();
    final isTrained = matchedTrained.isNotEmpty;

    final heroTitle = _shortenTitle(
      isTrained
          ? matchedTrained.first.title
          : routine.isRestDay
          ? routine.routineName
          : routine.sessionTitle,
    );

    final subtitleText = isTrained
        ? [
            'Completado',
            if (matchedTrained.first.completedSets > 0)
              '${matchedTrained.first.completedSets} series',
            if (matchedTrained.first.durationMinutes > 0)
              '${matchedTrained.first.durationMinutes} min',
            if (matchedTrained.first.caloriesBurned != null &&
                matchedTrained.first.caloriesBurned! > 0)
              '${matchedTrained.first.caloriesBurned!.round()} kcal',
          ].join(' · ')
        : routine.isRestDay
        ? 'Descanso hoy'
        : [
            _shortenTitle(routine.routineName),
            if (routine.exerciseCount > 0) '${routine.exerciseCount} ejercicios',
          ].join(' · ');

    return _buildWorkoutSlideBody(
      headerLabel: headerLabel,
      heroTitle: heroTitle,
      subtitleText: subtitleText,
      actionLabel: routine.primaryActionLabel ?? widget.primaryActionLabel,
      onAction: routine.onPrimaryAction ?? widget.onPrimaryAction,
      fallbackBadge: isTrained
          ? 'Completado'
          : routine.isRestDay
          ? 'Descanso'
          : 'Programado',
      isTrained: isTrained,
    );
  }

  Widget _buildWorkoutSlideBody({
    required String headerLabel,
    required String heroTitle,
    required String subtitleText,
    required String? actionLabel,
    required VoidCallback? onAction,
    required String fallbackBadge,
    required bool isTrained,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                headerLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (onAction != null && actionLabel != null)
              Material(
                color: _accent,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onAction,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.play_arrow_rounded,
                          size: 15,
                          color: _darkInk,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          actionLabel,
                          style: const TextStyle(
                            color: _darkInk,
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: isTrained
                      ? const Color(0xFF4ADE80).withValues(alpha: 0.18)
                      : Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  fallbackBadge,
                  style: TextStyle(
                    color: isTrained ? const Color(0xFF86EFAC) : _accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          heroTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 21,
            height: 1.15,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitleText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: _mutedText,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildCaloriesTab(double kcal) {
    final goal = widget.caloriesGoal;
    final ratio = goal <= 0 ? 0.0 : (kcal / goal).clamp(0.0, 1.0).toDouble();
    final pct = goal <= 0 ? 0 : ((kcal / goal) * 100).round();
    final hasFitKcal = (widget.healthSnapshot?.activeCaloriesKcal ?? 0) > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Calorías gastadas del día',
                style: TextStyle(
                  color: _mutedText,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$pct%',
                style: const TextStyle(
                  color: _accent,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  TextSpan(
                    text: '${kcal.round()}',
                    style: const TextStyle(
                      fontSize: 30,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.2,
                      color: Colors.white,
                    ),
                    children: [
                      TextSpan(
                        text: ' / ${goal.round()} kcal',
                        style: const TextStyle(
                          fontSize: 14,
                          color: _mutedText,
                          letterSpacing: 0,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.onOpenHealthSync != null)
              _fitLinkPill(
                label: widget.isHealthConnected ? 'Google Fit' : 'Conectar Fit',
                onTap: widget.onOpenHealthSync!,
              ),
          ],
        ),
        const SizedBox(height: 7),
        TweenAnimationBuilder<double>(
          tween: Tween(end: ratio),
          duration: const Duration(milliseconds: 280),
          builder: (_, v, __) => LinearProgressIndicator(
            value: v,
            semanticsLabel: 'Calorías gastadas',
            minHeight: 5,
            borderRadius: BorderRadius.circular(6),
            color: _accent,
            backgroundColor: _trackBg,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          hasFitKcal
              ? 'Sincronizado con Google Fit · ${widget.trainedSessions.length} entreno(s)'
              : kcal > 0
              ? 'Estimado por tus entrenos del día'
              : widget.isHealthConnected
              ? 'Sin gasto activo registrado aún'
              : 'Conecta Google Fit para leer calorías activas',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: _mutedText,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildStepsTab(int steps) {
    final goal = widget.stepsGoal;
    final ratio = goal <= 0 ? 0.0 : (steps / goal).clamp(0.0, 1.0).toDouble();
    final pct = goal <= 0 ? 0 : ((steps / goal) * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Pasos del día',
                style: TextStyle(
                  color: _mutedText,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$pct%',
                style: const TextStyle(
                  color: _accent,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  TextSpan(
                    text: _formatInt(steps),
                    style: const TextStyle(
                      fontSize: 30,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.2,
                      color: Colors.white,
                    ),
                    children: [
                      TextSpan(
                        text: ' / ${_formatInt(goal)} pasos',
                        style: const TextStyle(
                          fontSize: 14,
                          color: _mutedText,
                          letterSpacing: 0,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.onOpenHealthSync != null)
              _fitLinkPill(
                label: widget.isHealthConnected ? 'Google Fit' : 'Conectar Fit',
                onTap: widget.onOpenHealthSync!,
              ),
          ],
        ),
        const SizedBox(height: 7),
        TweenAnimationBuilder<double>(
          tween: Tween(end: ratio),
          duration: const Duration(milliseconds: 280),
          builder: (_, v, __) => LinearProgressIndicator(
            value: v,
            semanticsLabel: 'Pasos',
            minHeight: 5,
            borderRadius: BorderRadius.circular(6),
            color: _accent,
            backgroundColor: _trackBg,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          widget.isHealthConnected
              ? (_distanceKm > 0
                    ? '${_distanceKm.toStringAsFixed(2)} km · ${steps >= goal ? 'Meta cumplida' : 'Faltan ${_formatInt(goal - steps)} pasos'}'
                    : steps >= goal
                    ? 'Meta de pasos cumplida'
                    : 'Faltan ${_formatInt(goal - steps)} pasos')
              : 'Conecta Google Fit para ver pasos y distancia',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: _mutedText,
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildActivityTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Actividad y recuperación',
                style: TextStyle(
                  color: _mutedText,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
            if (widget.onOpenHealthSync != null)
              _fitLinkPill(
                label: widget.isHealthConnected ? 'Abrir Fit' : 'Conectar Fit',
                onTap: widget.onOpenHealthSync!,
              ),
          ],
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            Expanded(
              child: _miniActivityTile(
                icon: Icons.route_rounded,
                label: 'Distancia',
                value: _distanceKm > 0
                    ? '${_distanceKm.toStringAsFixed(1)} km'
                    : '0.0 km',
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _miniActivityTile(
                icon: Icons.bedtime_rounded,
                label: 'Sueño',
                value: _sleepHours > 0
                    ? '${_sleepHours.toStringAsFixed(1)} h'
                    : '--',
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _miniActivityTile(
                icon: _avgHr != null
                    ? Icons.favorite_rounded
                    : Icons.fitness_center_rounded,
                label: _avgHr != null ? 'Pulso' : 'Series',
                value: _avgHr != null
                    ? '${_avgHr!.round()} bpm'
                    : '$_totalCompletedSets',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _miniActivityTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: _accent),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _mutedText,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _fitLinkPill({required String label, required VoidCallback onTap}) {
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: Text(
            label,
            style: const TextStyle(
              color: _accent,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _TrainingSegmentTab extends StatelessWidget {
  const _TrainingSegmentTab({
    required this.label,
    required this.compactValue,
    required this.selected,
    required this.accent,
    required this.darkInk,
    required this.onTap,
  });

  final String label;
  final String compactValue;
  final bool selected;
  final Color accent;
  final Color darkInk;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? accent : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: selected ? darkInk : Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    compactValue,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? darkInk.withValues(alpha: 0.78)
                          : const Color(0xFFC8C2E6),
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
