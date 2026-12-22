import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/dictation_button.dart';
import '../../models/workout_day_model.dart';
import '../../repositories/training_repository.dart';
import '../../services/dictated_routine_service.dart';
import 'template_editor_screen.dart';

class DictateRoutineScreen extends ConsumerStatefulWidget {
  const DictateRoutineScreen({super.key});

  @override
  ConsumerState<DictateRoutineScreen> createState() =>
      _DictateRoutineScreenState();
}

class _DictateRoutineScreenState extends ConsumerState<DictateRoutineScreen> {
  final _promptController = TextEditingController();
  bool _generating = false;
  bool _saving = false;
  bool _saveAsTemplate = true;
  bool _activateAsPlan = true;
  GeneratedRoutineDraft? _draft;
  String? _error;

  static const _examples = [
    'Quiero una rutina de Calistenia Push Pull Legs empezando el domingo: domingo Push con fondos, flexiones en pica y flexiones diamante; lunes Pull con dominadas pronas, remo australiano y chin-ups; martes Legs con pistol squats, búlgaras y elevación de piernas colgado; miércoles descanso; jueves Push, viernes Pull y sábado Legs.',
    'Rutina de Calistenia Push Pull Legs de 3 días empezando el domingo: domingo Push, martes Pull, jueves Legs.',
    'Plan de Boxeo lunes y miércoles enfocado en técnica y saco, más Calistenia martes y jueves.',
  ];

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final text = _promptController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Dicta o escribe cómo quieres tu rutina.');
      return;
    }
    setState(() {
      _generating = true;
      _error = null;
    });
    try {
      final draft = await ref
          .read(dictatedRoutineServiceProvider)
          .generateDraft(text);
      if (!mounted) return;
      setState(() {
        _draft = draft;
        _generating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo generar la rutina: $e';
        _generating = false;
      });
    }
  }

  Future<void> _save({bool openEditorAfter = false}) async {
    final draft = _draft;
    if (draft == null) return;
    setState(() => _saving = true);
    try {
      final savedRoutine = await ref
          .read(dictatedRoutineServiceProvider)
          .saveDraft(
            draft,
            saveAsTemplate: _saveAsTemplate,
            activateAsPlan: _activateAsPlan,
          );
      if (!mounted) return;
      if (openEditorAfter) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TemplateEditorScreen(initialRoutine: savedRoutine),
          ),
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _activateAsPlan
                ? 'Rutina "${savedRoutine.name}" guardada y activada como plan actual.'
                : 'Rutina "${savedRoutine.name}" guardada.',
          ),
        ),
      );
      Navigator.pop(context, savedRoutine);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar la rutina: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final exercisesById = {
      for (final ex in ref.watch(trainingRepositoryProvider).getExercises())
        ex.id: ex.name,
      if (_draft != null)
        for (final ex in _draft!.newExercises) ex.id: ex.name,
    };

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: AppBar(title: const Text('Dictar rutina con IA')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF282339), Color(0xFF51446C)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.mic_rounded, color: Color(0xffcfc6ff)),
                    SizedBox(width: 8),
                    Text(
                      'Crea tu rutina dictándola',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  'Indica el deporte, los días de la semana, el orden (por ejemplo desde domingo) y los ejercicios. La app generará las plantillas, tipos, ejercicios y tu plan.',
                  style: TextStyle(color: Colors.white70, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _promptController,
            minLines: 4,
            maxLines: 8,
            decoration: InputDecoration(
              labelText: 'Describe o dicta tu entrenamiento y distribución',
              hintText:
                  'Ej. Calistenia Push Pull Legs desde domingo: domingo Push (fondos 4x10, pike pushups 4x8)...',
              alignLabelWithHint: true,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              suffixIcon: DictationButton(
                controller: _promptController,
                enabled: !_generating && !_saving,
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.auto_awesome, size: 16),
                label: const Text('Calistenia PPL desde Domingo'),
                onPressed: _generating
                    ? null
                    : () => _promptController.text = _examples[0],
              ),
              ActionChip(
                label: const Text('PPL 3 días (Dom/Mar/Jue)'),
                onPressed: _generating
                    ? null
                    : () => _promptController.text = _examples[1],
              ),
              ActionChip(
                label: const Text('Híbrido Boxeo + Calistenia'),
                onPressed: _generating
                    ? null
                    : () => _promptController.text = _examples[2],
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _generating || _saving ? null : _generate,
              icon: _generating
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
                _generating ? 'Generando estructura...' : 'Generar propuesta',
              ),
            ),
          ),
          if (_draft != null) ...[
            const SizedBox(height: 20),
            _buildPreview(_draft!, exercisesById),
          ],
        ],
      ),
    );
  }

  Widget _buildPreview(
    GeneratedRoutineDraft draft,
    Map<String, String> exercisesById,
  ) {
    final sundayActive = draft.template.days.any(
      (d) => d.weekday == 7 && !d.isRestDay,
    );
    final orderedDays = [...draft.template.days]
      ..sort((a, b) {
        int key(WorkoutDayModel d) {
          final w = d.weekday ?? 99;
          if (sundayActive) return w == 7 ? 0 : w;
          return w;
        }

        return key(a).compareTo(key(b));
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        draft.routine.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Chip(
                      label: Text(
                        draft.generatedByAi ? 'Generado por IA' : 'Borrador local',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Chip(
                      avatar: const Icon(Icons.sports, size: 16),
                      label: Text(
                        draft.isNewSport
                            ? '${draft.sport.name} (nuevo)'
                            : draft.sport.name,
                      ),
                    ),
                    Chip(label: Text(draft.distributionLabel)),
                    if (draft.newTrainingTypes.isNotEmpty)
                      Chip(
                        label: Text(
                          '+${draft.newTrainingTypes.length} tipo(s)',
                        ),
                      ),
                    if (draft.newExercises.isNotEmpty)
                      Chip(
                        label: Text(
                          '+${draft.newExercises.length} ejercicio(s)',
                        ),
                      ),
                  ],
                ),
                const Divider(height: 24),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _activateAsPlan,
                  onChanged: (v) => setState(() => _activateAsPlan = v),
                  title: const Text('Activar como mi plan actual'),
                  subtitle: const Text(
                    'Reemplaza el plan activo en Entrenamiento por esta rutina.',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _saveAsTemplate,
                  onChanged: (v) => setState(() => _saveAsTemplate = v),
                  title: const Text('Guardar también como plantilla'),
                  subtitle: const Text(
                    'Quedará disponible en tus plantillas reutilizables.',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Distribución semanal generada',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...orderedDays.map(
          (day) => Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          day.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Icon(
                        day.isRestDay
                            ? Icons.hotel_outlined
                            : Icons.fitness_center,
                        size: 18,
                        color: day.isRestDay
                            ? Colors.grey
                            : const Color(0xff40385d),
                      ),
                    ],
                  ),
                  if (day.isRestDay)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Descanso / recuperación',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    )
                  else if (day.exercises.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Sin ejercicios fijos (podrás elegirlos al entrenar o editar)',
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    )
                  else ...[
                    const SizedBox(height: 8),
                    ...day.exercises.map(
                      (ex) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            const Icon(Icons.check, size: 15),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                exercisesById[ex.exerciseId] ?? ex.exerciseId,
                              ),
                            ),
                            if (ex.prescription != null)
                              Text(
                                ex.prescription!,
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _saving ? null : () => _save(openEditorAfter: true),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Guardar y editar'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: _saving ? null : () => _save(openEditorAfter: false),
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(_saving ? 'Guardando...' : 'Guardar y aplicar'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
