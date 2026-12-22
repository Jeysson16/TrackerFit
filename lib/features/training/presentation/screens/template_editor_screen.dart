import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/services/app_auth_service.dart';
import '../../../../core/services/local_storage_service.dart';
import '../../models/sport_model.dart';
import '../../models/training_type_model.dart';
import '../../models/workout_day_model.dart';
import '../../models/workout_template_model.dart';
import '../../models/workout_routine_model.dart';
import '../../repositories/training_repository.dart';
import '../../services/periodization_service.dart';
import '../widgets/exercise_image.dart';
import '../widgets/training_visuals.dart';
import 'exercise_picker_screen.dart';

class TemplateEditorScreen extends ConsumerStatefulWidget {
  const TemplateEditorScreen({
    super.key,
    this.initialTemplate,
    this.initialRoutine,
    this.initialSportId,
  });

  final WorkoutTemplateModel? initialTemplate;
  final WorkoutRoutineModel? initialRoutine;
  final String? initialSportId;

  @override
  ConsumerState<TemplateEditorScreen> createState() =>
      _TemplateEditorScreenState();
}

class _TemplateEditorScreenState extends ConsumerState<TemplateEditorScreen> {
  static const _weekdayNames = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  List<WorkoutDayModel> _days = const [];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTemplate;
    final routine = widget.initialRoutine;
    _nameController.text = routine?.name ?? initial?.name ?? '';
    _descriptionController.text =
        routine?.description ?? initial?.description ?? '';
    _days = _weeklyDays(routine?.days ?? initial?.days ?? const []);
  }

  List<WorkoutDayModel> _weeklyDays(List<WorkoutDayModel> savedDays) {
    return List.generate(7, (index) {
      final weekday = index + 1;
      final matching = savedDays
          .where((day) => day.weekday == weekday)
          .toList();
      final legacy = matching.isEmpty && index < savedDays.length
          ? savedDays[index]
          : null;
      final source = matching.isNotEmpty ? matching.first : legacy;
      return WorkoutDayModel(
        id: source?.id ?? const Uuid().v4(),
        name: source?.name ?? _weekdayNames[index],
        weekday: weekday,
        isRestDay: source?.isRestDay ?? true,
        trainingTypeIds: source?.trainingTypeIds ?? const [],
        exercises: source?.exercises ?? const [],
      );
    });
  }

  void _updateDay(int index, WorkoutDayModel day) {
    setState(() => _days = [..._days]..[index] = day);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final repo = ref.read(trainingRepositoryProvider);
    final types = repo.getTrainingTypes();
    final selectedTypeIds = _days.expand((day) => day.trainingTypeIds).toSet();
    final sportIds = types
        .where((type) => selectedTypeIds.contains(type.id))
        .map((type) => type.sportId)
        .toSet()
        .toList();
    if (sportIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona al menos un tipo de entrenamiento.'),
        ),
      );
      return;
    }

    final template = WorkoutTemplateModel(
      id: widget.initialTemplate?.id ?? const Uuid().v4(),
      name: _nameController.text.trim(),
      description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      sportIds: sportIds,
      // Compatibilidad para los ciclos que todavía usan un deporte principal.
      sportId: sportIds.first,
      days: _days,
    );
    final routine = widget.initialRoutine;
    if (routine != null) {
      final updatedRoutine = WorkoutRoutineModel(
        id: routine.id,
        name: template.name,
        sourceTemplateId: routine.sourceTemplateId,
        sportIds: template.sportIds,
        description: template.description,
        days: template.days,
      );
      await repo.saveRoutine(updatedRoutine);
      final userId = ref.read(currentUserIdProvider);
      if (userId != null && userId.isNotEmpty) {
        await ref.read(localStorageProvider).enqueueDocument(
          'user_routines',
          updatedRoutine.id,
          {...updatedRoutine.toJson(), 'user_id': userId},
        );
      }
      await ref
          .read(periodizationServiceProvider)
          .syncTemplateInActivePlan(updatedRoutine.toSessionTemplate());
      if (mounted) Navigator.pop(context, updatedRoutine);
      return;
    }
    await repo.saveTemplate(template);

    final userId = ref.read(currentUserIdProvider);
    if (userId != null && userId.isNotEmpty) {
      await ref.read(localStorageProvider).enqueueDocument(
        'user_workout_templates',
        template.id,
        {...template.toJson(), 'user_id': userId},
      );
    }
    await ref
        .read(periodizationServiceProvider)
        .syncTemplateInActivePlan(template);
    if (mounted) Navigator.pop(context, template);
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(trainingRepositoryProvider);
    final sports = repo.getSports();
    final types = repo.getTrainingTypes();
    final typesBySport = <String, List<TrainingTypeModel>>{};
    for (final type in types) {
      typesBySport.putIfAbsent(type.sportId, () => []).add(type);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: AppBar(
        title: Text(
          widget.initialRoutine != null
              ? 'Editar mi rutina'
              : widget.initialTemplate == null
              ? 'Nueva distribución'
              : 'Editar distribución',
        ),
        actions: [TextButton(onPressed: _save, child: const Text('Guardar'))],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _header(),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Nombre de la distribución',
                hintText: 'Ej. Fuerza + karate semanal',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Ingresa un nombre'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionController,
              minLines: 2,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notas opcionales',
                hintText: 'Objetivo o restricciones de esta semana.',
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Semana',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Elige los tipos que tocarán cada día. Pueden pertenecer a deportes distintos.',
              style: TextStyle(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 12),
            ..._days.asMap().entries.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _dayCard(entry.key, entry.value, sports, typesBySport),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [TrainingTheme.heroDark, TrainingTheme.heroMid],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(24),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.calendar_month_rounded,
          color: TrainingTheme.accentLavender,
          size: 28,
        ),
        SizedBox(height: 12),
        Text(
          'Distribución semanal',
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Aquí puedes organizar los días, nombrar cada sesión y configurar los ejercicios de tu rutina.',
          style: TextStyle(color: Colors.white70, height: 1.35),
        ),
      ],
    ),
  );

  Widget _dayCard(
    int index,
    WorkoutDayModel day,
    List<SportModel> sports,
    Map<String, List<TrainingTypeModel>> typesBySport,
  ) {
    final exercises = ref.read(trainingRepositoryProvider).getExercises();
    final exercisesById = {for (final ex in exercises) ex.id: ex};

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _editDayName(index, day),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              day.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: Colors.grey.shade600,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Switch(
                  value: !day.isRestDay,
                  onChanged: (enabled) => _updateDay(
                    index,
                    day.copyWith(
                      isRestDay: !enabled,
                      trainingTypeIds: enabled ? day.trainingTypeIds : const [],
                      exercises: enabled ? day.exercises : const [],
                    ),
                  ),
                ),
                Text(day.isRestDay ? 'Descanso' : 'Entreno'),
              ],
            ),
            if (!day.isRestDay) ...[
              const SizedBox(height: 10),
              ...sports
                  .where((sport) => typesBySport.containsKey(sport.id))
                  .map((sport) {
                    final sportTypes = typesBySport[sport.id]!;
                    final visual = sportVisualFor(sport: sport);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(visual.icon, size: 16, color: visual.color),
                              const SizedBox(width: 6),
                              Text(
                                sport.name,
                                style: const TextStyle(
                                  color: TrainingTheme.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: sportTypes.map((type) {
                              final selected = day.trainingTypeIds.contains(
                                type.id,
                              );
                              return FilterChip(
                                label: Text(type.name),
                                selected: selected,
                                onSelected: (value) {
                                  final next = [...day.trainingTypeIds];
                                  value
                                      ? next.add(type.id)
                                      : next.remove(type.id);
                                  _updateDay(
                                    index,
                                    day.copyWith(trainingTypeIds: next),
                                  );
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    );
                  }),
              const Divider(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Ejercicios del día (${day.exercises.length})',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _pickExercisesForDay(index, day),
                    icon: const Icon(Icons.add_circle_outline, size: 18),
                    label: Text(
                      day.exercises.isEmpty ? 'Agregar' : 'Elegir',
                    ),
                  ),
                ],
              ),
              if (day.exercises.isNotEmpty)
                ...day.exercises.asMap().entries.map((entry) {
                  final exIndex = entry.key;
                  final config = entry.value;
                  final exerciseObj = exercisesById[config.exerciseId];
                  final exName = exerciseObj?.name ?? config.exerciseId;
                  final summary = config.prescription?.isNotEmpty == true
                      ? config.prescription!
                      : '${config.sets.length} series';
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: exerciseObj != null
                        ? SizedBox(
                            width: 42,
                            height: 42,
                            child: ExerciseImage(exerciseObj),
                          )
                        : Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: TrainingTheme.accentSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.fitness_center_rounded,
                              size: 18,
                              color: TrainingTheme.accentPurple,
                            ),
                          ),
                    title: Text(
                      exName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(summary),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Editar series y repeticiones',
                          icon: const Icon(Icons.tune, size: 18),
                          onPressed: () => _editExerciseConfig(
                            index,
                            day,
                            exIndex,
                            config,
                            exName,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Quitar ejercicio',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            final updated = [...day.exercises]
                              ..removeAt(exIndex);
                            _updateDay(index, day.copyWith(exercises: updated));
                          },
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _editDayName(int index, WorkoutDayModel day) async {
    final controller = TextEditingController(text: day.name);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Nombre para ${_weekdayNames[index]}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Ej. Domingo: Push',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && result.isNotEmpty) {
      _updateDay(index, day.copyWith(name: result));
    }
  }

  Future<void> _pickExercisesForDay(int index, WorkoutDayModel day) async {
    final picked = await Navigator.push<List<ExerciseConfigModel>>(
      context,
      MaterialPageRoute(
        builder: (_) => ExercisePickerScreen(
          trainingTypeIds: day.trainingTypeIds,
          initialExercises: day.exercises,
        ),
      ),
    );
    if (picked != null && mounted) {
      _updateDay(index, day.copyWith(exercises: picked));
    }
  }

  Future<void> _editExerciseConfig(
    int dayIndex,
    WorkoutDayModel day,
    int exerciseIndex,
    ExerciseConfigModel config,
    String exerciseName,
  ) async {
    final setsController = TextEditingController(
      text: '${config.sets.isEmpty ? 3 : config.sets.length}',
    );
    final repsMinController = TextEditingController(
      text: '${config.sets.firstOrNull?.targetRepsMin ?? 8}',
    );
    final repsMaxController = TextEditingController(
      text: '${config.sets.firstOrNull?.targetRepsMax ?? 12}',
    );
    final noteController = TextEditingController(
      text: config.prescription ?? '',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(exerciseName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: setsController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Series'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: repsMinController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Reps mín'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: repsMaxController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Reps máx'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Prescripción (opcional)',
                hintText: 'Ej. 4 × 8–12 · RIR 2',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final setsCount = (int.tryParse(setsController.text.trim()) ?? 3).clamp(
        1,
        12,
      );
      final repsMin = int.tryParse(repsMinController.text.trim());
      final repsMax = int.tryParse(repsMaxController.text.trim());
      final customNote = noteController.text.trim();
      final prescription = customNote.isNotEmpty
          ? customNote
          : repsMin != null
          ? '$setsCount × $repsMin${repsMax != null && repsMax != repsMin ? '–$repsMax' : ''}'
          : '$setsCount series';

      final updatedConfig = config.copyWith(
        prescription: prescription,
        sets: List.generate(
          setsCount,
          (i) => SetConfigModel(
            setOrder: i + 1,
            targetRepsMin: repsMin,
            targetRepsMax: repsMax ?? repsMin,
          ),
        ),
      );
      final updatedList = [...day.exercises]..[exerciseIndex] = updatedConfig;
      _updateDay(dayIndex, day.copyWith(exercises: updatedList));
    }

    setsController.dispose();
    repsMinController.dispose();
    repsMaxController.dispose();
    noteController.dispose();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }
}
