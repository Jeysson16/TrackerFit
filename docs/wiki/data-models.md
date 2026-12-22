# Data Models

This repo contains two main categories of models:

- Freezed + JSON serializable models (training domain, workout sessions)
- Hand-written JSON models (nutrition domain)

## Training Domain (Freezed)

### WorkoutTemplateModel (Training program template)

- File: [workout_template_model.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/models/workout_template_model.dart)
- Used for: local storage (Hive) and UI program selection
- Key fields:
  - `id`, `name`
  - `sportId` (`sport_id`)
  - `isSmartGenerated` (flag for AI-generated templates)
  - `days: List<WorkoutDayModel>`

### WorkoutDayModel (Day inside a template)

- File: [workout_day_model.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/models/workout_day_model.dart)
- Key fields:
  - `id`, `name`, `isRestDay`
  - `trainingTypeIds` (`training_type_ids`)
  - `exercises: List<ExerciseConfigModel>` (`exercise_configs`)

### ExerciseConfigModel / SetConfigModel (Planned sets)

- File: [workout_day_model.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/models/workout_day_model.dart#L20-L48)
- Represents planned exercise and its planned sets:
  - `ExerciseConfigModel.exerciseId` (`exercise_id`)
  - `SetConfigModel` includes targets such as `target_reps_min`, `target_reps_max`, `target_rir`, plus `rest_seconds`, `duration_seconds`, etc.

### WorkoutSessionModel (Logged workout session)

- File: [workout_session_model.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/models/workout_session_model.dart)
- Used for:
  - In-memory active session state ([WorkoutSessionNotifier](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/providers/workout_session_provider.dart))
  - Local persistence (Hive JSON)
  - Optional sync to Firestore
- Key fields:
  - Identity: `id` (server id), `localId` (`local_id`)
  - Ownership: `userId` (`user_id`)
  - Template linkage: `routineId` (`routine_id`), `workoutDayId` (`workout_day_id`)
  - Timing: `startTime`, `endTime`
  - Sync marker: `syncedAt` (`synced_at`)
  - Nested logs: `exercises: List<ExerciseLogModel>` (`exercise_logs`)

### ExerciseLogModel / SetLogModel (Executed sets)

- File: [workout_session_model.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/training/models/workout_session_model.dart#L33-L66)
- Logs what actually happened during training:
  - `ExerciseLogModel.exerciseId` (`exercise_id`), `orderIndex`, `notes`
  - `SetLogModel` includes `weightKg`, `reps`, `rpe`, `rir`, and timing/rest metadata

## Nutrition Domain (Manual JSON)

### FoodProduct (Cached food lookup)

- File: [food_product.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/models/food_product.dart)
- Stored in Firestore as `food_products/{barcode}` and populated from OpenFoodFacts
- Key fields:
  - `barcode`, `productName` (`product_name`), `brand`, `servingSize`
  - Macros per 100g: `calories`, `proteins100g`, `carbs100g`, `fats100g`
  - `imageUrl`

### MealLog (User meal entry)

- File: [meal_log.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/models/meal_log.dart)
- Stored in Firestore as `meal_logs` documents
- Key fields:
  - `userId` (`user_id`)
  - `date` serialized by [MealLog.toJson](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/models/meal_log.dart#L52-L67) as `YYYY-MM-DD`
  - `mealType` (`meal_type`)
  - Either `foodProductBarcode` or `customName`
  - `quantityConsumed`, `unit`
  - Aggregated totals: `totalCalories`, `totalProtein`, `totalCarbs`, `totalFat`

#### Date query compatibility note

- [MealLog.toJson](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/models/meal_log.dart#L56) stores `date` as `YYYY-MM-DD`.
- [FoodRepository.getDailyLogs](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart#L110-L123) currently uses a `YYYY-MM-DDT23:59:59` upper bound, which may not match date-only values if Firestore compares them lexicographically as strings.

