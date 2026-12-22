import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/core/services/local_storage_service.dart';
import 'package:smart_fit_ai/features/training/models/exercise_model.dart';
import 'package:smart_fit_ai/features/training/models/training_type_model.dart';
import 'package:smart_fit_ai/features/training/models/workout_day_model.dart';
import 'package:smart_fit_ai/features/training/presentation/screens/exercise_picker_screen.dart';
import 'package:smart_fit_ai/features/training/providers/workout_session_provider.dart';
import 'package:smart_fit_ai/features/training/repositories/training_repository.dart';
import 'package:smart_fit_ai/features/training/services/training_progress_service.dart';

class _Repo implements TrainingRepository {
  @override
  List<ExerciseModel> getExercises() => const [
    ExerciseModel(id: 'a', name: 'A', sportId: 'gym'),
    ExerciseModel(id: 'b', name: 'B', sportId: 'gym'),
  ];
  @override
  List<TrainingTypeModel> getTrainingTypes() => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Progress implements TrainingProgressService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const planned = [
    ExerciseConfigModel(
      exerciseId: 'b',
      prescription: '2 × 3–5',
      sets: [
        SetConfigModel(setOrder: 1, targetRepsMin: 3, targetRepsMax: 5),
        SetConfigModel(setOrder: 2, targetRepsMin: 3, targetRepsMax: 5),
      ],
    ),
    ExerciseConfigModel(exerciseId: 'a', orderIndex: 1),
    ExerciseConfigModel(exerciseId: 'b', orderIndex: 2, prescription: 'AMRAP'),
  ];
  testWidgets(
    'El selector conserva el orden, series y bloques repetidos del programa',
    (tester) async {
      List<ExerciseConfigModel>? result;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [trainingRepositoryProvider.overrideWithValue(_Repo())],
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                child: const Text('Abrir'),
                onPressed: () async {
                  result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ExercisePickerScreen(
                        trainingTypeIds: [],
                        initialExercises: planned,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Listo (2)'));
      await tester.pumpAndSettle();
      expect(result, planned);
    },
  );

  test(
    'Agregar un bloque conserva el avance, el horario y las series del día',
    () {
      final notifier = WorkoutSessionNotifier(
        LocalStorageService(),
        _Progress(),
      );
      addTearDown(notifier.dispose);
      notifier.startWorkout('plan', 'dia', 'Push', 'usuario', planned);
      final initial = notifier.state!;
      final first = initial.exercises.first;
      notifier.updateSetLog(
        first.id!,
        0,
        first.sets.first.copyWith(isCompleted: true, weightKg: 15),
      );
      notifier.appendExercises(planned);
      final session = notifier.state!;
      expect(session.startTime, initial.startTime);
      expect(session.exercises.first.sets.first.weightKg, 15);
      expect(session.exercises.first.sets.first.isCompleted, isTrue);
      expect(session.exercises[3].sets.length, 2);
      expect(session.exercises.map((e) => e.orderIndex), [0, 1, 2, 3, 4, 5]);
      expect(session.exercises.map((e) => e.id).toSet().length, 6);
    },
  );
}
