# TrackerFit (SmartFit AI) — Code Wiki

- Repo root: [TrackerFit](file:///d:/ProgramasFlutter/TrackerFit)
- App entrypoint: [main.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/main.dart)

## Pages

- [Architecture](file:///d:/ProgramasFlutter/TrackerFit/docs/wiki/architecture.md)
- [Core Layer](file:///d:/ProgramasFlutter/TrackerFit/docs/wiki/core-layer.md)
- [Features](file:///d:/ProgramasFlutter/TrackerFit/docs/wiki/features.md)
- [State Management (Riverpod)](file:///d:/ProgramasFlutter/TrackerFit/docs/wiki/state-management.md)
- [Data Models](file:///d:/ProgramasFlutter/TrackerFit/docs/wiki/data-models.md)
- [External Integrations](file:///d:/ProgramasFlutter/TrackerFit/docs/wiki/integrations.md)
- [Run & Build](file:///d:/ProgramasFlutter/TrackerFit/docs/wiki/running.md)

## High-Level Summary

- Platform: Flutter (multi-platform: Android/iOS/Web/Windows)
- State management + DI: Riverpod ([flutter_riverpod](file:///d:/ProgramasFlutter/TrackerFit/pubspec.yaml#L30))
- Local persistence: Hive ([hive_flutter](file:///d:/ProgramasFlutter/TrackerFit/pubspec.yaml#L38)) via [LocalStorageService](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/local_storage_service.dart)
- Remote persistence: Firebase (Firestore/Auth) initialized in [main.dart](file:///d:/ProgramasFlutter/TrackerFit/lib/main.dart#L22-L29)
- External data source: OpenFoodFacts (HTTP) via [FoodRepository](file:///d:/ProgramasFlutter/TrackerFit/lib/features/nutrition/repositories/food_repository.dart)
- AI: Google Gemini via [GeminiNutritionService](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/gemini_service.dart) and [GeminiTrainingCoach](file:///d:/ProgramasFlutter/TrackerFit/lib/core/services/gemini_training_service.dart)

