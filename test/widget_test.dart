import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_fit_ai/core/services/app_auth_service.dart';
import 'package:smart_fit_ai/core/services/gemini_nutrition_service.dart';
import 'package:smart_fit_ai/features/nutrition/models/nutrition_consultation.dart';
import 'package:smart_fit_ai/features/nutrition/presentation/screens/nutrition_consultant_screen.dart';
import 'package:smart_fit_ai/features/nutrition/repositories/nutrition_consultation_repository.dart';

class _ConversationRepository implements NutritionConsultationRepository {
  @override
  Future<List<NutritionMessage>> load(String userId) async => [
    NutritionMessage(
      id: 'saved',
      role: 'model',
      text: 'Tu conversación guardada.',
      createdAt: DateTime(2026, 11, 5),
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'Consultant restores history and shows a configuration error when no API key is available',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserIdProvider.overrideWithValue('user'),
            nutritionConsultationRepositoryProvider.overrideWithValue(
              _ConversationRepository(),
            ),
            geminiNutritionServiceProvider.overrideWithValue(
              GeminiNutritionService(''),
            ),
          ],
          child: MaterialApp(
            home: NutritionConsultantScreen(date: DateTime(2026, 11, 5)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tu conversación guardada.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '¿Qué puedo cenar?');
      await tester.tap(find.byTooltip('Enviar consulta'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'El consultor Gemini no está configurado en esta instalación.',
        ),
        findsOneWidget,
      );
    },
  );
}
