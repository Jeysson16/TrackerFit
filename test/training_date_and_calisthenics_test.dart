import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/core/services/gemini_training_service.dart';
import 'package:smart_fit_ai/core/services/local_storage_service.dart';
import 'package:smart_fit_ai/features/training/models/exercise_model.dart';
import 'package:smart_fit_ai/features/training/models/workout_day_model.dart';
import 'package:smart_fit_ai/features/training/models/workout_session_model.dart';
import 'package:smart_fit_ai/features/training/presentation/screens/training_screen.dart';
import 'package:smart_fit_ai/features/training/presentation/screens/workout_player_screen.dart';
import 'package:smart_fit_ai/features/training/presentation/widgets/exercise_image.dart';
import 'package:smart_fit_ai/features/training/providers/workout_session_provider.dart';
import 'package:smart_fit_ai/features/training/repositories/seed_data.dart';
import 'package:smart_fit_ai/features/training/repositories/training_repository.dart';
import 'package:smart_fit_ai/features/training/services/dictated_routine_service.dart';
import 'package:smart_fit_ai/features/training/services/periodization_service.dart';
import 'package:smart_fit_ai/features/training/services/training_progress_service.dart';

class _FakeProgress implements TrainingProgressService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRepo implements TrainingRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePeriodization implements PeriodizationService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('formatTrainingDateLabel updates when navigating days or weeks', () {
    final now = DateTime(2026, 12, 20, 18, 0); // Domingo 20 dic
    expect(formatTrainingDateLabel(DateTime(2026, 12, 20), now: now), 'Hoy');
    expect(formatTrainingDateLabel(DateTime(2026, 12, 19), now: now), 'Ayer');
    expect(
      formatTrainingDateLabel(DateTime(2026, 12, 21), now: now),
      'Mañana',
    );
    expect(
      formatTrainingDateLabel(DateTime(2026, 12, 27), now: now),
      'Dom 27 dic',
    );
    expect(
      formatTrainingDateLabel(DateTime(2026, 12, 13), now: now),
      'Dom 13 dic',
    );
  });

  test('Seed bundle includes Calistenia and Sunday-start Push Pull Legs', () {
    final bundle = buildInitialTrainingSeedBundle();
    expect(
      bundle.sports.any((s) => s.id == 'sport_calisthenics'),
      isTrue,
    );
    final tpl = bundle.templates.firstWhere(
      (t) => t.id == 'tpl_calisthenics_ppl_sunday',
    );
    expect(tpl.sportId, 'sport_calisthenics');
    expect(tpl.days.length, 7);

    final sunday = tpl.days.firstWhere((d) => d.weekday == 7);
    final monday = tpl.days.firstWhere((d) => d.weekday == 1);
    final tuesday = tpl.days.firstWhere((d) => d.weekday == 2);
    final wednesday = tpl.days.firstWhere((d) => d.weekday == 3);
    final saturday = tpl.days.firstWhere((d) => d.weekday == 6);

    expect(sunday.name, contains('Push'));
    expect(sunday.isRestDay, isFalse);
    expect(sunday.exercises.length, 6);
    expect(sunday.exercises.first.exerciseId, 'ex_cal_hspu_wall');
    expect(monday.name, contains('Pull'));
    expect(tuesday.name, contains('Legs'));
    expect(wednesday.name, contains('Push'));
    expect(saturday.isRestDay, isTrue);

    final karate = bundle.templates.firstWhere(
      (t) => t.id == 'tpl_karate_kumite_base',
    );
    final karateMon = karate.days.firstWhere((d) => d.weekday == 1);
    final karateTue = karate.days.firstWhere((d) => d.weekday == 2);
    final karateThu = karate.days.firstWhere((d) => d.weekday == 4);
    expect(karateMon.isRestDay, isTrue);
    expect(karateTue.isRestDay, isFalse);
    expect(karateTue.name, contains('Martes'));
    expect(karateThu.isRestDay, isFalse);
    expect(karateThu.name, contains('Jueves'));
  });

  test(
    'DictatedRoutineService builds Sunday-start Calisthenics PPL draft locally',
    () {
      final bundle = buildInitialTrainingSeedBundle();
      final service = DictatedRoutineService(
        _FakeRepo(),
        GeminiTrainingCoach(''),
        _FakePeriodization(),
        LocalStorageService(),
        () => 'user-1',
      );

      final draft = service.buildFallbackDraft(
        'Quiero cambiar mi rutina a Calistenia Push Pull Legs empezando el domingo',
        existingSports: bundle.sports,
        existingTypes: bundle.trainingTypes,
        existingExercises: bundle.exercises,
      );

      expect(draft.sport.id, 'sport_calisthenics');
      expect(draft.isNewSport, isFalse);
      expect(draft.routine.days.length, 7);
      final sunday = draft.routine.days.firstWhere((d) => d.weekday == 7);
      final monday = draft.routine.days.firstWhere((d) => d.weekday == 1);
      final wednesday = draft.routine.days.firstWhere((d) => d.weekday == 3);
      expect(sunday.name, 'Domingo: Push');
      expect(sunday.exercises, isNotEmpty);
      expect(monday.name, 'Lunes: Pull');
      expect(wednesday.isRestDay, isTrue);
    },
  );

  test('Warmup sets are inserted above working sets', () {
    final notifier = WorkoutSessionNotifier(
      LocalStorageService(),
      _FakeProgress(),
    );
    addTearDown(notifier.dispose);
    notifier.startWorkout('r', 'd', 'Push #1', 'u', const [
      ExerciseConfigModel(
        exerciseId: 'ex_cal_hspu_wall',
        sets: [
          SetConfigModel(setOrder: 1, targetRepsMin: 7, targetRepsMax: 10),
          SetConfigModel(setOrder: 2, targetRepsMin: 7, targetRepsMax: 10),
        ],
      ),
    ]);
    final exId = notifier.state!.exercises.first.id!;
    notifier.addSetToExercise(exId, isWarmup: true);
    notifier.addSetToExercise(exId, isWarmup: true);
    final sets = notifier.state!.exercises.first.sets;
    expect(sets.length, 4);
    expect(sets[0].isWarmup, isTrue);
    expect(sets[1].isWarmup, isTrue);
    expect(sets[2].isWarmup, isFalse);
    expect(sets[2].setOrder, 1);
    expect(sets[3].isWarmup, isFalse);
    expect(sets[3].setOrder, 2);
  });

  test('buildExerciseYoutubeSearchUrl builds YouTube tutorial search link', () {
    const ex = ExerciseModel(
      id: 'ex_cal_hspu_wall',
      name: 'Flexiones en pino apoyado en la pared',
      sportId: 'sport_calisthenics',
    );
    final url = buildExerciseYoutubeSearchUrl(ex);
    expect(url, startsWith('https://www.youtube.com/results?search_query='));
    expect(url, contains('Flexiones'));
    expect(url, contains('calistenia'));
  });

  test(
    'resumeFromPausedDraft supports same stretch and separate remaining session',
    () {
      final notifier = WorkoutSessionNotifier(
        LocalStorageService(),
        _FakeProgress(),
      );
      addTearDown(notifier.dispose);
      notifier.startWorkout('r', 'd', 'Push #1', 'u', const [
        ExerciseConfigModel(
          exerciseId: 'ex_cal_hspu_wall',
          sets: [
            SetConfigModel(setOrder: 1, targetRepsMin: 8, targetRepsMax: 10),
            SetConfigModel(setOrder: 2, targetRepsMin: 8, targetRepsMax: 10),
          ],
        ),
        ExerciseConfigModel(
          exerciseId: 'ex_cal_dips',
          sets: [
            SetConfigModel(setOrder: 1, targetRepsMin: 12, targetRepsMax: 15),
          ],
        ),
      ]);
      // Complete first set of exercise 1
      final ex1 = notifier.state!.exercises.first;
      notifier.updateSetLog(
        ex1.id!,
        0,
        ex1.sets.first.copyWith(isCompleted: true),
      );
      final draft = {
        'session': notifier.state!.toJson(),
        'routine_name': 'Push #1',
      };

      // 1) Same stretch preserves completed set
      notifier.discardWorkout();
      notifier.resumeFromPausedDraft(draft, separateSession: false);
      expect(notifier.state!.exercises.first.sets.length, 2);
      expect(notifier.state!.exercises.first.sets.first.isCompleted, isTrue);

      // 2) Separate session keeps ONLY pending sets
      notifier.discardWorkout();
      notifier.resumeFromPausedDraft(draft, separateSession: true);
      expect(notifier.state!.name, contains('continuación'));
      expect(notifier.state!.exercises.length, 2);
      expect(notifier.state!.exercises.first.sets.length, 1);
      expect(notifier.state!.exercises.first.sets.first.isCompleted, isFalse);
      expect(notifier.state!.exercises[1].sets.length, 1);
    },
  );

  test(
    'pauseCurrentIfActive preserves multiple paused drafts without overwriting',
    () async {
      final storage = _MemoryPausedStorage();
      final notifier = WorkoutSessionNotifier(
        storage,
        _FakeProgress(),
      );
      addTearDown(notifier.dispose);
      const day1 = WorkoutDayModel(
        id: 'day_1',
        name: 'Domingo: Push #1',
        weekday: 7,
        exercises: [
          ExerciseConfigModel(
            exerciseId: 'ex_cal_pushup',
            sets: [SetConfigModel(setOrder: 1, targetRepsMin: 20)],
          ),
        ],
      );
      const day2 = WorkoutDayModel(
        id: 'day_2',
        name: 'Lunes: Pull #1',
        weekday: 1,
        exercises: [
          ExerciseConfigModel(
            exerciseId: 'ex_cal_pullup',
            sets: [SetConfigModel(setOrder: 1, targetRepsMin: 8)],
          ),
        ],
      );

      notifier.startWorkout(
        'r1',
        'day_1',
        'Push #1',
        'u1',
        day1.exercises,
        day: day1,
      );
      await notifier.pauseCurrentIfActive();
      expect(notifier.state, isNull);
      expect(storage.getPausedWorkouts().length, 1);

      notifier.startWorkout(
        'r1',
        'day_2',
        'Pull #1',
        'u1',
        day2.exercises,
        day: day2,
      );
      await notifier.pauseCurrentIfActive();
      expect(storage.getPausedWorkouts().length, 2);

      // Starting and discarding a fresh session must not wipe saved drafts.
      notifier.startWorkout(
        'r1',
        'day_1',
        'Push #1 nueva',
        'u1',
        day1.exercises,
        day: day1,
      );
      notifier.discardWorkout();
      expect(storage.getPausedWorkouts().length, 2);
    },
  );

  test(
    'isUnilateralExercise detects unilateral exercises and SetLogModel persists left/right reps',
    () {
      expect(
        isUnilateralExercise(exerciseName: 'Remo unilateral con mochila'),
        isTrue,
      );
      expect(
        isUnilateralExercise(
          exerciseName: 'Sentadilla búlgara corporal',
          prescription: '3 × 10–12 c/l',
        ),
        isTrue,
      );
      expect(
        isUnilateralExercise(
          exerciseName: 'Flexiones normales',
          prescription: '2 × 25',
        ),
        isFalse,
      );

      const set = SetLogModel(
        setOrder: 1,
        reps: 11,
        leftReps: 10,
        rightReps: 12,
        isCompleted: true,
      );
      final roundTrip = SetLogModel.fromJson(set.toJson());
      expect(roundTrip.leftReps, 10);
      expect(roundTrip.rightReps, 12);
      expect(roundTrip.reps, 11);
    },
  );

  test(
    'startWorkout auto-saves continuously and discardWorkout removes only that draft',
    () async {
      final storage = _MemoryPausedStorage();
      final deletedRemote = <String>[];
      final notifier = WorkoutSessionNotifier(
        storage,
        _FakeProgress(),
        onDraftDeleted: deletedRemote.add,
      );
      addTearDown(notifier.dispose);

      const day = WorkoutDayModel(
        id: 'day_auto',
        name: 'Lunes: Pull #1',
        weekday: 1,
        exercises: [
          ExerciseConfigModel(
            exerciseId: 'ex_cal_elevated_row',
            sets: [SetConfigModel(setOrder: 1, targetRepsMin: 10)],
          ),
        ],
      );

      // Starting immediately auto-saves a draft.
      notifier.startWorkout('r1', 'day_auto', 'Pull #1', 'u1', day.exercises, day: day);
      await Future<void>.delayed(Duration.zero);
      expect(storage.getPausedWorkouts().length, 1);
      final draftId = notifier.resumedDraftId!;

      // Completing a unilateral set updates the auto-saved draft immediately.
      final ex = notifier.state!.exercises.first;
      notifier.updateSetLog(
        ex.id!,
        0,
        ex.sets.first.copyWith(leftReps: 10, rightReps: 12, reps: 11, isCompleted: true),
      );
      await Future<void>.delayed(Duration.zero);
      final savedSession = WorkoutSessionModel.fromJson(
        Map<String, dynamic>.from(storage.getPausedWorkouts().first['session'] as Map),
      );
      expect(savedSession.exercises.first.sets.first.isCompleted, isTrue);
      expect(savedSession.exercises.first.sets.first.leftReps, 10);
      expect(savedSession.exercises.first.sets.first.rightReps, 12);

      // Explicitly discarding ("Salir sin guardar") removes the draft locally and remotely.
      notifier.discardWorkout();
      await Future<void>.delayed(Duration.zero);
      expect(storage.getPausedWorkouts(), isEmpty);
      expect(deletedRemote, [draftId]);
    },
  );
}

class _MemoryPausedStorage extends LocalStorageService {
  final Map<String, Map<String, dynamic>> _drafts = {};

  @override
  Future<void> savePausedWorkout(Map<String, dynamic> draft) async {
    final copy = Map<String, dynamic>.from(draft);
    final id = (copy['draft_id'] as String?) ?? 'draft_${_drafts.length}';
    copy['draft_id'] = id;
    _drafts[id] = copy;
  }

  @override
  List<Map<String, dynamic>> getPausedWorkouts() => _drafts.values.toList();

  @override
  Future<void> deletePausedWorkout(String draftId) async {
    _drafts.remove(draftId);
  }
}
