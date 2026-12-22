import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/core/services/app_auth_service.dart';
import 'package:smart_fit_ai/core/services/gemini_quick_chat_service.dart';
import 'package:smart_fit_ai/core/services/notification_service.dart';
import 'package:smart_fit_ai/features/gamification/models/gamification_models.dart';
import 'package:smart_fit_ai/features/gamification/presentation/widgets/streak_flame.dart';
import 'package:smart_fit_ai/features/home/presentation/widgets/module_header.dart';
import 'package:smart_fit_ai/features/notifications/presentation/screens/notifications_sheet.dart';
import 'package:smart_fit_ai/features/nutrition/models/nutrition_targets.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/providers/nutrition_provider.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/screens/nutrition_dashboard.dart';
import 'package:smart_fit_ai/features/nutrition/repositories/food_repository.dart';
import 'package:smart_fit_ai/features/nutrition/repositories/peruvian_food_catalog.dart';
import 'package:smart_fit_ai/features/training/models/exercise_model.dart';
import 'package:smart_fit_ai/features/training/models/workout_day_model.dart';
import 'package:smart_fit_ai/features/training/models/workout_session_model.dart';
import 'package:smart_fit_ai/features/training/presentation/screens/workout_player_screen.dart';
import 'package:smart_fit_ai/features/training/providers/workout_session_provider.dart';
import 'package:smart_fit_ai/features/training/services/training_progress_service.dart';
import 'package:smart_fit_ai/core/services/local_storage_service.dart';

class _FakeNotificationService extends NotificationService {
  int scheduledCount = 0;
  int cancelledCount = 0;
  int instantCount = 0;

  @override
  Future<void> init() async {}

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    String channelId = 'daily_reminders_channel',
    String channelName = 'Recordatorios diarios',
    String channelDescription =
        'Recordatorios diarios de entrenamiento y alimentación',
  }) async {
    scheduledCount++;
  }

  @override
  Future<void> cancelNotification(int id) async {
    cancelledCount++;
  }

  @override
  Future<void> showInstantNotification(
    String title,
    String body, {
    int id = 0,
  }) async {
    instantCount++;
  }
}

class _FakeQuickChatService extends GeminiQuickChatService {
  QuickAiMode? lastMode;
  Map<String, dynamic>? lastContext;
  String? lastQuestion;

  _FakeQuickChatService() : super('configured-test-key');

  @override
  Future<String> sendMessage({
    required QuickAiMode mode,
    required Map<String, dynamic> context,
    required List<QuickAiMessage> history,
  }) async {
    lastMode = mode;
    lastContext = context;
    lastQuestion = history.last.text;
    return 'Respuesta rápida para ${mode.name}';
  }
}

class _UnusedFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Firestore should not be called in widget tests');
}

class _UnusedProgress implements TrainingProgressService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeLocalStorage extends LocalStorageService {
  @override
  List<WorkoutSessionModel> getAllWorkouts() => const [];
}

