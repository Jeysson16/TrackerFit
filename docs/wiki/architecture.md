# Architecture

## Folder Layout

- `lib/`
  - `core/`: cross-cutting services + utilities used across features
    - Services: [core/services](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services)
    - Utils: [core/utils](file:///d:/ProgramasFlutter/TrackerFit/lib/core/utils)
  - `features/`: feature-first modules (each typically contains `models/`, `repositories/`, `presentation/`)
    - [features/home](file:///d:/ProgramasFlutter/TrackerFit/lib/features/home)
    - [features/nutrition](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition)
    - [features/training](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training)
    - [features/gamification](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification)
    - [features/profile](file:///d:/ProgramasFlutter/TrackerFit/lib/features/profile)

## Startup & Composition Root

- Bootstrap sequence (simplified) in [main()](file:///d:/ProgramasFlutter/TrackerFit/lib/main.dart#L11-L32)
  - Initializes Hive via [LocalStorageService.init](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart#L22-L32)
  - Seeds training master data via [seedKarateGymHybridPlan](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/repositories/seed_data.dart) using [TrainingRepository](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/repositories/training_repository.dart)
  - Initializes Firebase via [Firebase.initializeApp](file:///d:/ProgramasFlutter/TrackerFit/lib/main.dart#L22-L29) using [firebase_options.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/firebase_options.dart)
  - Wraps the app in Riverpod `ProviderScope` and renders `MyApp`

## Navigation Shell

- Main tab container: [MainScreen](file:///d:/ProgramasFlutter/TrackerFit/lib/features/home/presentation/screens/main_screen.dart)
  - Tabs: Nutrition ([NutritionDashboard](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/presentation/screens/nutrition_dashboard.dart)), Training ([TrainingScreen](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/presentation/screens/training_screen.dart)), Profile ([ProfileScreen](file:///d:/ProgramasFlutter/TrackerFit/lib/features/profile/presentation/screens/profile_screen.dart))
  - Wraps all tabs with [CelebrationOverlay](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/presentation/widgets/celebration_overlay.dart) (confetti overlay)

## Architectural Style (What This Repo Implements)

- Feature-first organization with a “clean-ish” separation:
  - Presentation: `features/**/presentation/**` (screens/widgets)
  - State + DI: Riverpod providers in `features/**/presentation/providers/**` and `features/**/providers/**`
  - Data: repositories in `features/**/repositories/**`
  - Models: `features/**/models/**` (many with `freezed` + `json_serializable`)
- Cross-cutting services under `core/services/`:
  - Local persistence (Hive) and offline queueing
  - Sync orchestration (connectivity → upload)
  - Notifications
  - AI integrations

## Data & Dependency Flow (Typical Patterns)

### Nutrition flow (Barcode → Food Product → Meal Logs)

- UI triggers repository call (e.g., barcode scan / search) → [FoodRepository.getFoodByBarcode](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L19-L35)
- Repository tries Firestore cache first → falls back to OpenFoodFacts HTTP → caches back to Firestore
- Meal logging writes to Firestore via [FoodRepository.logMeal](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L106-L108)
- UI reads daily logs via [dailyLogsProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/presentation/providers/nutrition_provider.dart#L11-L17) and aggregates macros via [nutritionSummaryProvider](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/presentation/providers/nutrition_provider.dart#L19-L47)

### Training flow (Template → Workout Session → Local Save → Optional Sync)

- Training master data & templates are local-first (Hive):
  - CRUD via [TrainingRepository](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/repositories/training_repository.dart)
  - Seeded once at startup via [seed_data.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/repositories/seed_data.dart)
- Active workout session is in-memory state:
  - Session lifecycle in [WorkoutSessionNotifier](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart)
  - Persist-on-complete via [LocalStorageService.saveWorkout](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart#L35-L48)
- Optional offline-first sync:
  - Save adds item into Hive `sync_queue` box when `syncedAt` is null: [LocalStorageService.saveWorkout](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart#L45-L47)
  - Connectivity watcher triggers upload: [SyncController](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/sync_controller.dart#L17-L26)
  - Upload writes into Firestore `workout_sessions` by `localId`: [SyncController._syncWorkout](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/sync_controller.dart#L62-L91)

### Gamification flow (Streaks / PRs / Achievements)

- Reads and writes Firestore documents based on the authenticated user:
  - Streak read/create: [GamificationService.getUserStreak](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L22-L44)
  - Streak update: [GamificationService.updateStreak](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L46-L101)
  - PR checks: [checkPersonalRecord](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L104-L134)
  - Achievements: [getMyAchievements](file:///d:/ProgramasFlutter/TrackerFit/lib/features/gamification/services/gamification_service.dart#L137-L160)

## Notable Repo Artifacts

- Firebase config: [firebase.json](file:///d:/ProgramasFlutter/TrackerFit/firebase.json), [google-services.json](file:///d:/ProgramasFlutter/TrackerFit/android/app/google-services.json)
- Supabase SQL schema/migrations exist but are not wired into Flutter runtime code:
  - [supabase/gamification_schema.sql](file:///d:/ProgramasFlutter/TrackerFit/supabase/gamification_schema.sql)
  - [supabase/migrations](file:///d:/ProgramasFlutter/TrackerFit/supabase/migrations)

