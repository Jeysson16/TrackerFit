import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:integration_test/integration_test.dart';
import 'package:uuid/uuid.dart';

import 'package:smart_fit_ai/main.dart' as app;
import 'package:smart_fit_ai/core/services/app_config.dart';
import 'package:smart_fit_ai/core/services/bootstrap_status.dart';
import 'package:smart_fit_ai/core/services/gemini_nutrition_service.dart';
import 'package:smart_fit_ai/core/services/local_storage_service.dart';
import 'package:smart_fit_ai/core/services/sync_controller.dart';
import 'package:smart_fit_ai/features/home/presentation/screens/main_screen.dart';
import 'package:smart_fit_ai/features/nutrition/models/digestive_health.dart';
import 'package:smart_fit_ai/features/nutrition/models/meal_log.dart';
import 'package:smart_fit_ai/features/nutrition/models/nutrition_consultation.dart';
import 'package:smart_fit_ai/features/nutrition/repositories/food_repository.dart';
import 'package:smart_fit_ai/features/nutrition/repositories/nutrition_targets_repository.dart';
import 'package:smart_fit_ai/features/training/models/workout_day_model.dart';
import 'package:smart_fit_ai/features/training/models/workout_routine_model.dart';
import 'package:smart_fit_ai/features/training/models/workout_session_model.dart';
import 'package:smart_fit_ai/features/training/models/workout_template_model.dart';
import 'package:smart_fit_ai/features/training/providers/workout_session_provider.dart';
import 'package:smart_fit_ai/features/training/repositories/training_repository.dart';
import 'package:smart_fit_ai/features/training/services/periodization_service.dart';
import 'package:smart_fit_ai/features/training/services/training_progress_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Android readiness: real Firebase, Gemini, meals, routines and completed workouts',
    (tester) async {
      Future<void> frames([int seconds = 1]) async {
        for (var i = 0; i < seconds * 5; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
      }

      await app.main();
      await frames(5);
      expect(firebaseBootstrapError.value, isNull);
      expect(AppConfig.hasGeminiApiKey, isTrue);
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final firestore = FirebaseFirestore.instance;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MainScreen)),
      );
      final storage = container.read(localStorageProvider);
      final repository = container.read(trainingRepositoryProvider);
      final periodization = container.read(periodizationServiceProvider);
      final sync = container.read(syncControllerProvider);
      final food = container.read(foodRepositoryProvider);
      final prefix = 'validation_${const Uuid().v4()}';
      final mealId = '${prefix}_meal';
      final workoutId = '${prefix}_workout';
      final exerciseId = '${prefix}_exercise';
      final routineId = '${prefix}_routine';
      final remoteDocuments = <DocumentReference<Map<String, dynamic>>>[
        firestore.collection('meal_logs').doc(mealId),
        firestore.collection('workout_sessions').doc(workoutId),
        firestore
            .collection('training_personal_records')
            .doc('${uid}_$exerciseId'),
        firestore.collection('user_routines').doc(routineId),
      ];
      String? planId;
      String? summaryId;
      try {
        final targets = await container
            .read(nutritionTargetsRepositoryProvider)
            .getOrCreate(uid);
        expect(targets.calories, greaterThan(0));
        final meal = MealLog(
          id: mealId,
          userId: uid,
          date: DateTime.now(),
          mealType: MealType.lunch,
          customName: 'Validación temporal',
          quantityConsumed: 1,
          unit: 'serving',
          totalCalories: 400,
          totalProtein: 30,
          totalCarbs: 40,
          totalFat: 10,
        );
        await food.logMeal(meal);
        final meals = await food.getDailyLogs(DateTime.now(), uid);
        expect(meals.any((item) => item.id == mealId), isTrue);

        final ai = container.read(geminiNutritionServiceProvider);
        final suggestion = await ai.suggestMeal(
          userPrompt:
              'Propón una receta simple de almuerzo de aproximadamente 400 kcal. Incluye cantidades.',
          dailyTotals: const {
            'calories': 400,
            'protein': 30,
            'carbs': 40,
            'fat': 10,
          },
          dailyTargets: const {
            'calories': 2000,
            'protein': 120,
            'carbs': 220,
            'fat': 70,
          },
          digestiveHealth: const DigestiveHealth(
            status: DigestiveHealthStatus.none,
          ),
        );
        expect(
          suggestion['error'],
          isNull,
          reason: 'Gemini debe responder con una receta real',
        );
        expect(suggestion['meal_name'], isNotEmpty);
        expect(suggestion['macros'], isA<Map>());
        debugPrint('VALIDATION: Gemini recipe OK');

        final context = buildNutritionConsultationContext(
          date: DateTime.now(),
          targets: targets,
          meals: meals,
        );
        final answer = await ai.consultPlan(
          context: context,
          messages: [
            NutritionMessage(
              id: 'validation',
              role: 'user',
              text:
                  'En dos frases, indica mi meta de calorías y lo consumido en la fecha del contexto.',
              createdAt: DateTime.now(),
            ),
          ],
        );
        expect(answer, isNotEmpty);
        debugPrint('VALIDATION: contextual Gemini consultant OK');

        final day = WorkoutDayModel(
          id: '${prefix}_day',
          name: 'Lunes',
          weekday: 1,
          trainingTypeIds: const ['type_gym_strength'],
          exercises: [
            ExerciseConfigModel(
              exerciseId: exerciseId,
              sets: const [
                SetConfigModel(setOrder: 1),
                SetConfigModel(setOrder: 2),
                SetConfigModel(setOrder: 3),
              ],
            ),
          ],
        );
        final template = WorkoutTemplateModel(
          id: routineId,
          name: 'Validación temporal de rutina',
          sportId: 'sport_gym',
          days: [day],
        );
        final routine = WorkoutRoutineModel.fromTemplate(
          id: routineId,
          template: template,
        );
        await repository.saveRoutine(routine);
        await storage.enqueueDocument('user_routines', routineId, {
          ...routine.toJson(),
          'user_id': uid,
        });
        expect(
          repository.getRoutines().any((item) => item.id == routineId),
          isTrue,
        );
        final sport = repository.getSports().firstWhere(
          (sport) => sport.id == 'sport_gym',
        );
        final plan = await periodization.generateAndSavePlan(
          userId: uid,
          sport: sport,
          template: template,
          goal: 'Validación temporal de seguimiento',
          totalWeeks: 4,
          distributionLabel: '1 sesión por semana',
        );
        planId = plan.id;
        remoteDocuments.add(
          firestore.collection('training_cycle_plans').doc(planId),
        );
        expect(plan.microcycles.length, 4);
        expect(
          plan.generatedByAi,
          isTrue,
          reason:
              'La periodización debe usar Gemini con identificadores válidos',
        );
        debugPrint('VALIDATION: Gemini training plan OK');

        final notifier = container.read(workoutSessionProvider.notifier);
        notifier.startWorkout(
          routineId,
          day.id,
          template.name,
          uid,
          day.exercises,
        );
        final active = container.read(workoutSessionProvider)!;
        // Keep the validation session identifier explicit for precise cleanup.
        final localWorkout = WorkoutSessionModel(
          id: workoutId,
          localId: workoutId,
          userId: uid,
          routineId: routineId,
          workoutDayId: day.id,
          name: template.name,
          startTime: DateTime.now().subtract(const Duration(minutes: 1)),
          endTime: DateTime.now(),
          exercises: [
            active.exercises.first.copyWith(
              sets: const [
                SetLogModel(
                  setOrder: 1,
                  weightKg: 20,
                  reps: 10,
                  isCompleted: true,
                ),
                SetLogModel(
                  setOrder: 2,
                  weightKg: 40,
                  reps: 5,
                  isCompleted: true,
                ),
                SetLogModel(
                  setOrder: 3,
                  weightKg: 100,
                  reps: 100,
                  isCompleted: false,
                ),
              ],
            ),
          ],
        );
        await storage.saveWorkout(localWorkout);
        final progress = container.read(trainingProgressServiceProvider);
        final completion = await progress.recordCompletedWorkout(localWorkout);
        summaryId = completion.summary.id;
        remoteDocuments.add(
          firestore.collection('training_session_summaries').doc(summaryId),
        );
        expect(completion.summary.totalVolume, 400);
        expect(completion.summary.completionRate, closeTo(2 / 3, .0001));
        expect(completion.achievedRecords.length, 1);
        final updated = (await periodization.getPlans(
          userId: uid,
        )).firstWhere((item) => item.id == planId);
        expect(updated.completedSessionCount, 1);
        await sync.syncPendingData();
        for (
          var attempt = 0;
          attempt < 12 && storage.getSyncEntries().isNotEmpty;
          attempt++
        ) {
          await frames();
          await sync.syncPendingData();
        }
        for (final doc in remoteDocuments) {
          expect(
            (await doc.get(const GetOptions(source: Source.server))).exists,
            isTrue,
            reason:
                'El documento de validación debe persistir en Firebase: ${doc.parent.id}',
          );
        }
        debugPrint(
          'VALIDATION: routines, meals, completed sets, progress and remote persistence OK',
        );

        final nav = find.byType(TabBar);
        await tester.tap(
          find.descendant(of: nav, matching: find.text('NutriApp')),
        );
        await frames(3);
        expect(find.text('Registrar comida'), findsOneWidget);
        final consultant = find.text('Consultar a Gemini');
        await tester.ensureVisible(consultant);
        await tester.tap(consultant);
        await frames(7);
        expect(find.text('Consultor nutricional'), findsOneWidget);
        expect(find.byTooltip('Enviar consulta'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await frames();
        await tester.tap(
          find.descendant(of: nav, matching: find.text('TrackerTreno')),
        );
        await frames();
        expect(find.text('Entrenamiento'), findsOneWidget);
      } finally {
        // Delete only the exact temporary documents created by this test.
        for (final entry in storage.getSyncEntries().entries) {
          final itemId = entry.value['id']?.toString() ?? '';
          if (itemId.contains(prefix) ||
              itemId == planId ||
              itemId == summaryId) {
            await storage.acknowledgeSyncEntry(
              entry.key,
              (entry.value['revision'] ?? entry.value['timestamp']) as String?,
            );
          }
        }
        for (final doc in remoteDocuments) {
          await doc.delete();
        }
        await Hive.box(LocalStorageService.routineBoxName).delete(routineId);
        await Hive.box(LocalStorageService.workoutBoxName).delete(workoutId);
        await Hive.box(
          LocalStorageService.personalRecordBoxName,
        ).delete(exerciseId);
        if (planId != null) {
          await Hive.box(
            LocalStorageService.trainingPlanBoxName,
          ).delete(planId);
        }
        if (summaryId != null) {
          await Hive.box(
            LocalStorageService.workoutSummaryBoxName,
          ).delete(summaryId);
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}
