import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/sport_model.dart';
import '../../models/training_cycle_plan.dart';
import '../../models/workout_template_model.dart';
import '../../repositories/training_repository.dart';
import '../../services/periodization_service.dart';
import '../widgets/training_visuals.dart';
import 'dictate_routine_screen.dart';

class AiPeriodizationScreen extends ConsumerStatefulWidget {
  const AiPeriodizationScreen({super.key});

  @override
  ConsumerState<AiPeriodizationScreen> createState() =>
      _AiPeriodizationScreenState();
}

class _AiPeriodizationScreenState extends ConsumerState<AiPeriodizationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _goalController = TextEditingController(
    text: 'Mejorar rendimiento, técnica y progresión de cargas',
  );

  String? _sportId;
  String? _templateId;
  int _weeks = 8;
  String _distribution = '3 sesiones por semana';
  bool _saving = false;
  TrainingCyclePlan? _preview;

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(trainingRepositoryProvider);
    final sports = repo.getSports();
    final templates = [
      ...repo.getTemplates(),
      ...repo.getRoutines().map((r) => r.toSessionTemplate()),
    ];

    if (sports.isNotEmpty && _sportId == null) {
      _sportId = sports.first.id;
    }

    final filteredTemplates = templates.where((t) {
      if (_sportId == null) return true;
      final ids = t.sportIds.isEmpty ? [t.sportId] : t.sportIds;
      return ids.contains(_sportId);
    }).toList();

    if (filteredTemplates.isNotEmpty && _templateId == null) {
      _templateId = filteredTemplates.first.id;
    }
    if (filteredTemplates.every((t) => t.id != _templateId)) {
      _templateId = filteredTemplates.isNotEmpty
          ? filteredTemplates.first.id
          : null;
    }

    final selectedSport = sports.where((s) => s.id == _sportId).firstOrNull;
    final sportVisual = sportVisualFor(sport: selectedSport);

    return Scaffold(
      backgroundColor: TrainingTheme.bgCanvas,
      appBar: AppBar(
        backgroundColor: TrainingTheme.bgCanvas,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Planificador IA',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: TrainingTheme.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [TrainingTheme.heroDark, TrainingTheme.heroMid],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: TrainingTheme.heroDark.withValues(alpha: 0.18),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: TrainingTheme.accentLavender.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: TrainingTheme.accentLavender,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Periodización inteligente',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Elige tu deporte y una plantilla base; generamos tu macrociclo, fases y semanas listas para entrenar.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '1. Deporte principal',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: TrainingTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: sports.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final sport = sports[index];
                      final selected = sport.id == _sportId;
                      final visual = sportVisualFor(sport: sport);
                      return Material(
                        color: selected ? visual.color : Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => setState(() {
                            _sportId = sport.id;
                            _templateId = null;
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: selected
                                    ? visual.color
                                    : TrainingTheme.borderSoft,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  visual.icon,
                                  size: 16,
                                  color: selected ? Colors.white : visual.color,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  sport.name,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? Colors.white
                                        : TrainingTheme.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '2. Plantilla de ${selectedSport?.name ?? 'entrenamiento'}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: TrainingTheme.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      '${filteredTemplates.length} disp.',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: TrainingTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (filteredTemplates.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: TrainingTheme.borderSoft),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'No hay plantillas para ${selectedSport?.name ?? 'este deporte'} todavía.',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: TrainingTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const DictateRoutineScreen(),
                              ),
                            );
                            if (mounted) setState(() {});
                          },
                          icon: const Icon(Icons.mic_rounded, size: 17),
                          label: const Text('Dictar plantilla con IA'),
                        ),
                      ],
                    ),
                  )
                else
                  ...filteredTemplates.map((template) {
                    final selected = template.id == _templateId;
                    final activeDays = template.days
                        .where((d) => !d.isRestDay)
                        .length;
                    final totalExercises = template.days.fold<int>(
                      0,
                      (sum, d) => sum + d.exercises.length,
                    );
                    return GestureDetector(
                      onTap: () => setState(() {
                        _templateId = template.id;
                        if (activeDays > 0) {
                          _distribution = '$activeDays sesiones por semana';
                        }
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFFFAF8FF)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: selected
                                ? sportVisual.color
                                : TrainingTheme.borderSoft,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    template.name,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: TrainingTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? sportVisual.color
                                        : const Color(0xFFF3F2FA),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    selected
                                        ? Icons.check_rounded
                                        : Icons.circle_outlined,
                                    size: 15,
                                    color: selected
                                        ? Colors.white
                                        : TrainingTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            if (template.description != null &&
                                template.description!.trim().isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                template.description!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: TrainingTheme.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                WeekDaysIndicator(
                                  days: template.days,
                                  activeColor: sportVisual.color,
                                ),
                                const Spacer(),
                                Text(
                                  '$activeDays días · $totalExercises ej.',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: TrainingTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 14),
                const Text(
                  '3. Objetivo y duración',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: TrainingTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _goalController,
                  minLines: 2,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Objetivo principal',
                    hintText:
                        'Ej. Mejorar fuerza explosiva sin perder hipertrofia.',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: TrainingTheme.borderSoft,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: TrainingTheme.borderSoft,
                      ),
                    ),
                  ),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? 'Ingresa un objetivo'
                      : null,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: const [4, 6, 8, 12, 16].map((weeks) {
                    final selected = _weeks == weeks;
                    return ChoiceChip(
                      label: Text('$weeks sem'),
                      selected: selected,
                      selectedColor: TrainingTheme.accentSoft,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? TrainingTheme.accentPurple
                            : TrainingTheme.textPrimary,
                      ),
                      onSelected: (_) => setState(() => _weeks = weeks),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue:
                      const [
                        '3 sesiones por semana',
                        '4 sesiones por semana',
                        'Push / Pull / Legs (desde Domingo)',
                        'Push / Pull / Legs',
                        'Upper / Lower / PPL',
                        'Upper / Lower',
                        'Híbrido fuerza + deporte',
                      ].contains(_distribution)
                      ? _distribution
                      : null,
                  decoration: InputDecoration(
                    labelText: 'Enfoque de distribución',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: TrainingTheme.borderSoft,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: TrainingTheme.borderSoft,
                      ),
                    ),
                  ),
                  items:
                      const [
                            '3 sesiones por semana',
                            '4 sesiones por semana',
                            'Push / Pull / Legs (desde Domingo)',
                            'Push / Pull / Legs',
                            'Upper / Lower / PPL',
                            'Upper / Lower',
                            'Híbrido fuerza + deporte',
                          ]
                          .map(
                            (item) => DropdownMenuItem(
                              value: item,
                              child: Text(item),
                            ),
                          )
                          .toList(),
                  onChanged: (value) =>
                      setState(() => _distribution = value ?? _distribution),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: TrainingTheme.heroDark,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _saving || _templateId == null
                        ? null
                        : () => _generatePreview(sports, filteredTemplates),
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.auto_awesome_rounded),
                    label: Text(
                      _saving ? 'Generando plan...' : 'Generar plan',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_preview != null) ...[
            const SizedBox(height: 24),
            _buildPreview(_preview!),
          ],
        ],
      ),
    );
  }

  Future<void> _generatePreview(
    List<SportModel> sports,
    List<WorkoutTemplateModel> templates,
  ) async {
    if (!_formKey.currentState!.validate()) return;
    if (_sportId == null || _templateId == null) return;

    final sport = sports.firstWhere((s) => s.id == _sportId);
    final template = templates.firstWhere((t) => t.id == _templateId);
    final service = ref.read(periodizationServiceProvider);

    setState(() => _saving = true);
    final plan = await service.generateAndSavePlan(
      sport: sport,
      template: template,
      goal: _goalController.text.trim(),
      totalWeeks: _weeks,
      distributionLabel: _distribution,
    );
    if (!mounted) return;
    setState(() {
      _preview = plan;
      _saving = false;
    });
  }

  Widget _buildPreview(TrainingCyclePlan plan) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Vista previa del plan',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: TrainingTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: TrainingTheme.borderSoft),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                plan.planName,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: TrainingTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                plan.goal,
                style: const TextStyle(color: TrainingTheme.textSecondary),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _chip('${plan.totalWeeks} semanas'),
                  _chip(plan.distributionLabel),
                  _chip(
                    plan.generatedByAi
                        ? 'Generado por IA'
                        : 'Heurística segura',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...plan.mesocycles.map(
          (meso) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TrainingTheme.borderSoft),
            ),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: meso.includesDeload
                    ? const Color(0xFFFEF3C7)
                    : TrainingTheme.accentSoft,
                child: Icon(
                  meso.includesDeload
                      ? Icons.tune_rounded
                      : Icons.trending_up_rounded,
                  color: meso.includesDeload
                      ? const Color(0xFFB45309)
                      : TrainingTheme.accentPurple,
                ),
              ),
              title: Text(
                meso.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${meso.focus} · Semanas ${meso.startWeek}-${meso.endWeek}',
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Semana actual sugerida',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: TrainingTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        if (plan.microcycles.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: TrainingTheme.borderSoft),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.microcycles.first.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                    color: TrainingTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  plan.microcycles.first.objectiveSummary,
                  style: const TextStyle(color: TrainingTheme.textSecondary),
                ),
                const SizedBox(height: 12),
                ...plan.microcycles.first.scheduledDays.map(
                  (day) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                          color: TrainingTheme.accentPurple,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${day.workoutName}: ${day.prescription}',
                            style: const TextStyle(fontSize: 13.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _chip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: TrainingTheme.accentSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: TrainingTheme.accentPurple,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _goalController.dispose();
    super.dispose();
  }
}
