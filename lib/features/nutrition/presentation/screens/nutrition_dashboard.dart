import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../widgets/daily_macro_panel.dart';
import '../widgets/food_visual_badge.dart';
import '../widgets/hydration_tracker_card.dart';
import '../widgets/nutrition_plan_breakdown_card.dart';
import '../widgets/nutrition_progress_widget.dart';

import '../../../ai_chat/presentation/widgets/quick_ai_chat_sheet.dart';
import '../../../../core/services/app_auth_service.dart';
import '../../../../core/services/gemini_quick_chat_service.dart';
import '../../../../core/utils/nutrition_calculator.dart';
import '../../models/meal_log.dart';
import '../../models/food_product.dart';
import '../../models/digestive_health.dart';
import '../../models/nutrition_targets.dart';
import '../../repositories/food_repository.dart';
import '../../repositories/nutrition_targets_repository.dart';
import '../providers/nutrition_provider.dart';
import '../widgets/digestive_health_fields.dart';
import 'food_logger_screen.dart';
import 'nutrition_history_screen.dart';
import 'nutrition_consultant_screen.dart';

String formatNutritionDateLabel(DateTime selectedDate, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final target = DateUtils.dateOnly(selectedDate);
  final diff = target.difference(today).inDays;
  if (diff == 0) return 'Hoy';
  if (diff == -1) return 'Ayer';
  if (diff == 1) return 'Mañana';
  const weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
  const months = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];
  return '${weekdays[target.weekday - 1]} ${target.day} ${months[target.month - 1]}';
}

class NutritionDashboard extends ConsumerWidget {
  const NutritionDashboard({super.key});

