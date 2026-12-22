# Features

## Home (App Shell)

- Files:
  - Tabs container: [main_screen.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/home/presentation/screens/main_screen.dart)
  - Confetti overlay: [celebration_overlay.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/presentation/widgets/celebration_overlay.dart)
- Responsibility:
  - Provides a bottom navigation shell using an `IndexedStack` to keep tab state alive
  - Wraps all tabs in `CelebrationOverlay` to enable “global” celebratory UI effects

## Nutrition

- Main screen: [nutrition_dashboard.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/presentation/screens/nutrition_dashboard.dart)
- Logging screen: [food_logger_screen.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/presentation/screens/food_logger_screen.dart)
- State providers: [nutrition_provider.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/presentation/providers/nutrition_provider.dart)
- Repository: [food_repository.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart)
- Models: [food_product.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/models/food_product.dart), [meal_log.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/models/meal_log.dart)

### Responsibilities

- Fetch food by barcode with a cache-first strategy:
  - Cache lookup: `food_products/{barcode}` via [getFoodByBarcode](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L19-L35)
  - Fallback: OpenFoodFacts HTTP call in [_fetchFromOpenFoodFacts](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L37-L74)
  - Write-through cache back into Firestore via [_cacheProduct](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L84-L90)
- Persist meal logs into Firestore: [logMeal](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L106-L108)
- Read daily logs via a date-range query: [getDailyLogs](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L110-L123)
- Aggregate day totals in UI via [nutritionSummaryProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/presentation/providers/nutrition_provider.dart#L19-L47)

## Training

- Main screen: [training_screen.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/presentation/screens/training_screen.dart)
- Workout player: [workout_player_screen.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/presentation/screens/workout_player_screen.dart)
- Program details: [workout_program_detail_screen.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/presentation/screens/workout_program_detail_screen.dart)
- Workout completion: [workout_complete_screen.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/presentation/screens/workout_complete_screen.dart)
- “Maintainers” (CRUD master data): [maintainers](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/presentation/screens/maintainers)
- Repository (Hive): [training_repository.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/repositories/training_repository.dart)
- Seed data: [seed_data.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/repositories/seed_data.dart)
- Session state machine: [workout_session_provider.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart)
- Models: [training/models](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/models)

### Responsibilities

- Maintain training reference data (sports/types/muscles/exercises/templates) locally in Hive:
  - Sports CRUD: [getSports/saveSport/deleteSport](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/repositories/training_repository.dart#L20-L35)
  - Templates CRUD: [getTemplates/saveTemplate/deleteTemplate](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/repositories/training_repository.dart#L84-L98)
- Manage an in-progress workout session with nested exercise/set logs:
  - Session initialization: [startWorkout](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart#L17-L60)
  - Mutations: [addExerciseLog](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart#L62-L75), [addSetToExercise](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart#L77-L94), [updateSetLog](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart#L96-L113)
  - Persist on completion: [endWorkout](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart#L115-L121)

## Gamification

- Service + providers: [gamification_service.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart)
- UI widgets: [streak_flame.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/presentation/widgets/streak_flame.dart), [celebration_overlay.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/presentation/widgets/celebration_overlay.dart)
- Models: [gamification_models.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/models/gamification_models.dart)

### Responsibilities

- Track a user streak in Firestore (requires `FirebaseAuth.currentUser`):
  - Read or create default: [getUserStreak](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L22-L44)
  - Update once per day: [updateStreak](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L46-L101)
- Store personal records and achievements:
  - PR check/write: [checkPersonalRecord](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L104-L134)
  - Achievements listing: [getMyAchievements](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L137-L160)

## Profile

- Screen: [profile_screen.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/profile/presentation/screens/profile_screen.dart)
- Responsibility:
  - Shows user profile UI and reads the user streak via [streakProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L10-L13)

