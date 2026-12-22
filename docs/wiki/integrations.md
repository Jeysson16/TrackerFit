# External Integrations

## Firebase

### Initialization

- Firebase is initialized at app startup in [main.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/main.dart#L22-L29) using [firebase_options.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/firebase_options.dart).

### Firestore Usage

- Nutrition cache: `food_products/{barcode}` in [FoodRepository](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart)
- Nutrition logs: `meal_logs` collection in [FoodRepository.logMeal](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L106-L108)
- Workouts sync target: `workout_sessions/{localId}` in [SyncController._syncWorkout](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/sync_controller.dart#L62-L91)
- Gamification:
  - `user_streaks/{userId}` in [GamificationService.getUserStreak](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L22-L44)
  - `personal_records` in [checkPersonalRecord](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L104-L134)
  - `achievements` + `user_achievements` in [getMyAchievements](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L137-L160)

### Firebase Auth Usage

- Gamification depends on `FirebaseAuth.currentUser` to resolve `userId`:
  - [GamificationService.getUserStreak](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L22-L25)

## OpenFoodFacts (HTTP)

- Endpoint: `https://world.openfoodfacts.org/api/v0/product/{barcode}.json`
- Accessed by: [FoodRepository._fetchFromOpenFoodFacts](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L37-L74)
- Parse logic:
  - `product_name`, `brands`, `serving_size`, `nutriments` keys
  - Nutrients parsed by [_parseNutrient](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L76-L82)

## Gemini (google_generative_ai)

- Nutrition prompts:
  - [GeminiNutritionService.generateDailyFeedback](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/gemini_service.dart#L22-L70)
  - Prompt is in Spanish; response constrained to ~30 words
- Training prompts:
  - Session feedback: [GeminiTrainingCoach.analyzeSession](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/gemini_training_service.dart#L19-L48)
  - Mesocycle analysis returns JSON: [GeminiTrainingCoach.analyzeMesocycle](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/gemini_training_service.dart#L51-L90)
- API key handling:
  - Gemini and bootstrap credentials are now loaded from `.env` through [app_config.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/app_config.dart)

## Hive (Local Storage)

- Boxes opened in: [LocalStorageService.init](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart#L22-L32)
- Data stored as JSON Maps (not typed Hive adapters):
  - Training master data and templates stored via [TrainingRepository](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/repositories/training_repository.dart)
  - Workouts stored via [LocalStorageService.saveWorkout](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart#L35-L48)

## Local Notifications

- Implementation: [NotificationService](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/notification_service.dart)
- Libraries: `flutter_local_notifications`, `timezone`

## Supabase (SQL artifacts)

- SQL schema/migrations exist in [supabase/](file:///d:/ProgramasFlutter/TrackerFit/supabase), but there is no runtime integration in `lib/` (no Supabase client).
- Likely used for schema planning or a previous backend iteration:
  - [gamification_schema.sql](file:///d:/ProgramasFlutter/TrackerFit/supabase/gamification_schema.sql)
  - [migrations](file:///d:/ProgramasFlutter/TrackerFit/supabase/migrations)