  static const _bg = Color(0xFFF5F7F2);
  static const _deepGreen = Color(0xFF123C32);
  static const _midGreen = Color(0xFF245441);
  static const _softMint = Color(0xFFE6F3E9);
  static const _border = Color(0xFFDFE8E1);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(nutritionSummaryProvider);
    final logsAsync = ref.watch(dailyLogsProvider);
    final featuredFoodsAsync = ref.watch(featuredFoodProductsProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final targetsAsync = ref.watch(nutritionTargetsProvider);

    return Scaffold(
      backgroundColor: _bg,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildWeeklyStrip(context, ref, selectedDate),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  targetsAsync.when(
                    data: (targets) =>
                        DailyMacroPanel(totals: summary, targets: targets),
                    loading: () => const Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (_, __) => Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _border),
                      ),
                      child: const Text('No se pudieron cargar tus metas.'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildQuickActions(context, ref, selectedDate),
                  const SizedBox(height: 14),
                  HydrationTrackerCard(
                    selectedDate: selectedDate,
                    targets: targetsAsync.valueOrNull,
                  ),
                  const SizedBox(height: 20),
                  _sectionHeader(
                    title: DateUtils.isSameDay(selectedDate, DateTime.now())
                        ? 'Comidas de hoy'
                        : 'Comidas · ${formatNutritionDateLabel(selectedDate)}',
                    trailing: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: _midGreen,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _openFoodLogger(context, ref),
                      child: const Text('Registrar'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  logsAsync.when(
                    data: (logs) => _buildUnifiedMealsSection(context, ref, logs),
                    loading: () => const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    error: (err, _) =>
                        Text('No se pudieron cargar tus comidas: $err'),
                  ),
                  const SizedBox(height: 18),
                  if (targetsAsync.valueOrNull case final targets?) ...[
                    NutritionPlanBreakdownCard(
                      targets: targets,
                      initiallyExpanded: false,
                      onRecalculate: () => _openCalculatorSheet(context, ref),
                    ),
                    const SizedBox(height: 16),
                  ],
                  const NutritionProgressWidget(),
                  const SizedBox(height: 20),
                  _sectionHeader(
                    title: 'Alimentos comunes',
                    trailing: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: _midGreen,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _openFoodLogger(context, ref),
                      child: const Text('Explorar'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 150 * MediaQuery.textScalerOf(context).scale(1),
                    child: featuredFoodsAsync.when(
                      data: (foods) => foods.isEmpty
                          ? Container(
                              alignment: Alignment.center,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: _border),
                              ),
                              child: const Text(
                                'Explora frutas y alimentos desde Registrar comida.',
                              ),
                            )
                          : ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: foods.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                final product = foods[index];
                                return _buildRecommendedMealCard(
                                  product,
                                  index,
                                  onTap: () => _openFoodLogger(
                                    context,
                                    ref,
                                    initialQuery: product.productName,
                                  ),
                                );
                              },
                            ),
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (_, __) => Center(
                        child: Text(
                          'No se pudo cargar el catálogo de alimentos.',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildMoreSection(context, ref),
                  const SizedBox(height: 92),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'nutrition_add_meal_fab',
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FoodLoggerScreen(selectedDate: selectedDate),
            ),
          );
        },
        backgroundColor: _midGreen,
        foregroundColor: Colors.white,
        elevation: 2,
        label: const Text(
          'Registrar comida',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        icon: const Icon(Icons.add_rounded),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _sectionHeader({required String title, Widget? trailing}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: _deepGreen,
              letterSpacing: -0.3,
            ),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  String _formatMonthYear(DateTime date, {required bool compact}) {
    const monthsFull = [
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre',
    ];
    const monthsShort = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    final m = compact ? monthsShort[date.month - 1] : monthsFull[date.month - 1];
    return '$m ${date.year}';
  }

  Widget _buildWeeklyStrip(
    BuildContext context,
    WidgetRef ref,
    DateTime selectedDate,
  ) {
    final monday = DateUtils.dateOnly(
      selectedDate,
    ).subtract(Duration(days: selectedDate.weekday - 1));
    const labels = ['Lu', 'Ma', 'Mi', 'Ju', 'Vi', 'Sá', 'Do'];
    final locale = MaterialLocalizations.of(context);
    final compact = MediaQuery.sizeOf(context).width < 380;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _formatMonthYear(selectedDate, compact: compact),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: _deepGreen,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Semana anterior',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 32,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        ref.read(selectedDateProvider.notifier).state =
                            selectedDate.subtract(const Duration(days: 7));
                      },
                      icon: const Icon(Icons.chevron_left, size: 19),
                    ),
                    Tooltip(
                      message: DateUtils.isSameDay(selectedDate, DateTime.now())
                          ? 'Fecha actual'
                          : 'Volver a hoy',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          ref.read(selectedDateProvider.notifier).state =
                              DateTime.now();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 6,
                          ),
                          child: Text(
                            formatNutritionDateLabel(selectedDate),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _deepGreen,
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Semana siguiente',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 32,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        ref.read(selectedDateProvider.notifier).state =
                            selectedDate.add(const Duration(days: 7));
                      },
                      icon: const Icon(Icons.chevron_right, size: 19),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Opciones de nutrición',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                visualDensity: VisualDensity.compact,
                onPressed: () => _showNutritionMenu(context, ref, selectedDate),
                icon: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: _border),
                  ),
                  child: const Icon(Icons.tune, size: 18, color: _deepGreen),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (int i = 0; i < 7; i++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final date = monday.add(Duration(days: i));
                      final selected = DateUtils.isSameDay(date, selectedDate);
                      return Semantics(
                        button: true,
                        selected: selected,
                        label: locale.formatFullDate(date),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Material(
                            color: selected ? _deepGreen : Colors.white,
                            borderRadius: BorderRadius.circular(13),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(13),
                              onTap: () {
                                ref.read(selectedDateProvider.notifier).state =
                                    date;
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: ExcludeSemantics(
                                  child: Column(
                                    children: [
                                      Text(
                                        labels[i],
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: selected
                                              ? Colors.white70
                                              : const Color(0xFF56655D),
                                        ),
                                      ),
                                      Text(
                                        '${date.day}',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: selected
                                              ? Colors.white
                                              : const Color(0xFF1F2B25),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions(
    BuildContext context,
    WidgetRef ref,
    DateTime selectedDate,
  ) {
    return Row(
      children: [
        Expanded(
          child: _buildActionCard(
            title: 'Foto comida',
            subtitle: 'Escanear plato',
            icon: Icons.camera_alt_outlined,
            onTap: () => _openFoodLogger(context, ref, initialTab: 0),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Tooltip(
            message: 'Chat rápido IA de alimentación',
            child: _buildActionCard(
              title: 'Chat rápido IA',
              subtitle: 'Macros hoy',
              icon: Icons.auto_awesome_rounded,
              onTap: () => showQuickAiChatSheet(
                context,
                initialMode: QuickAiMode.nutrition,
                nutritionDate: selectedDate,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildActionCard(
            title: 'Consultor IA',
            subtitle: 'Plan y dieta',
            icon: Icons.chat_bubble_outline_rounded,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => NutritionConsultantScreen(date: selectedDate),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: _softMint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: _deepGreen, size: 18),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: _deepGreen,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  void _showNutritionMenu(
    BuildContext context,
    WidgetRef ref,
    DateTime selectedDate,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 18, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Opciones de nutrición',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      color: _deepGreen,
                    ),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.calculate_outlined, color: _midGreen),
                title: const Text('Calcular metas y consideraciones'),
                subtitle: const Text(
                  'Fórmula Mifflin-St Jeor, creatina, agua y salud digestiva',
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _openCalculatorSheet(context, ref);
                },
              ),
              ListTile(
                leading: const Icon(Icons.tune, color: _midGreen),
                title: const Text('Editar metas manualmente'),
                subtitle: const Text('Calorías, proteína, carbos y grasas'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _openTargetsEditorSheet(context, ref);
                },
              ),
              ListTile(
                leading: const Icon(Icons.history_rounded, color: _midGreen),
                title: const Text('Historial y reportes'),
                subtitle: const Text('Estadísticas, días previos y reporte'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NutritionHistoryScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.calendar_today_outlined,
                  color: _midGreen,
                ),
                title: const Text('Elegir otra fecha'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null && context.mounted) {
                    ref.read(selectedDateProvider.notifier).state = picked;
                  }
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openTargetsEditorSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null || userId.isEmpty) return;
    final targets = await ref.read(nutritionTargetsProvider.future);
    if (!context.mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TargetsEditorSheet(
        initial: targets,
        onSave: (updated) async {
          await ref
              .read(nutritionTargetsRepositoryProvider)
              .upsert(userId, updated);
          ref.invalidate(nutritionTargetsProvider);
        },
      ),
    );
  }

  Future<void> _openCalculatorSheet(BuildContext context, WidgetRef ref) async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null || userId.isEmpty) return;
    final targets = await ref.read(nutritionTargetsProvider.future);
    if (!context.mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _NutritionQuestionnaireSheet(
        initial: targets,
        onSave: (updated) async {
          await ref
              .read(nutritionTargetsRepositoryProvider)
              .upsert(userId, updated);
          ref.invalidate(nutritionTargetsProvider);
        },
      ),
    );
  }

  void _openFoodLogger(
    BuildContext context,
    WidgetRef ref, {
    MealType? mealType,
    int initialTab = 1,
    String? initialQuery,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FoodLoggerScreen(
          selectedDate: ref.read(selectedDateProvider),
          initialMealType: mealType,
          initialTab: initialTab,
          initialQuery: initialQuery,
        ),
      ),
    );
  }

  Widget _buildUnifiedMealsSection(
    BuildContext context,
    WidgetRef ref,
    List<MealLog> logs,
  ) {
    final totals = ref.watch(dailyMealTypeSummaryProvider);
    const icons = {
      MealType.breakfast: Icons.wb_sunny_outlined,
      MealType.lunch: Icons.lunch_dining_outlined,
      MealType.dinner: Icons.nightlight_outlined,
      MealType.snack: Icons.apple_outlined,
    };

    return Column(
      children: [
        for (final type in MealType.values) ...[
          Builder(
            builder: (context) {
              final items = logs.where((m) => m.mealType == type).toList();
              final hasLogs = items.isNotEmpty;
              final kcal = (totals[type]?['calories'] ?? 0).round();
              final prot = (totals[type]?['protein'] ?? 0).round();

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: hasLogs ? const Color(0xFFC3DFCB) : _border,
                    ),
                  ),
                  child: Column(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () =>
                            _openFoodLogger(context, ref, mealType: type),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: hasLogs
                                      ? _softMint
                                      : const Color(0xFFF3F6F3),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  icons[type],
                                  size: 18,
                                  color: hasLogs
                                      ? _midGreen
                                      : const Color(0xFF63736B),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _mealTypeLabel(type),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        color: _deepGreen,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      hasLogs
                                          ? '$kcal kcal · ${prot}g P · ${items.length} ${items.length == 1 ? 'alimento' : 'alimentos'}'
                                          : 'Toca + para registrar',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: hasLogs
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: hasLogs
                                            ? _midGreen
                                            : Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip:
                                    'Añadir ${_mealTypeLabel(type).toLowerCase()}',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 34,
                                  minHeight: 34,
                                ),
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _openFoodLogger(
                                  context,
                                  ref,
                                  mealType: type,
                                ),
                                icon: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: hasLogs
                                        ? _softMint
                                        : const Color(0xFFF3F6F3),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.add_rounded,
                                    color: _deepGreen,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (hasLogs) ...[
                        const Divider(
                          height: 1,
                          indent: 14,
                          endIndent: 14,
                          color: Color(0xFFEDF2EE),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                          child: Column(
                            children: [
                              for (var i = 0; i < items.length; i++) ...[
                                if (i > 0)
                                  const Divider(
                                    height: 14,
                                    color: Color(0xFFEDF2EE),
                                  ),
                                _buildLoggedFoodRow(context, ref, items[i], i),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
        if (logs.isEmpty) ...[
          const SizedBox(height: 4),
          _buildEmptyDayCard(context, ref),
        ],
      ],
    );
  }

  Widget _buildRecommendedMealCard(
    FoodProduct product,
    int index, {
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Ink(
        width: 176,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                FoodVisualBadge(
                  name: product.productName,
                  brand: product.brand,
                  foodGroup: product.foodGroup,
                  imageUrl: product.imageUrl,
                  size: 40,
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F6F3),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${product.calories?.round() ?? 0} kcal',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: _deepGreen,
                    ),
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              product.productName,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: _deepGreen,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Text(
              '100g · ${product.proteins100g?.round() ?? 0}g P · ${product.carbs100g?.round() ?? 0}g C',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              product.brand ?? 'Alimento',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyDayCard(BuildContext context, WidgetRef ref) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _softMint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.restaurant_menu_rounded,
                  color: _midGreen,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Tu día empieza con la primera comida',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _deepGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Registra lo que comas para ver aquí tus alimentos y el progreso del día.',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _midGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () =>
                      _openFoodLogger(context, ref, initialTab: 0),
                  icon: const Icon(Icons.photo_camera_outlined, size: 17),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Fotografiar mi primera comida'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _deepGreen,
                side: const BorderSide(color: _border),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => _openFoodLogger(context, ref),
              icon: const Icon(Icons.search_rounded, size: 18),
              label: const Text('Elegir un alimento'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoggedFoodRow(
    BuildContext context,
    WidgetRef ref,
    MealLog log,
    int index,
  ) {
    final displayName =
        log.customName ??
        log.foodName ??
        log.foodProductBarcode ??
        'Alimento registrado';
    final timeLabel = log.formattedTime;
    final waterMl = log.effectiveWaterMl;

    return Dismissible(
      key: ValueKey(log.id ?? '${log.userId}-${log.date}-$index'),
      direction: log.id == null
          ? DismissDirection.none
          : DismissDirection.endToStart,
      background: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.red.shade600,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.centerRight,
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        if (log.id == null || log.id!.isEmpty) return false;
        return await _confirmDeleteMeal(context, displayName);
      },
      onDismissed: (_) async {
        final id = log.id;
        if (id == null || id.isEmpty) return;
        await ref.read(foodRepositoryProvider).deleteMealLog(id);
        ref.invalidate(dailyLogsProvider);
        ref.invalidate(allMealLogsProvider);
        ref.invalidate(recentDaysLogsProvider);
      },
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openEditMealSheet(context, ref, log),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              FoodVisualBadge(name: displayName, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: _deepGreen,
                            ),
                          ),
                        ),
                        if (timeLabel != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF2F6F3),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              timeLabel,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${log.formattedQuantity} · '
                      'P ${(log.totalProtein ?? 0).round()}g · '
                      'C ${(log.totalCarbs ?? 0).round()}g · '
                      'G ${(log.totalFat ?? 0).round()}g'
                      '${waterMl >= 50 ? ' · 💧 ${waterMl.round()} ml' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(log.totalCalories ?? 0).round()}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: _deepGreen,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.local_fire_department_rounded,
                    size: 14,
                    color: _midGreen,
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Opciones de comida',
                    padding: EdgeInsets.zero,
                    iconSize: 18,
                    icon: Icon(
                      Icons.more_vert_rounded,
                      size: 18,
                      color: Colors.grey.shade500,
                    ),
                    onSelected: (action) async {
                      if (action == 'edit') {
                        await _openEditMealSheet(context, ref, log);
                        return;
                      }
                      if (action == 'delete' &&
                          log.id != null &&
                          log.id!.isNotEmpty) {
                        final ok = await _confirmDeleteMeal(
                          context,
                          displayName,
                        );
                        if (!ok) return;
                        await ref
                            .read(foodRepositoryProvider)
                            .deleteMealLog(log.id!);
                        ref.invalidate(dailyLogsProvider);
                        ref.invalidate(allMealLogsProvider);
                        ref.invalidate(recentDaysLogsProvider);
                        return;
                      }
                      if (action.startsWith('move:')) {
                        final targetName = action.substring(5);
                        final targetType = MealType.values.firstWhere(
                          (e) => e.name == targetName,
                          orElse: () => log.mealType,
                        );
                        if (targetType == log.mealType) return;
                        await ref
                            .read(foodRepositoryProvider)
                            .logMeal(log.copyWith(mealType: targetType));
                        ref.invalidate(dailyLogsProvider);
                        ref.invalidate(allMealLogsProvider);
                        ref.invalidate(recentDaysLogsProvider);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '"$displayName" movido a ${_mealTypeLabel(targetType)}.',
                              ),
                            ),
                          );
                        }
                      }
                    },
                    itemBuilder: (_) => [
                      for (final target in MealType.values)
                        if (target != log.mealType)
                          PopupMenuItem(
                            value: 'move:${target.name}',
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.drive_file_move_outline,
                                  size: 18,
                                  color: _midGreen,
                                ),
                                const SizedBox(width: 8),
                                Text('Mover a ${_mealTypeLabel(target)}'),
                              ],
                            ),
                          ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(
                              Icons.edit_calendar_outlined,
                              size: 18,
                              color: _deepGreen,
                            ),
                            SizedBox(width: 8),
                            Text('Editar fecha, hora y porción'),
                          ],
                        ),
                      ),
                      if (log.id != null && log.id!.isNotEmpty)
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: Colors.red.shade600,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Eliminar',
                                style: TextStyle(color: Colors.red.shade700),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmDeleteMeal(BuildContext context, String name) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Eliminar registro'),
            content: Text('¿Eliminar "$name"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red.shade600,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _openEditMealSheet(
    BuildContext context,
    WidgetRef ref,
    MealLog log,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EditMealLogSheet(
        log: log,
        onSave: (updated) async {
          await ref.read(foodRepositoryProvider).logMeal(updated);
          ref.invalidate(dailyLogsProvider);
          ref.invalidate(allMealLogsProvider);
          ref.invalidate(recentDaysLogsProvider);
          if (!context.mounted) return;
          final dateChanged = !DateUtils.isSameDay(updated.date, log.date);
          final typeChanged = updated.mealType != log.mealType;
          if (dateChanged) {
            final targetDate = DateUtils.dateOnly(updated.date);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Registro movido a ${formatNutritionDateLabel(targetDate)}.',
                ),
                action: SnackBarAction(
                  label: 'Ver día',
                  onPressed: () {
                    ref.read(selectedDateProvider.notifier).state = targetDate;
                  },
                ),
              ),
            );
          } else if (typeChanged) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Movido a ${_mealTypeLabel(updated.mealType)}.',
                ),
              ),
            );
          }
        },
        onDelete: (log.id == null || log.id!.isEmpty)
            ? null
            : () async {
                await ref.read(foodRepositoryProvider).deleteMealLog(log.id!);
                ref.invalidate(dailyLogsProvider);
                ref.invalidate(allMealLogsProvider);
                ref.invalidate(recentDaysLogsProvider);
              },
      ),
    );
  }

  Widget _buildMoreSection(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(title: 'Herramientas'),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _border),
          ),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.calculate_outlined,
                  color: _midGreen,
                ),
                title: const Text(
                  'Plan metabólico y salud digestiva',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: const Text(
                  'Recalcula calorías, macros y consideraciones',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: () => _openCalculatorSheet(context, ref),
              ),
              const Divider(height: 1, indent: 56),
              ListTile(
                leading: const Icon(Icons.tune_rounded, color: _midGreen),
                title: const Text(
                  'Editar metas manuales',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: () => _openTargetsEditorSheet(context, ref),
              ),
              const Divider(height: 1, indent: 56),
              ListTile(
                leading: const Icon(Icons.history_rounded, color: _midGreen),
                title: const Text(
                  'Historial y reporte nutricional',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NutritionHistoryScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _mealTypeLabel(MealType mealType) {
    switch (mealType) {
      case MealType.breakfast:
        return 'Desayuno';
      case MealType.lunch:
        return 'Almuerzo';
      case MealType.dinner:
        return 'Cena';
      case MealType.snack:
        return 'Snack';
    }
  }
}

InputDecoration _nutritionFieldDecoration(String label, {String? hint}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: const Color(0xFFF5F8F5),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFD5E1D8)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFD5E1D8)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFF123C32), width: 1.5),
    ),
  );
}

