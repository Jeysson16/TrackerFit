# Core Layer

`lib/core/` hosts cross-cutting services and utilities used by multiple features.

## Services

### LocalStorageService (Hive)

- File: [local_storage_service.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart)
- Responsibility:
  - Initializes Hive boxes used across the app (training master data, templates, workouts, sync queue)
  - Persists completed workout sessions locally
  - Maintains a simple “sync queue” for offline-first uploads
- Key API:
  - [init](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart#L22-L32): opens Hive boxes
  - [saveWorkout](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart#L35-L48): stores workout JSON; enqueues unsynced workouts
  - [getAllWorkouts](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart#L50-L57): reads all workouts from Hive
  - [getSyncQueue](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart#L69-L72), [clearSyncQueue](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart#L79-L82)

### SyncController (Connectivity → Firestore)

- File: [sync_controller.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/sync_controller.dart)
- Responsibility:
  - Watches `connectivity_plus` and triggers background sync when network becomes available
  - Pushes queued workouts into Firestore (`workout_sessions` collection)
- Key API:
  - [init](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/sync_controller.dart#L17-L26): attaches connectivity listener
  - [syncPendingData](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/sync_controller.dart#L28-L60): iterates queue, calls type-specific sync
  - [_syncWorkout](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/sync_controller.dart#L62-L91): uploads the workout and re-saves it locally with `syncedAt`
- Notes:
  - Queue removal is currently “naive”: it clears the whole queue at the end even if some items fail to sync ([syncPendingData](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/sync_controller.dart#L57-L60)).

### NotificationService (Local Notifications)

- File: [notification_service.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/notification_service.dart)
- Responsibility:
  - Initializes local notification plugin and schedules daily reminders
- Key API:
  - [init](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/notification_service.dart#L12-L24): initializes timezone + plugin
  - [scheduleDailyRoutineNotification](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/notification_service.dart#L26-L50): daily notification at a specific time
  - [showInstantNotification](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/notification_service.dart#L68-L80)
- Note:
  - This service defines its own `TimeOfDay` class ([notification_service.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/notification_service.dart#L83-L87)), not Flutter’s `material.TimeOfDay`.

### AI Services (Gemini)

#### GeminiNutritionService

- File: [gemini_service.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/gemini_service.dart)
- Responsibility: generates short Spanish nutrition feedback from meals + macro targets
- Key API:
  - [generateDailyFeedback](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/gemini_service.dart#L22-L70)

#### GeminiTrainingCoach

- File: [gemini_training_service.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/gemini_training_service.dart)
- Responsibility: post-session feedback and 4-week mesocycle recommendation logic
- Key API:
  - [analyzeSession](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/gemini_training_service.dart#L19-L48)
  - [analyzeMesocycle](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/gemini_training_service.dart#L51-L90) (expects JSON-only response; decodes it)
- Note:
  - API keys and bootstrap credentials are resolved from `.env` via [app_config.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/app_config.dart)

## Utilities

### NutritionCalculator

- File: [nutrition_calculator.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/core/utils/nutrition_calculator.dart)
- Responsibility: BMR/TDEE and macro target computation
- Key types:
  - `MacroTargets` (calories + grams)
  - `NutritionCalculator` (calculation functions)
