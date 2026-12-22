import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:smart_fit_ai/core/services/app_config.dart';
import 'package:smart_fit_ai/core/services/app_auth_service.dart';
import 'package:smart_fit_ai/core/services/firebase_seed_service.dart';
import 'package:smart_fit_ai/core/services/local_storage_service.dart';
import 'package:smart_fit_ai/features/training/repositories/training_repository.dart';
import 'package:smart_fit_ai/firebase_options.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('firebase real: auth y seeds base', (tester) async {
    await AppConfig.load();

    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }

    final localStorage = LocalStorageService();
    await localStorage.init();
    final trainingRepository = TrainingRepository(localStorage);
    final authService = AppAuthService(
      FirebaseAuth.instance,
      FirebaseFirestore.instance,
    );

    final user = await authService.ensureSignedIn();
    final seedService = FirebaseSeedService(
      FirebaseFirestore.instance,
      trainingRepository,
    );
    await seedService.seedAndSync(userId: user.uid);

    expect(FirebaseAuth.instance.currentUser, isNotNull);
    expect(FirebaseAuth.instance.currentUser?.email, AppAuthService.seedEmail);

    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    expect(userDoc.exists, isTrue);

    final sportsDoc = await FirebaseFirestore.instance
        .collection('catalog_sports')
        .doc('sport_gym')
        .get();
    expect(sportsDoc.exists, isTrue);

    final templateDoc = await FirebaseFirestore.instance
        .collection('catalog_workout_templates')
        .doc('tpl_hybrid_vbt_karate')
        .get();
    expect(templateDoc.exists, isTrue);

    final mealLogs = await FirebaseFirestore.instance
        .collection('meal_logs')
        .where('user_id', isEqualTo: user.uid)
        .limit(5)
        .get();
    expect(mealLogs.docs.isNotEmpty, isTrue);

    final streakDoc = await FirebaseFirestore.instance
        .collection('user_streaks')
        .doc(user.uid)
        .get();
    expect(streakDoc.exists, isTrue);
  });
}