class _TargetsEditorSheet extends StatefulWidget {
  final NutritionTargets initial;
  final Future<void> Function(NutritionTargets targets) onSave;

  const _TargetsEditorSheet({required this.initial, required this.onSave});

  @override
  State<_TargetsEditorSheet> createState() => _TargetsEditorSheetState();
}

class _TargetsEditorSheetState extends State<_TargetsEditorSheet> {
  late final TextEditingController _calories;
  late final TextEditingController _protein;
  late final TextEditingController _carbs;
  late final TextEditingController _fat;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _calories = TextEditingController(
      text: widget.initial.calories.round().toString(),
    );
    _protein = TextEditingController(
      text: widget.initial.protein.round().toString(),
    );
    _carbs = TextEditingController(
      text: widget.initial.carbs.round().toString(),
    );
    _fat = TextEditingController(text: widget.initial.fat.round().toString());
  }

  @override
  void dispose() {
    _calories.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Metas diarias',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF123C32),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _calories,
                  keyboardType: TextInputType.number,
                  decoration: _nutritionFieldDecoration('Calorías (kcal)'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _protein,
                  keyboardType: TextInputType.number,
                  decoration: _nutritionFieldDecoration('Proteína (g)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _carbs,
                  keyboardType: TextInputType.number,
                  decoration: _nutritionFieldDecoration('Carbs (g)'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _fat,
                  keyboardType: TextInputType.number,
                  decoration: _nutritionFieldDecoration('Grasas (g)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF123C32),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _saving
                  ? null
                  : () async {
                      setState(() {
                        _saving = true;
                      });
                      final next = widget.initial.copyWith(
                        calories: double.tryParse(_calories.text) ?? 0,
                        protein: double.tryParse(_protein.text) ?? 0,
                        carbs: double.tryParse(_carbs.text) ?? 0,
                        fat: double.tryParse(_fat.text) ?? 0,
                      );
                      try {
                        await widget.onSave(next);
                      } catch (_) {
                        if (!context.mounted) return;
                        setState(() => _saving = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Revisa tus metas e inténtalo de nuevo. Las calorías deben ser mayores que cero.',
                            ),
                          ),
                        );
                        return;
                      }
                      if (!context.mounted) return;
                      Navigator.pop(context);
                    },
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Guardar metas'),
            ),
          ),
        ],
      ),
    );
  }
}