void main() {
  testWidgets(
    'Header muestra botones de Chat rápido IA, Notificaciones con badge y Perfil sin overflow en pantalla angosta',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var aiOpened = false;
      var notificationsOpened = false;
      var profileOpened = false;

      await tester.pumpWidget(
        MaterialApp(
          home: DefaultTabController(
            length: 2,
            initialIndex: 1,
            child: Scaffold(
              body: Column(
                children: [
                  ModuleHeader(
                    unreadNotificationsCount: 3,
                    onAiChat: () => aiOpened = true,
                    onNotifications: () => notificationsOpened = true,
                    onProfile: () => profileOpened = true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byTooltip('Chat rápido IA'), findsOneWidget);
      expect(find.byTooltip('Notificaciones'), findsOneWidget);
      expect(find.byTooltip('Perfil'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);

      await tester.tap(find.byTooltip('Chat rápido IA'));
      await tester.tap(find.byTooltip('Notificaciones'));
      await tester.tap(find.byTooltip('Perfil'));

      expect(aiOpened, isTrue);
      expect(notificationsOpened, isTrue);
      expect(profileOpened, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Centro de notificaciones permite marcar leídas, probar aviso y alternar recordatorios',
    (tester) async {
      final fakeService = _FakeNotificationService();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationServiceProvider.overrideWithValue(fakeService),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showNotificationsSheet(context),
                    child: const Text('Abrir notificaciones'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir notificaciones'));
      await tester.pumpAndSettle();

      expect(find.text('Notificaciones'), findsOneWidget);
      expect(find.text('Leer todo'), findsOneWidget);

      await tester.tap(find.text('Leer todo'));
      await tester.pumpAndSettle();
      expect(find.text('Todo al día'), findsOneWidget);

      await tester.tap(find.text('Recordatorios'));
      await tester.pumpAndSettle();
      expect(find.text('Hora de entrenar'), findsOneWidget);
      expect(find.text('Registra tu desayuno'), findsOneWidget);

      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Enviar notificación de prueba'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Enviar notificación de prueba'));
      await tester.pumpAndSettle();
      expect(fakeService.instantCount, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Chat rápido IA funciona en medio de la rutina con contexto del ejercicio activo',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final fakeAi = _FakeQuickChatService();
      final fakeStorage = _FakeLocalStorage();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('test-user'),
            localStorageProvider.overrideWithValue(fakeStorage),
            geminiQuickChatServiceProvider.overrideWithValue(fakeAi),
            workoutSessionProvider.overrideWith(
              (ref) => WorkoutSessionNotifier(fakeStorage, _UnusedProgress()),
            ),
          ],
          child: const MaterialApp(
            home: WorkoutPlayerScreen(
              routineId: 'routine-1',
              routineName: 'Fuerza Tren Inferior',
              day: WorkoutDayModel(
                id: 'day-1',
                name: 'Lunes',
                exercises: [
                  ExerciseConfigModel(
                    exerciseId: 'squat-1',
                    prescription: '3 × 8 RPE 8',
                    sets: [
                      SetConfigModel(
                        setOrder: 1,
                        targetRepsMin: 8,
                        targetRepsMax: 8,
                      ),
                    ],
                  ),
                ],
              ),
              exercisesDetails: [
                ExerciseModel(
                  id: 'squat-1',
                  name: 'Sentadilla trasera',
                  sportId: 'gym',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Sentadilla trasera'), findsOneWidget);
      expect(find.byTooltip('Chat IA'), findsOneWidget);

      await tester.tap(find.byTooltip('Chat IA'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Chat rápido · Rutina'), findsOneWidget);
      expect(find.text('En vivo: Sentadilla trasera'), findsOneWidget);

      await tester.tap(find.text('¿Subo o mantengo peso en esta serie?'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(fakeAi.lastMode, QuickAiMode.workout);
      expect(
        (fakeAi.lastContext?['sesion_activa'] as Map?)?['ejercicio_actual'],
        'Sentadilla trasera',
      );
      expect(find.text('Respuesta rápida para workout'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Chat rápido IA está accesible en la parte de alimentación y responde en modo nutrición',
    (tester) async {
      await tester.runAsync(() => PeruvianFoodCatalog().getAll());
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final fakeAi = _FakeQuickChatService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('test-user'),
            geminiQuickChatServiceProvider.overrideWithValue(fakeAi),
            foodRepositoryProvider.overrideWithValue(
              FoodRepository(_UnusedFirestore()),
            ),
            streakProvider.overrideWith(
              (ref) async => const UserStreak(userId: 'test-user'),
            ),
            dailyLogsProvider.overrideWith((ref) async => []),
            nutritionTargetsProvider.overrideWith(
              (ref) async => const NutritionTargets(
                calories: 2100,
                protein: 150,
                carbs: 220,
                fat: 65,
              ),
            ),
          ],
          child: const MaterialApp(home: NutritionDashboard()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chat rápido IA'), findsOneWidget);
      expect(find.byTooltip('Chat rápido IA de alimentación'), findsOneWidget);

      await tester.tap(find.text('Chat rápido IA'));
      await tester.pumpAndSettle();

      expect(find.text('Chat rápido · Alimentación'), findsOneWidget);
      await tester.tap(
        find.text('¿Qué me falta comer hoy según mis macros?'),
      );
      await tester.pumpAndSettle();

      expect(fakeAi.lastMode, QuickAiMode.nutrition);
      expect(find.text('Respuesta rápida para nutrition'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
