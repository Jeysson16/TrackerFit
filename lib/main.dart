import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'core/services/app_config.dart';
import 'core/services/app_auth_service.dart';
import 'core/services/bootstrap_status.dart';
import 'core/services/firebase_seed_service.dart';
import 'features/home/presentation/screens/welcome_onboarding_screen.dart';
import 'core/services/local_storage_service.dart';
import 'core/services/notification_service.dart';
import 'features/training/repositories/training_repository.dart';
import 'features/training/repositories/seed_data.dart';
import 'features/training/services/exercise_catalog_api.dart';
import 'features/nutrition/presentation/providers/nutrition_provider.dart';
import 'features/nutrition/repositories/peruvian_food_catalog.dart';
import 'features/gamification/services/gamification_service.dart';
import 'package:http/http.dart' as http;
import 'firebase_options.dart';

final ProviderContainer appProviderContainer = ProviderContainer();
final List<ProviderSubscription<Object?>> _warmSubscriptions = [];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'es_ES';
  appBootstrapState.value = const AppBootstrapState.initial();

  runApp(
    UncontrolledProviderScope(
      container: appProviderContainer,
      child: const MyApp(),
    ),
  );

  unawaited(_bootstrapApp());
}

Future<void> _bootstrapApp() async {
  appBootstrapState.value = const AppBootstrapState(
    stage: AppBootstrapStage.localStorage,
    progress: 0.22,
    message: 'Cargando almacenamiento local...',
  );

  await initializeDateFormatting('es_ES');
  await AppConfig.load();

  final localStorageService = LocalStorageService();
  await localStorageService.init();

  final trainingRepo = TrainingRepository(localStorageService);
  if (trainingRepo.getSports().isEmpty || trainingRepo.getTemplates().isEmpty) {
    await seedKarateGymHybridPlan(trainingRepo);
  }

  appBootstrapState.value = const AppBootstrapState(
    stage: AppBootstrapStage.cloudConnection,
    progress: 0.52,
    message: 'Conectando con tu cuenta...',
    localReady: true,
  );

  var firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 5));

    if (kIsWeb) {
      FirebaseFirestore.instance.settings = const Settings(
        webExperimentalAutoDetectLongPolling: true,
        webExperimentalLongPollingOptions: WebExperimentalLongPollingOptions(
          timeoutDuration: Duration(seconds: 30),
        ),
      );
    }
    firebaseBootstrapError.value = null;
    firebaseReady = Firebase.apps.isNotEmpty;
  } catch (e) {
    debugPrint('Firebase init error: $e');
    firebaseBootstrapError.value = e.toString();
  }

  try {
    await NotificationService().init();
  } catch (e) {
    debugPrint('NotificationService init error: $e');
  }

  if (!firebaseReady) {
    await _warmUpModules();
    appBootstrapState.value = const AppBootstrapState(
      stage: AppBootstrapStage.ready,
      progress: 1.0,
      message: 'Modo local listo',
      localReady: true,
      isReady: true,
      offlineMode: true,
    );
    return;
  }

  appBootstrapState.value = const AppBootstrapState(
    stage: AppBootstrapStage.syncingData,
    progress: 0.78,
    message: 'Sincronizando rutinas y progreso...',
    localReady: true,
  );

  String? signedInUid;
  try {
    final authService = AppAuthService(
      FirebaseAuth.instance,
      FirebaseFirestore.instance,
    );
    final user = await authService.ensureSignedIn().timeout(
      const Duration(seconds: 6),
    );
    signedInUid = user.uid;
    debugPrint('Firebase auth ready for uid=${user.uid}');

    final seedService = FirebaseSeedService(
      FirebaseFirestore.instance,
      trainingRepo,
    );
    try {
      await seedService
          .syncUserOverridesToLocal(user.uid)
          .timeout(const Duration(seconds: 4));
      trainingSyncRevision.value++;
    } catch (error) {
      debugPrint('Sync rápido de rutinas: $error');
    }

    firebaseBootstrapError.value = null;
    await _warmUpModules();
    appBootstrapState.value = const AppBootstrapState(
      stage: AppBootstrapStage.ready,
      progress: 1.0,
      message: '¡Todo listo!',
      localReady: true,
      isReady: true,
    );
  } catch (e) {
    debugPrint('Firebase initial sync error: $e');
    firebaseBootstrapError.value = e.toString();
    signedInUid = FirebaseAuth.instance.currentUser?.uid;
    await _warmUpModules();
    appBootstrapState.value = const AppBootstrapState(
      stage: AppBootstrapStage.ready,
      progress: 1.0,
      message: 'Modo local listo',
      localReady: true,
      isReady: true,
      offlineMode: true,
    );
  }

  if (signedInUid != null) {
    unawaited(_finishBackgroundSync(trainingRepo, signedInUid));
  }
}