class _NutritionQuestionnaireSheet extends StatefulWidget {
  final NutritionTargets initial;
  final Future<void> Function(NutritionTargets targets) onSave;

  const _NutritionQuestionnaireSheet({
    required this.initial,
    required this.onSave,
  });

  @override
  State<_NutritionQuestionnaireSheet> createState() =>
      _NutritionQuestionnaireSheetState();
}

class _NutritionQuestionnaireSheetState
    extends State<_NutritionQuestionnaireSheet> {
  final _formKey = GlobalKey<FormState>();
  final _age = TextEditingController();
  final _weight = TextEditingController();
  final _height = TextEditingController();
  Gender _gender = Gender.male;
  ActivityLevel _activity = ActivityLevel.veryActive;
  Goal _goal = Goal.deficit;
  int _trainingDays = 6;
  late DigestiveHealth _digestiveHealth;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _digestiveHealth = widget.initial.digestiveHealth;
    _age.text = widget.initial.age?.toString() ?? '';
    _weight.text = widget.initial.weightKg?.toString() ?? '';
    _height.text = widget.initial.heightCm?.toString() ?? '';
    _gender =
        NutritionCalculator.parseGender(widget.initial.gender) ?? Gender.male;
    _activity =
        NutritionCalculator.parseActivityLevel(widget.initial.activityLevel) ??
        ActivityLevel.veryActive;
    _goal =
        NutritionCalculator.parseGoal(widget.initial.goal) ?? Goal.maintenance;
    _trainingDays = (widget.initial.trainingDaysPerWeek ?? 6).clamp(1, 7);
    _age.addListener(_onInputChanged);
    _weight.addListener(_onInputChanged);
    _height.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _age.removeListener(_onInputChanged);
    _weight.removeListener(_onInputChanged);
    _height.removeListener(_onInputChanged);
    _age.dispose();
    _weight.dispose();
    _height.dispose();
    super.dispose();
  }

  NutritionPlanBreakdown? _tryPreviewPlan() {
    final age = int.tryParse(_age.text.trim());
    final weight = double.tryParse(_weight.text.trim().replaceAll(',', '.'));
    final height = double.tryParse(_height.text.trim().replaceAll(',', '.'));
    if (age == null ||
        age <= 0 ||
        weight == null ||
        weight <= 0 ||
        height == null ||
        height <= 0) {
      return null;
    }
    try {
      return NutritionCalculator.calculateDetailedPlan(
        weightKg: weight,
        heightCm: height,
        age: age,
        gender: _gender,
        activityLevel: _activity,
        goal: _goal,
        trainingDaysPerWeek: _trainingDays,
      );
    } catch (_) {
      return null;
    }
  }

  String _activityLabel(ActivityLevel value) {
    switch (value) {
      case ActivityLevel.sedentary:
        return 'Sedentario · ×1.2';
      case ActivityLevel.lightlyActive:
        return 'Ligero · ×1.375';
      case ActivityLevel.active:
        return 'Moderado · ×1.55';
      case ActivityLevel.veryActive:
        return 'Alto · ×1.725';
      case ActivityLevel.athlete:
        return 'Atleta · ×1.9';
    }
  }

  String _goalLabel(Goal value) {
    switch (value) {
      case Goal.deficit:
        return 'Perder grasa (-15%)';
      case Goal.maintenance:
        return 'Mantener peso';
      case Goal.surplus:
        return 'Ganar masa (+10%)';
    }
  }

  Future<void> _calculate() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final weightKg = double.parse(_weight.text.replaceAll(',', '.'));
    final heightCm = double.parse(_height.text.replaceAll(',', '.'));
    final age = int.parse(_age.text);
    final plan = NutritionCalculator.calculateDetailedPlan(
      weightKg: weightKg,
      heightCm: heightCm,
      age: age,
      gender: _gender,
      activityLevel: _activity,
      goal: _goal,
      trainingDaysPerWeek: _trainingDays,
    );
    final targets = widget.initial.copyWith(
      weightKg: weightKg,
      heightCm: heightCm,
      age: age,
      gender: _gender.name,
      activityLevel: _activity.name,
      activityFactor: _activity.value,
      goal: _goal.name,
      trainingDaysPerWeek: plan.trainingDaysPerWeek,
      bmrCalories: plan.bmrKcal,
      tdeeCalories: plan.tdeeKcal,
      creatineGrams: plan.creatineGrams,
      hydrationLiters: plan.hydrationLiters,
      calories: plan.targets.calories.toDouble(),
      protein: plan.targets.proteinGrams.toDouble(),
      carbs: plan.targets.carbGrams.toDouble(),
      fat: plan.targets.fatGrams.toDouble(),
      digestiveHealth: _digestiveHealth,
    );
    try {
      await widget.onSave(targets);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudieron guardar tus metas. Inténtalo de nuevo.',
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Plan calculado: ${plan.targets.calories} kcal · ${plan.targets.proteinGrams}g P · ${plan.creatineGrams}g creatina · ${plan.hydrationLiters.toStringAsFixed(1)}L agua.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Calcula tus metas nutricionales',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF123C32),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Estima tus calorías, macros diarios y consideraciones de alimentación.',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _numberField(_age, 'Edad', integer: true)),
                  const SizedBox(width: 10),
                  Expanded(child: _numberField(_weight, 'Peso (kg)')),
                  const SizedBox(width: 10),
                  Expanded(child: _numberField(_height, 'Altura (cm)')),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<Gender>(
                initialValue: _gender,
                decoration: _nutritionFieldDecoration(
                  'Sexo biológico para la fórmula',
                ),
                items: const [
                  DropdownMenuItem(
                    value: Gender.male,
                    child: Text('Masculino'),
                  ),
                  DropdownMenuItem(
                    value: Gender.female,
                    child: Text('Femenino'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _gender = value);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<ActivityLevel>(
                initialValue: _activity,
                decoration: _nutritionFieldDecoration('Nivel de actividad'),
                items: ActivityLevel.values
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text(_activityLabel(value)),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _activity = value);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<Goal>(
                initialValue: _goal,
                decoration: _nutritionFieldDecoration('Objetivo'),
                items: Goal.values
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text(_goalLabel(value)),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _goal = value);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _trainingDays,
                decoration: _nutritionFieldDecoration(
                  'Días de entrenamiento por semana',
                ),
                items: [
                  for (var d = 1; d <= 7; d++)
                    DropdownMenuItem(
                      value: d,
                      child: Text('$d ${d == 1 ? 'día' : 'días'} de entreno'),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _trainingDays = value);
                },
              ),
              if (_tryPreviewPlan() case final preview?) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F8F4),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFD2E4D7)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vista previa · ${preview.targets.calories} kcal / día',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: Color(0xFF123C32),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${preview.targets.proteinGrams}g P · ${preview.targets.carbGrams}g C · ${preview.targets.fatGrams}g G',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'BMR: ${preview.bmrKcal} kcal · TDEE: ${preview.tdeeKcal} kcal · Creatina: ${preview.creatineGrams}g · Agua: ${preview.hydrationLiters.toStringAsFixed(1)}L',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              DigestiveHealthFields(
                value: _digestiveHealth,
                enabled: !_saving,
                onChanged: (value) => setState(() => _digestiveHealth = value),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF123C32),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _saving ? null : _calculate,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.calculate_outlined),
                  label: const Text('Calcular y guardar metas'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _numberField(
    TextEditingController controller,
    String label, {
    bool integer = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: _nutritionFieldDecoration(label),
      validator: (value) {
        final parsed = integer
            ? int.tryParse(value ?? '')
            : double.tryParse((value ?? '').replaceAll(',', '.'));
        if (parsed == null || !parsed.isFinite || parsed <= 0) {
          return 'Valor inválido';
        }
        return null;
      },
    );
  }
}

