# State Management (Riverpod)

This project uses Riverpod both for dependency injection (constructing services/repositories) and for UI state (selected date, async loads, workout session state machine).

## ProviderScope (root)

- Root composition: [main.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/main.dart#L31-L32)

## Dependency Injection Providers

- Local storage service:
  - Provider: [localStorageProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart#L10)
  - Concrete: [LocalStorageService](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart#L12-L82)
- Training repository:
  - Provider: [trainingRepositoryProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/repositories/training_repository.dart#L10-L13)
  - Concrete: [TrainingRepository](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/repositories/training_repository.dart#L15-L99)
- Food repository:
  - Provider: [foodRepositoryProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L10-L12)
  - Concrete: [FoodRepository](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L14-L124)
- Sync controller:
  - Provider: [syncControllerProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/sync_controller.dart#L6-L9)
  - Concrete: [SyncController](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/sync_controller.dart#L11-L92)
- Notifications:
  - Provider: [notificationServiceProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/notification_service.dart#L6)
  - Concrete: [NotificationService](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/notification_service.dart#L8-L81)
- Gamification:
  - Provider: [gamificationServiceProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L6-L8)
  - Async provider: [streakProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L10-L13)
- Gemini:
  - Nutrition: [geminiServiceProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/gemini_service.dart#L10-L12)
  - Training: [geminiTrainingCoachProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/gemini_training_service.dart#L6-L8)

## UI / Feature State Providers

### Nutrition providers

- Selected day: [selectedDateProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/presentation/providers/nutrition_provider.dart#L7-L9)
- Async daily logs: [dailyLogsProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/presentation/providers/nutrition_provider.dart#L11-L17)
- Derived macro totals: [nutritionSummaryProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/presentation/providers/nutrition_provider.dart#L19-L47)

### Training session provider (StateNotifier)

- Provider: [workoutSessionProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart#L7-L10)
- State machine:
  - `state == null` means “no active workout”
  - `state != null` stores a full [WorkoutSessionModel](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/models/workout_session_model.dart)
- Lifecycle:
  - Create session from a template day config: [startWorkout](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart#L17-L60)
  - Mutate session by adding exercises/sets and updating sets: [addExerciseLog](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart#L62-L75), [addSetToExercise](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart#L77-L94), [updateSetLog](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart#L96-L113)
  - Persist and clear state: [endWorkout](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart#L115-L121)