/// Precarga los datos que NutriApp y Tracker muestran al abrirse, para que
/// la pantalla principal aparezca ya poblada al terminar el onboarding.
Future<void> _warmUpModules() async {
  appBootstrapState.value = const AppBootstrapState(
    stage: AppBootstrapStage.syncingData,
    progress: 0.88,
    message: 'Preparando NutriApp y Tracker...',
    localReady: true,
  );

  final container = appProviderContainer;

  Future<void> keepAndAwait<T>(ProviderListenable<AsyncValue<T>> provider) {
    final completer = Completer<void>();
    final sub = container.listen<AsyncValue<T>>(provider, (_, next) {
      if (!next.isLoading && !completer.isCompleted) completer.complete();
    }, fireImmediately: true);
    _warmSubscriptions.add(sub);
    return completer.future;
  }

  try {
    // Tracker: repositorio local (rutinas, plantillas, deportes).
    final repo = container.read(trainingRepositoryProvider);
    repo.getTemplates();
    repo.getSports();
    repo.getTrainingTypes();

    await Future.wait<void>([
      // NutriApp: catálogo peruano, metas, comidas del día y destacados.
      PeruvianFoodCatalog().getAll().then((_) {}),
      keepAndAwait(nutritionTargetsProvider),
      keepAndAwait(dailyLogsProvider),
      keepAndAwait(featuredFoodProductsProvider),
      // Perfil / gamificación.
      keepAndAwait(streakProvider),
    ]).timeout(const Duration(seconds: 6));
  } catch (e) {
    debugPrint('Precarga de módulos incompleta: $e');
  }
}

Future<void> _finishBackgroundSync(
  TrainingRepository trainingRepo,
  String userId,
) async {
  try {
    final seedService = FirebaseSeedService(
      FirebaseFirestore.instance,
      trainingRepo,
    );
    await seedService.seedAndSync(userId: userId);
    trainingSyncRevision.value++;
    try {
      await ExerciseCatalogApi(http.Client(), trainingRepo).syncToLocal();
      trainingSyncRevision.value++;
    } catch (error) {
      debugPrint('Exercise catalogue API unavailable: $error');
    }
    debugPrint('Firebase seed and sync completed for uid=$userId');
    firebaseBootstrapError.value = null;
  } catch (e) {
    debugPrint('Firebase background sync error: $e');
    firebaseBootstrapError.value = e.toString();
    try {
      await FirebaseSeedService(
        FirebaseFirestore.instance,
        trainingRepo,
      ).syncUserOverridesToLocal(userId);
    } catch (error) {
      debugPrint('Rutinas locales disponibles: $error');
    }
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartFit AI',
      debugShowCheckedModeBanner: false,
      locale: const Locale('es', 'ES'),
      supportedLocales: const [Locale('es', 'ES'), Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(
          0xFFF5F7FA,
        ), // Light grey background like MacroFactor
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.black,
          primary: Colors.black,
          secondary: const Color(0xFF2196F3),
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: Colors.black,
            fontSize: 24,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.5,
          ),
          iconTheme: IconThemeData(color: Colors.black),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          margin: EdgeInsets.zero,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            textStyle: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.black, width: 1.5),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          prefixIconColor: Colors.grey,
        ),
        textTheme: const TextTheme(
          headlineLarge: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: Colors.black,
            letterSpacing: -1.0,
          ),
          headlineMedium: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.black,
            letterSpacing: -0.5,
          ),
          titleLarge: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.black,
          ),
          bodyLarge: TextStyle(fontSize: 16, color: Colors.black87),
          bodyMedium: TextStyle(fontSize: 14, color: Colors.black54),
        ),
      ),
      home: const WelcomeOnboardingScreen(),
    );
  }
}