class _EditMealLogSheet extends StatefulWidget {
  const _EditMealLogSheet({
    required this.log,
    required this.onSave,
    this.onDelete,
  });

  final MealLog log;
  final Future<void> Function(MealLog updated) onSave;
  final Future<void> Function()? onDelete;

  @override
  State<_EditMealLogSheet> createState() => _EditMealLogSheetState();
}

class _EditMealLogSheetState extends State<_EditMealLogSheet> {
  static const _deepGreen = Color(0xFF123C32);
  static const _midGreen = Color(0xFF245441);
  static const _softMint = Color(0xFFE6F3E9);
  static const _border = Color(0xFFDFE8E1);

  late final TextEditingController _qtyController;
  late double _quantity;
  late DateTime _date;
  late MealType _mealType;
  String? _mealTime;
  bool _saving = false;

  bool get _isGrams => widget.log.unit.toLowerCase() == 'g' ||
      widget.log.unit.toLowerCase() == 'ml';

  double get _baseQuantity =>
      widget.log.quantityConsumed > 0 ? widget.log.quantityConsumed : 1;

  double get _ratio => _quantity <= 0 ? 0 : _quantity / _baseQuantity;

  @override
  void initState() {
    super.initState();
    _quantity = widget.log.quantityConsumed;
    _date = DateUtils.dateOnly(widget.log.date);
    _mealType = widget.log.mealType;
    _mealTime = widget.log.mealTime;
    _qtyController = TextEditingController(
      text: _isGrams
          ? _quantity.round().toString()
          : _quantity.toStringAsFixed(_quantity % 1 == 0 ? 0 : 1),
    );
    _qtyController.addListener(() {
      final parsed = double.tryParse(
        _qtyController.text.trim().replaceAll(',', '.'),
      );
      setState(() {
        _quantity = parsed != null && parsed.isFinite && parsed > 0 ? parsed : 0;
      });
    });
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  void _setQty(double value) {
    final clamped = _isGrams
        ? value.clamp(5.0, 2000.0)
        : value.clamp(0.25, 20.0);
    _qtyController.text = _isGrams
        ? clamped.round().toString()
        : clamped.toStringAsFixed(clamped % 1 == 0 ? 0 : 1);
  }

  List<String> _presetTimesFor(MealType type) {
    switch (type) {
      case MealType.breakfast:
        return const ['07:30', '08:30', '09:30'];
      case MealType.lunch:
        return const ['12:30', '13:30', '14:30'];
      case MealType.dinner:
        return const ['19:30', '20:30', '21:30'];
      case MealType.snack:
        return const ['10:30', '16:30', '18:00'];
    }
  }

  String _mealLabel(MealType type) {
    switch (type) {
      case MealType.breakfast:
        return 'Desayuno';
      case MealType.lunch:
        return 'Almuerzo';
      case MealType.dinner:
        return 'Cena';
      case MealType.snack:
        return 'Snack';
    }
  }

  Future<void> _pickCustomDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _date = DateUtils.dateOnly(picked));
    }
  }

  Future<void> _pickCustomTime() async {
    final initial = MealLog.parseTime(_mealTime) ?? TimeOfDay.now();
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null && mounted) {
      setState(() => _mealTime = MealLog.formatTimeOfDay(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayName =
        widget.log.customName ??
        widget.log.foodName ??
        widget.log.foodProductBarcode ??
        'Alimento registrado';
    final scaledKcal = (widget.log.totalCalories ?? 0) * _ratio;
    final scaledProt = (widget.log.totalProtein ?? 0) * _ratio;
    final scaledCarbs = (widget.log.totalCarbs ?? 0) * _ratio;
    final scaledFat = (widget.log.totalFat ?? 0) * _ratio;
    final scaledWaterMl = widget.log.effectiveWaterMl * _ratio;
    final today = DateUtils.dateOnly(DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    final isToday = DateUtils.isSameDay(_date, today);
    final isYesterday = DateUtils.isSameDay(_date, yesterday);
    final quickOptions = _isGrams
        ? const [50.0, 100.0, 150.0, 200.0, 250.0]
        : const [0.5, 1.0, 1.5, 2.0];
    final presets = _presetTimesFor(_mealType);

    return SingleChildScrollView(
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                FoodVisualBadge(name: displayName, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    displayName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: _deepGreen,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _softMint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${scaledKcal.round()} kcal',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _deepGreen,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _macroBox(
                    'Proteína',
                    '${scaledProt.round()}g',
                    const Color(0xFF15803D),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _macroBox(
                    'Carbos',
                    '${scaledCarbs.round()}g',
                    const Color(0xFF1D4ED8),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _macroBox(
                    'Grasas',
                    '${scaledFat.round()}g',
                    const Color(0xFFB45309),
                  ),
                ),
              ],
            ),
            if (scaledWaterMl >= 15) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.water_drop_rounded,
                      size: 14,
                      color: Color(0xFF0284C7),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Aporte de agua: ~${scaledWaterMl.round()} ml',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0369A1),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Cantidad',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: _deepGreen,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final q in quickOptions)
                  ChoiceChip(
                    label: Text(
                      _isGrams
                          ? '${q.round()} ${MealLog.formatUnit(widget.log.unit, quantity: q)}'
                          : '${q % 1 == 0 ? q.round() : q} ${MealLog.formatUnit(widget.log.unit, quantity: q)}',
                    ),
                    selected: (_quantity - q).abs() < 0.01,
                    selectedColor: _deepGreen,
                    labelStyle: TextStyle(
                      color: (_quantity - q).abs() < 0.01
                          ? Colors.white
                          : _deepGreen,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    onSelected: (_) => _setQty(q),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                IconButton.outlined(
                  onPressed: () => _setQty(_quantity - (_isGrams ? 25 : 0.5)),
                  icon: const Icon(Icons.remove_rounded),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _qtyController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: _deepGreen,
                    ),
                    decoration: _nutritionFieldDecoration(
                      'Cantidad (${MealLog.formatUnit(widget.log.unit, quantity: _quantity)})',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.outlined(
                  onPressed: () => _setQty(_quantity + (_isGrams ? 25 : 0.5)),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Comida',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: _deepGreen,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: MealType.values.map((type) {
                final selected = _mealType == type;
                return ChoiceChip(
                  label: Text(_mealLabel(type)),
                  selected: selected,
                  selectedColor: _deepGreen,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : _deepGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  onSelected: (_) => setState(() => _mealType = type),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            const Text(
              'Fecha del registro',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: _deepGreen,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Hoy'),
                  selected: isToday,
                  selectedColor: _deepGreen,
                  labelStyle: TextStyle(
                    color: isToday ? Colors.white : _deepGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  onSelected: (_) => setState(() => _date = today),
                ),
                ChoiceChip(
                  label: const Text('Ayer'),
                  selected: isYesterday,
                  selectedColor: _deepGreen,
                  labelStyle: TextStyle(
                    color: isYesterday ? Colors.white : _deepGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  onSelected: (_) => setState(() => _date = yesterday),
                ),
                ActionChip(
                  avatar: const Icon(
                    Icons.calendar_today_rounded,
                    size: 14,
                    color: _midGreen,
                  ),
                  label: Text(
                    !isToday && !isYesterday
                        ? formatNutritionDateLabel(_date)
                        : 'Otra fecha',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _deepGreen,
                    ),
                  ),
                  backgroundColor: _softMint,
                  side: const BorderSide(color: _border),
                  onPressed: _pickCustomDate,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Hora aproximada',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _deepGreen,
                    ),
                  ),
                ),
                if (_mealTime != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.grey.shade600,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => setState(() => _mealTime = null),
                    child: const Text('Quitar hora', style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final preset in presets)
                  ChoiceChip(
                    label: Text(MealLog.formatDisplayTime(preset)),
                    selected: _mealTime == preset,
                    selectedColor: _deepGreen,
                    labelStyle: TextStyle(
                      color: _mealTime == preset ? Colors.white : _deepGreen,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    onSelected: (_) => setState(() => _mealTime = preset),
                  ),
                ActionChip(
                  avatar: const Icon(
                    Icons.schedule_rounded,
                    size: 16,
                    color: _midGreen,
                  ),
                  label: Text(
                    _mealTime != null && !presets.contains(_mealTime)
                        ? MealLog.formatDisplayTime(_mealTime)
                        : 'Otra hora',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _deepGreen,
                    ),
                  ),
                  backgroundColor: _softMint,
                  side: const BorderSide(color: _border),
                  onPressed: _pickCustomTime,
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                if (widget.onDelete != null) ...[
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _saving
                        ? null
                        : () async {
                            final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Eliminar registro'),
                                    content: Text('¿Eliminar "$displayName"?'),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, false),
                                        child: const Text('Cancelar'),
                                      ),
                                      FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: Colors.red.shade600,
                                        ),
                                        onPressed: () =>
                                            Navigator.pop(ctx, true),
                                        child: const Text('Eliminar'),
                                      ),
                                    ],
                                  ),
                                ) ??
                                false;
                            if (!confirmed || !context.mounted) return;
                            setState(() => _saving = true);
                            await widget.onDelete!();
                            if (context.mounted) Navigator.pop(context);
                          },
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Eliminar'),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _deepGreen,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: (_saving || _quantity <= 0)
                        ? null
                        : () async {
                            setState(() => _saving = true);
                            final updated = widget.log.copyWith(
                              date: _date,
                              mealType: _mealType,
                              quantityConsumed: _quantity,
                              totalCalories: scaledKcal,
                              totalProtein: scaledProt,
                              totalCarbs: scaledCarbs,
                              totalFat: scaledFat,
                              waterMl: widget.log.waterMl != null
                                  ? widget.log.waterMl! * _ratio
                                  : null,
                              mealTime: _mealTime,
                              clearMealTime: _mealTime == null,
                            );
                            await widget.onSave(updated);
                            if (context.mounted) Navigator.pop(context);
                          },
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Guardar cambios',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _macroBox(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}
