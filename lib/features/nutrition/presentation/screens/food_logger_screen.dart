import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/services/dictation_button.dart';
import 'recipe_browser.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/app_auth_service.dart';
import '../../../../core/services/gemini_nutrition_service.dart';
import '../../../../core/services/gemini_quick_chat_service.dart';
import '../../../../core/utils/food_water_estimator.dart';
import '../../../ai_chat/presentation/widgets/quick_ai_chat_sheet.dart';

import '../../models/food_product.dart';
import '../../models/digestive_health.dart';
import '../../models/meal_log.dart';
import '../../models/nutrition_targets.dart';
import '../../repositories/food_repository.dart';
import '../../repositories/peruvian_food_catalog.dart';
import '../widgets/food_visual_badge.dart';
import '../widgets/meal_scanner_tab.dart';
import '../../repositories/nutrition_targets_repository.dart';
import '../providers/nutrition_provider.dart';
import '../widgets/digestive_health_fields.dart';

class FoodLoggerScreen extends ConsumerStatefulWidget {
  final DateTime selectedDate;
  final MealType? initialMealType;
  final int initialTab;
  final String? initialQuery;

  const FoodLoggerScreen({
    super.key,
    required this.selectedDate,
    this.initialMealType,
    this.initialTab = 1,
    this.initialQuery,
  });

  @override
  ConsumerState<FoodLoggerScreen> createState() => _FoodLoggerScreenState();
}

class _FoodLoggerScreenState extends ConsumerState<FoodLoggerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  List<FoodProduct> _searchResults = [];
  bool _isLoading = false;
  late MealType _mealType;
  late DateTime _selectedDate;
  late String _selectedTime;
  final TextEditingController _aiPromptController = TextEditingController();
  bool _aiLoading = false;
  Map<String, dynamic>? _aiSuggestion;
  final _aiFormKey = GlobalKey<FormState>();
  DigestiveHealth? _aiDigestiveHealth;
  FoodCategory _category = FoodCategory.all;
  int _searchVersion = 0;
  final List<_StagedFoodEntry> _stagedItems = [];
  final Map<String, TextEditingController> _stagedQtyControllers = {};
  bool _savingStaged = false;

  static const _deepGreen = Color(0xFF123C32);
  static const _midGreen = Color(0xFF245441);
  static const _softMint = Color(0xFFE6F3E9);
  static const _border = Color(0xFFDFE8E1);

  String _productKey(FoodProduct product) =>
      product.barcode.isNotEmpty ? product.barcode : product.productName;

  double get _stagedCalories =>
      _stagedItems.fold(0.0, (sum, item) => sum + item.calories);

  int _stagedIndexFor(FoodProduct product) {
    final key = _productKey(product);
    return _stagedItems.indexWhere((item) => _productKey(item.product) == key);
  }

  TextEditingController _controllerForStaged(
    FoodProduct product,
    double grams,
  ) {
    final key = _productKey(product);
    return _stagedQtyControllers.putIfAbsent(
      key,
      () => TextEditingController(text: grams.round().toString()),
    );
  }

  void _stageFood(FoodProduct product, {double grams = 100, String? mealTime}) {
    HapticFeedback.lightImpact();
    final key = _productKey(product);
    final idx = _stagedIndexFor(product);
    final resolvedTime = mealTime ?? _selectedTime;
    setState(() {
      if (idx >= 0) {
        final updatedGrams = grams;
        _stagedItems[idx] = _StagedFoodEntry(
          product: product,
          grams: updatedGrams,
          mealTime: mealTime ?? _stagedItems[idx].mealTime ?? resolvedTime,
        );
        final controller = _stagedQtyControllers[key];
        final formatted = updatedGrams.round().toString();
        if (controller != null && controller.text != formatted) {
          controller.text = formatted;
        }
      } else {
        _stagedItems.add(
          _StagedFoodEntry(
            product: product,
            grams: grams,
            mealTime: resolvedTime,
          ),
        );
        _stagedQtyControllers[key]?.dispose();
        _stagedQtyControllers[key] = TextEditingController(
          text: grams.round().toString(),
        );
      }
    });
  }

  void _updateStagedGrams(
    FoodProduct product,
    double grams, {
    bool syncController = true,
  }) {
    final idx = _stagedIndexFor(product);
    if (idx < 0) return;
    final clamped = grams.clamp(1.0, 2000.0);
    setState(() {
      _stagedItems[idx] = _StagedFoodEntry(
        product: product,
        grams: clamped,
        mealTime: _stagedItems[idx].mealTime,
      );
    });
    if (syncController) {
      final key = _productKey(product);
      final controller = _stagedQtyControllers[key];
      final formatted = clamped.round().toString();
      if (controller != null && controller.text != formatted) {
        controller.text = formatted;
      }
    }
  }

  void _removeStagedFood(FoodProduct product) {
    HapticFeedback.selectionClick();
    final key = _productKey(product);
    final idx = _stagedIndexFor(product);
    if (idx < 0) return;
    setState(() {
      _stagedItems.removeAt(idx);
    });
    _stagedQtyControllers.remove(key)?.dispose();
  }

  Future<void> _commitStagedFoods() async {
    if (_stagedItems.isEmpty || _savingStaged) return;
    final userId = ref.read(currentUserIdProvider);
    if (userId == null || userId.isEmpty) return;
    setState(() => _savingStaged = true);
    try {
      final repo = ref.read(foodRepositoryProvider);
      for (final item in _stagedItems) {
        final factor = item.grams / 100;
        final log = MealLog(
          userId: userId,
          date: _selectedDate,
          mealType: _mealType,
          foodProductBarcode: item.product.barcode,
          foodName: item.product.productName,
          quantityConsumed: item.grams,
          unit: 'g',
          totalCalories: (item.product.calories ?? 0) * factor,
          totalProtein: (item.product.proteins100g ?? 0) * factor,
          totalCarbs: (item.product.carbs100g ?? 0) * factor,
          totalFat: (item.product.fats100g ?? 0) * factor,
          waterMl: FoodWaterEstimator.estimateForProduct(
            item.product,
            item.grams,
          ),
          mealTime: item.mealTime ?? _selectedTime,
        );
        await repo.logMeal(log);
      }
      ref.invalidate(dailyLogsProvider);
      ref.invalidate(allMealLogsProvider);
      ref.invalidate(recentDaysLogsProvider);
      if (!mounted) return;
      final count = _stagedItems.length;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count == 1
                ? '1 alimento registrado en ${_mealTypeLabel(_mealType).toLowerCase()}.'
                : '$count alimentos registrados en ${_mealTypeLabel(_mealType).toLowerCase()}.',
          ),
        ),
      );
      Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _savingStaged = false);
    }
  }

  void _openStagedTraySheet() {
    if (_stagedItems.isEmpty) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Tu plato (${_stagedItems.length})',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _deepGreen,
                          ),
                        ),
                      ),
                      Text(
                        '${_stagedCalories.round()} kcal',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: _midGreen,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _stagedItems.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, index) {
                        final item = _stagedItems[index];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: FoodVisualBadge(
                            name: item.product.productName,
                            brand: item.product.brand,
                            foodGroup: item.product.foodGroup,
                            imageUrl: item.product.imageUrl,
                            size: 40,
                          ),
                          title: Text(
                            item.product.productName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${item.grams.round()} g · ${item.calories.round()} kcal · ${item.protein.round()}g P',
                          ),
                          trailing: IconButton(
                            tooltip: 'Eliminar del plato',
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: Color(0xFFB91C1C),
                            ),
                            onPressed: () {
                              _removeStagedFood(item.product);
                              setSheetState(() {});
                              if (_stagedItems.isEmpty &&
                                  sheetContext.mounted) {
                                Navigator.pop(sheetContext);
                              }
                            },
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _deepGreen,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _savingStaged
                          ? null
                          : () {
                              Navigator.pop(sheetContext);
                              _commitStagedFoods();
                            },
                      icon: const Icon(Icons.check_rounded),
                      label: Text('Registrar plato (${_stagedItems.length})'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  IconData _mealTypeIcon(MealType type) {
    switch (type) {
      case MealType.breakfast:
        return Icons.wb_sunny_outlined;
      case MealType.lunch:
        return Icons.lunch_dining_outlined;
      case MealType.dinner:
        return Icons.nightlight_outlined;
      case MealType.snack:
        return Icons.apple_outlined;
    }
  }

  String _mealTypeSubtitle(MealType type) {
    switch (type) {
      case MealType.breakfast:
        return 'Mañana';
      case MealType.lunch:
        return 'Mediodía';
      case MealType.dinner:
        return 'Noche';
      case MealType.snack:
        return 'Entre comidas';
    }
  }

  void _openMealTypePicker() {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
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
              const SizedBox(height: 14),
              const Text(
                '¿En qué comida registrarás?',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _deepGreen,
                ),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.05,
                children: MealType.values.map((type) {
                  final selected = _mealType == type;
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _mealType = type);
                      Navigator.pop(sheetContext);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: selected ? _deepGreen : const Color(0xFFF6F9F6),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected ? _deepGreen : _border,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: selected
                                  ? Colors.white.withValues(alpha: 0.14)
                                  : _softMint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              _mealTypeIcon(type),
                              size: 18,
                              color: selected
                                  ? const Color(0xFFB2E9AA)
                                  : _midGreen,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _mealTypeLabel(type),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: selected
                                        ? Colors.white
                                        : _deepGreen,
                                  ),
                                ),
                                Text(
                                  _mealTypeSubtitle(type),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: selected
                                        ? Colors.white70
                                        : Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (selected)
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 17,
                              color: Color(0xFFB2E9AA),
                            ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _mealTypeLabel(MealType type) {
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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.index = widget.initialTab;
    _searchController.text = widget.initialQuery ?? '';
    _selectedDate = DateUtils.dateOnly(widget.selectedDate);
    _selectedTime = MealLog.formatTimeOfDay(TimeOfDay.now());
    _mealType =
        widget.initialMealType ??
        FoodWaterEstimator.suggestMealTypeForTime(TimeOfDay.now());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(selectedDateProvider.notifier).state = _selectedDate;
      _loadInitialFoods();
    });
  }

  String _formatDatePill(DateTime date) {
    final today = DateUtils.dateOnly(DateTime.now());
    final target = DateUtils.dateOnly(date);
    final diff = target.difference(today).inDays;
    if (diff == 0) return 'Hoy';
    if (diff == -1) return 'Ayer';
    if (diff == 1) return 'Mañana';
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
    return '${target.day} ${months[target.month - 1]}';
  }

  Future<void> _pickLogDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      final normalized = DateUtils.dateOnly(picked);
      setState(() => _selectedDate = normalized);
      ref.read(selectedDateProvider.notifier).state = normalized;
    }
  }

  Future<void> _pickLogTime() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showTimePicker(
      context: context,
      initialTime: MealLog.parseTime(_selectedTime) ?? TimeOfDay.now(),
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = MealLog.formatTimeOfDay(picked));
    }
  }

  Future<void> _loadInitialFoods() => _search();

  Future<void> _search({bool dismissKeyboard = false}) async {
    if (!mounted) return;
    if (dismissKeyboard) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
    final version = ++_searchVersion;
    final query = _searchController.text.trim();
    setState(() => _isLoading = true);
    try {
      final repo = ref.read(foodRepositoryProvider);
      final products = int.tryParse(query) != null && query.length > 8
          ? [
              await repo.getFoodByBarcode(query),
            ].whereType<FoodProduct>().toList()
          : await repo.searchFood(query);
      if (mounted && version == _searchVersion) {
        setState(() => _searchResults = products);
      }
    } catch (_) {
      if (mounted && version == _searchVersion) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo completar la búsqueda. Inténtalo de nuevo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted && version == _searchVersion) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _lookupBarcode(String barcode) async {
    if (barcode.isEmpty) return;
    try {
      final product = await ref
          .read(foodRepositoryProvider)
          .getFoodByBarcode(barcode);
      if (!mounted) return;
      if (product != null) {
        _showFoodDetail(product);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se encontró este producto. Puedes fotografiar su etiqueta.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo consultar el código de barras.'),
          ),
        );
      }
    }
  }

  void _showFoodDetail(FoodProduct product) {
    FocusManager.instance.primaryFocus?.unfocus();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => FoodDetailSheet(
        product: product,
        selectedDate: _selectedDate,
        mealType: _mealType,
        initialMealTime: _selectedTime,
        onStageToPlate: (grams, [mealTime]) =>
            _stageFood(product, grams: grams, mealTime: mealTime),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(nutritionSummaryProvider);
    final targets = ref.watch(nutritionTargetsProvider).valueOrNull;
    final currentCals = (summary['calories'] ?? 0) + _stagedCalories;
    final goalCals = (targets?.calories ?? 2000).toDouble();
    final progress = goalCals <= 0
        ? 0.0
        : (currentCals / goalCals).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Cerrar',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    onPressed: () => Navigator.pop(context),
                    icon: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F5F3),
                        shape: BoxShape.circle,
                        border: Border.all(color: _border),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 19,
                        color: _deepGreen,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: _openMealTypePicker,
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: _softMint,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0xFFC3DFCB)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _mealTypeIcon(_mealType),
                            size: 15,
                            color: _deepGreen,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _mealTypeLabel(_mealType),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _deepGreen,
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.unfold_more_rounded,
                            size: 15,
                            color: _midGreen,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      height: 36,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F8F5),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: _border),
                      ),
                      child: Stack(
                        children: [
                          Align(
                            alignment: Alignment.bottomLeft,
                            child: AnimatedFractionallySizedBox(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              widthFactor: progress,
                              child: Container(
                                height: 3.5,
                                color: _midGreen,
                              ),
                            ),
                          ),
                          Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: Text(
                                  '${currentCals.round()} / ${goalCals.round()}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: _deepGreen,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_stagedItems.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: _openStagedTraySheet,
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: _softMint,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: const Color(0xFFBFDDC8)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final item in _stagedItems.take(2))
                              Padding(
                                padding: const EdgeInsets.only(right: 2),
                                child: FoodVisualBadge(
                                  name: item.product.productName,
                                  brand: item.product.brand,
                                  foodGroup: item.product.foodGroup,
                                  imageUrl: item.product.imageUrl,
                                  size: 22,
                                ),
                              ),
                            if (_stagedItems.length > 2)
                              Text(
                                '+${_stagedItems.length - 2}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: _deepGreen,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Chat rápido IA',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      onPressed: () => showQuickAiChatSheet(
                        context,
                        initialMode: QuickAiMode.nutrition,
                        nutritionDate: _selectedDate,
                      ),
                      icon: Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: _deepGreen,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.auto_awesome_rounded,
                          color: Color(0xFFB2E9AA),
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _pickLogDate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F8F5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.calendar_today_rounded,
                              size: 14,
                              color: _midGreen,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Fecha: ${_formatDatePill(_selectedDate)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _deepGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _pickLogTime,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F8F5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 15,
                              color: _midGreen,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Hora: ${MealLog.formatDisplayTime(_selectedTime)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _deepGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TabBar(
              controller: _tabController,
              labelColor: _deepGreen,
              unselectedLabelColor: Colors.grey.shade600,
              indicatorColor: _deepGreen,
              indicatorWeight: 2.5,
              indicatorSize: TabBarIndicatorSize.label,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
              tabs: const [
                Tab(
                  height: 46,
                  text: 'Escanear',
                  icon: Icon(Icons.photo_camera_outlined, size: 18),
                  iconMargin: EdgeInsets.only(bottom: 2),
                ),
                Tab(
                  height: 46,
                  text: 'Buscar',
                  icon: Icon(Icons.search_rounded, size: 18),
                  iconMargin: EdgeInsets.only(bottom: 2),
                ),
                Tab(
                  height: 46,
                  text: 'Asistente',
                  icon: Icon(Icons.auto_awesome, size: 18),
                  iconMargin: EdgeInsets.only(bottom: 2),
                ),
                Tab(
                  height: 46,
                  text: 'Rápido',
                  icon: Icon(Icons.flash_on_rounded, size: 18),
                  iconMargin: EdgeInsets.only(bottom: 2),
                ),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  MealScannerTab(
                    date: _selectedDate,
                    mealType: _mealType,
                    mealTime: _selectedTime,
                    onBarcode: _lookupBarcode,
                  ),
                  _buildSearchTab(),
                  _buildAITab(),
                  _buildQuickAddPlaceholder(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchTab() {
    final foods = _searchResults.where(_category.includes).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: FoodCategory.values
                  .map(
                    (category) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(category.label),
                        selected: _category == category,
                        selectedColor: _deepGreen,
                        labelStyle: TextStyle(
                          color: _category == category
                              ? Colors.white
                              : _deepGreen,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                        onSelected: (_) {
                          FocusManager.instance.primaryFocus?.unfocus();
                          setState(() => _category = category);
                        },
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 2, 18, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _isLoading
                      ? 'Buscando…'
                      : '${foods.length} alimentos disponibles',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Toca + para sumar',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: _midGreen.withValues(alpha: 0.8),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : foods.isEmpty
              ? _buildEmptyState()
              : ListView.separated(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  itemCount: foods.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: Colors.grey.shade200),
                  itemBuilder: (_, index) => _buildFoodItem(foods[index]),
                ),
        ),
        Material(
          color: Colors.white,
          elevation: 8,
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_stagedItems.isNotEmpty) ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _deepGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: _savingStaged ? null : _commitStagedFoods,
                      icon: _savingStaged
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline_rounded),
                      label: Text(
                        'Registrar plato (${_stagedItems.length}) · ${_stagedCalories.round()} kcal',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Ej. papaya, plátano, quinua…',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: IconButton(
                            tooltip: 'Limpiar búsqueda',
                            icon: const Icon(Icons.close_rounded, size: 19),
                            onPressed: () {
                              _searchController.clear();
                              _search(dismissKeyboard: true);
                            },
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF3F6F3),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onSubmitted: (_) => _search(dismissKeyboard: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: _deepGreen,
                        foregroundColor: Colors.white,
                      ),
                      tooltip: 'Buscar alimentos',
                      onPressed: _isLoading
                          ? null
                          : () => _search(dismissKeyboard: true),
                      icon: const Icon(Icons.arrow_forward_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFoodItem(FoodProduct product) {
    final stagedIdx = _stagedIndexFor(product);
    final stagedEntry = stagedIdx >= 0 ? _stagedItems[stagedIdx] : null;
    final isStaged = stagedEntry != null;
    final qtyController = isStaged
        ? _controllerForStaged(product, stagedEntry.grams)
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _showFoodDetail(product),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                FoodVisualBadge(
                  name: product.productName,
                  brand: product.brand,
                  foodGroup: product.foodGroup,
                  imageUrl: product.imageUrl,
                  size: 46,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: _deepGreen,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isStaged
                            ? '${stagedEntry.calories.round()} kcal · '
                                  '${stagedEntry.protein.round()}P · '
                                  '${stagedEntry.grams.round()} g en tu plato'
                            : '${product.calories?.round() ?? 0} kcal · '
                                  '${product.proteins100g?.round() ?? 0}P · '
                                  '${product.carbs100g?.round() ?? 0}C · '
                                  '${product.fats100g?.round() ?? 0}G · 100 g',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isStaged ? _midGreen : Colors.grey.shade600,
                          fontSize: 12,
                          fontWeight: isStaged
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (isStaged)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Eliminar seleccionado',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 34,
                        ),
                        onPressed: () => _removeStagedFood(product),
                        icon: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEECEB),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFF5C6C2),
                            ),
                          ),
                          child: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: Color(0xFFB91C1C),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => _stageFood(product),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F6F3),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: _border),
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        size: 18,
                        color: _deepGreen,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: isStaged
              ? Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F9F6),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFD3E6D8)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.scale_outlined,
                        size: 16,
                        color: _midGreen,
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 82,
                        child: TextField(
                          controller: qtyController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: _deepGreen,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            suffixText: 'g',
                            suffixStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _midGreen,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: _border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: _border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                color: _deepGreen,
                                width: 1.4,
                              ),
                            ),
                          ),
                          onChanged: (raw) {
                            final parsed = double.tryParse(
                              raw.replaceAll(',', '.'),
                            );
                            if (parsed != null &&
                                parsed.isFinite &&
                                parsed > 0) {
                              _updateStagedGrams(
                                product,
                                parsed,
                                syncController: false,
                              );
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final preset in const [50.0, 100.0, 150.0, 200.0])
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      _updateStagedGrams(product, preset);
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 160,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            stagedEntry.grams.round() ==
                                                preset.round()
                                            ? _deepGreen
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color:
                                              stagedEntry.grams.round() ==
                                                  preset.round()
                                              ? _deepGreen
                                              : _border,
                                        ),
                                      ),
                                      child: Text(
                                        '${preset.round()} g',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color:
                                              stagedEntry.grams.round() ==
                                                  preset.round()
                                              ? Colors.white
                                              : _deepGreen,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildEmptyState() => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      const Icon(Icons.manage_search, size: 48, color: Colors.black38),
      const SizedBox(height: 12),
      const Text(
        'No encontramos alimentos con estos filtros',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      const Text(
        'Prueba un nombre más corto o cambia la categoría. También puedes fotografiar la comida.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          _buildSearchSuggestion('papaya'),
          _buildSearchSuggestion('plátano'),
          _buildSearchSuggestion('quinua'),
        ],
      ),
      TextButton.icon(
        onPressed: () => _tabController.animateTo(0),
        icon: const Icon(Icons.photo_camera_outlined),
        label: const Text('Fotografiar mi comida'),
      ),
    ],
  );

  Widget _buildAITab() {
    final summary = ref.watch(nutritionSummaryProvider);
    final targetsAsync = ref.watch(nutritionTargetsProvider);

    return targetsAsync.when(
      data: (targets) {
        return Form(
          key: _aiFormKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Asistente IA',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Planifica el próximo desayuno, almuerzo, cena o snack con tus metas y lo que aún te falta del día.',
                style: TextStyle(color: Colors.grey.shade700, height: 1.35),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.menu_book),
                label: const Text('Buscar recetas'),
                onPressed: _aiLoading
                    ? null
                    : () async {
                        final recipe = await Navigator.push<String>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RecipeBrowser(),
                          ),
                        );
                        if (mounted && recipe != null) {
                          _aiPromptController.text = recipe;
                        }
                      },
              ),
              const SizedBox(height: 14),
              DigestiveHealthFields(
                value: _aiDigestiveHealth ?? targets.digestiveHealth,
                enabled: !_aiLoading,
                onChanged: (value) => setState(() {
                  _aiDigestiveHealth = value;
                  _aiSuggestion = null;
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _aiPromptController,
                enabled: !_aiLoading,
                maxLines: 3,
                decoration: InputDecoration(
                  suffixIcon: DictationButton(
                    controller: _aiPromptController,
                    enabled: !_aiLoading,
                  ),
                  hintText: 'Ej: receta con pollo o macros de un plato de arroz',
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _aiLoading
                      ? null
                      : () => _generateMealSuggestion(targets, summary),
                  child: _aiLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Generar sugerencia'),
                ),
              ),
              const SizedBox(height: 12),
              if (_aiSuggestion != null) _buildAISuggestionCard(_aiSuggestion!),
              if (_aiSuggestion == null && !_aiLoading)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _buildFeatureInfo(
                    icon: Icons.auto_awesome,
                    title: 'Sin sugerencia aún',
                    description:
                        'Escribe lo que te provoca comer y genera una sugerencia ajustada a tus metas del día.',
                    actionLabel: 'Usar ejemplo',
                    onAction: () {
                      setState(() {
                        _aiPromptController.text =
                            'Dame una sugerencia de snack de 300 kcal alto en proteína';
                      });
                    },
                  ),
                ),
            ],
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('No se pudieron cargar metas: $e')),
    );
  }

  Future<void> _generateMealSuggestion(
    NutritionTargets targets,
    Map<String, double> summary,
  ) async {
    if (!_aiFormKey.currentState!.validate()) return;
    final request = _aiPromptController.text.trim();
    if (request.isEmpty) return;
    final userId = ref.read(currentUserIdProvider);
    if (userId == null || userId.isEmpty) return;
    final health = _aiDigestiveHealth ?? targets.digestiveHealth;
    if (!health.isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Indica la condición digestiva antes de generar la sugerencia.',
          ),
        ),
      );
      return;
    }
    final userPrompt = 'Momento: ${_mealType.name}. $request';
    setState(() {
      _aiLoading = true;
      _aiSuggestion = null;
    });
    try {
      if (_aiDigestiveHealth != null) {
        await ref
            .read(nutritionTargetsRepositoryProvider)
            .upsert(userId, targets.copyWith(digestiveHealth: health));
        if (!mounted) return;
        ref.invalidate(nutritionTargetsProvider);
      }
      final result = await ref
          .read(geminiNutritionServiceProvider)
          .suggestMeal(
            userPrompt: userPrompt,
            dailyTotals: summary,
            dailyTargets: {
              'calories': targets.calories,
              'protein': targets.protein,
              'carbs': targets.carbs,
              'fat': targets.fat,
            },
            digestiveHealth: health,
          );
      if (mounted) setState(() => _aiSuggestion = result);
    } catch (_) {
      if (mounted) {
        setState(() {
          _aiSuggestion = {
            'error':
                'No se pudo guardar la información o generar la sugerencia. Inténtalo de nuevo.',
          };
        });
      }
    } finally {
      if (mounted) setState(() => _aiLoading = false);
    }
  }

  Widget _buildAISuggestionCard(Map<String, dynamic> result) {
    if (result['error'] != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            result['error'].toString(),
            style: TextStyle(color: Colors.red.shade700),
          ),
        ),
      );
    }

    final mealName = (result['meal_name'] ?? 'Sugerencia').toString();
    final notes = (result['notes'] ?? '').toString();
    final ingredients =
        (result['ingredients'] as List?)
            ?.map((item) => item.toString())
            .toList() ??
        const <String>[];
    final steps =
        (result['steps'] as List?)?.map((item) => item.toString()).toList() ??
        const <String>[];
    final macros = (result['macros'] is Map)
        ? Map<String, dynamic>.from(result['macros'] as Map)
        : <String, dynamic>{};

    final calories = (macros['calories'] as num?)?.toDouble() ?? 0;
    final protein = (macros['protein'] as num?)?.toDouble() ?? 0;
    final carbs = (macros['carbs'] as num?)?.toDouble() ?? 0;
    final fat = (macros['fat'] as num?)?.toDouble() ?? 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              mealName,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(notes, style: TextStyle(color: Colors.grey.shade700)),
            ],
            if (ingredients.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Ingredientes',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              ...ingredients.map((item) => Text('• $item')),
            ],
            if (steps.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Preparación',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              ...steps.asMap().entries.map(
                (entry) => Text('${entry.key + 1}. ${entry.value}'),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                _buildMacroPill('kcal', calories),
                _buildMacroPill('P', protein),
                _buildMacroPill('C', carbs),
                _buildMacroPill('G', fat),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final userId = ref.read(currentUserIdProvider);
                  if (userId == null || userId.isEmpty) return;

                  final log = MealLog(
                    userId: userId,
                    date: _selectedDate,
                    mealType: _mealType,
                    customName: mealName,
                    quantityConsumed: 1,
                    unit: 'serving',
                    totalCalories: calories,
                    totalProtein: protein,
                    totalCarbs: carbs,
                    totalFat: fat,
                    waterMl: (macros['water_ml'] as num?)?.toDouble(),
                    mealTime: _selectedTime,
                  );

                  await ref.read(foodRepositoryProvider).logMeal(log);
                  ref.invalidate(dailyLogsProvider);
                  ref.invalidate(allMealLogsProvider);
                  ref.invalidate(recentDaysLogsProvider);

                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Sugerencia registrada')),
                  );
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.add),
                label: const Text('Registrar esta sugerencia'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMacroPill(String label, double value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$label ${value.round()}',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
      ),
    );
  }

  final TextEditingController _quickNameController = TextEditingController();
  final TextEditingController _quickDescriptionController =
      TextEditingController();
  final TextEditingController _quickCaloriesController =
      TextEditingController();
  final TextEditingController _quickProteinController = TextEditingController();
  final TextEditingController _quickCarbsController = TextEditingController();
  final TextEditingController _quickFatController = TextEditingController();
  final TextEditingController _quickWaterController = TextEditingController();
  final TextEditingController _quickQuantityController = TextEditingController(
    text: '1',
  );
  String _quickUnit = 'serving';
  bool _quickLoading = false;

  Future<void> _estimateQuickMeal() async {
    final description = _quickDescriptionController.text.trim();
    if (description.isEmpty) return;
    if (!ref.read(geminiNutritionServiceProvider).isConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El asistente IA no está disponible en este momento.'),
        ),
      );
      return;
    }

    setState(() => _quickLoading = true);
    try {
      final targets = await ref.read(nutritionTargetsProvider.future);
      final result = await ref
          .read(geminiNutritionServiceProvider)
          .suggestMeal(
            userPrompt:
                'El usuario ya comió esto: "$description". Estima sus calorías y macronutrientes reales. No sugieras otra comida.',
            dailyTotals: const <String, double>{
              'calories': 0,
              'protein': 0,
              'carbs': 0,
              'fat': 0,
            },
            dailyTargets: {
              'calories': targets.calories,
              'protein': targets.protein,
              'carbs': targets.carbs,
              'fat': targets.fat,
            },
            digestiveHealth: targets.digestiveHealth,
          );
      if (!mounted) return;
      if (result['error'] != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result['error'].toString())));
        return;
      }
      final macros = result['macros'] is Map
          ? Map<String, dynamic>.from(result['macros'] as Map)
          : <String, dynamic>{};
      setState(() {
        _quickNameController.text = (result['meal_name'] ?? description)
            .toString();
        _quickCaloriesController.text =
            ((macros['calories'] as num?)?.toDouble() ?? 0).round().toString();
        _quickProteinController.text =
            ((macros['protein'] as num?)?.toDouble() ?? 0).round().toString();
        _quickCarbsController.text =
            ((macros['carbs'] as num?)?.toDouble() ?? 0).round().toString();
        _quickFatController.text = ((macros['fat'] as num?)?.toDouble() ?? 0)
            .round()
            .toString();
        final water = (macros['water_ml'] as num?)?.toDouble();
        if (water != null && water > 0) {
          _quickWaterController.text = water.round().toString();
        }
      });
    } finally {
      if (mounted) setState(() => _quickLoading = false);
    }
  }

  Widget _buildQuickAddPlaceholder() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Describe lo que comiste',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _quickDescriptionController,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Ej. Un sándwich de pollo y un vaso de jugo',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _quickLoading ? null : _estimateQuickMeal,
              icon: _quickLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome),
              label: const Text('Estimar calorías y macros'),
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _quickNameController,
            decoration: const InputDecoration(
              labelText: 'Nombre para el registro',
              prefixIcon: Icon(Icons.restaurant_menu_rounded, size: 20),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _quickCaloriesController,
                  decoration: const InputDecoration(
                    labelText: 'Calorías',
                    prefixIcon: Icon(
                      Icons.local_fire_department_rounded,
                      size: 20,
                    ),
                  ),
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: TextField(
                  controller: _quickProteinController,
                  decoration: const InputDecoration(
                    labelText: 'Proteína (g)',
                    prefixIcon: Icon(Icons.fitness_center_rounded, size: 18),
                  ),
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _quickCarbsController,
                  decoration: const InputDecoration(
                    labelText: 'Carbohidratos (g)',
                    prefixIcon: Icon(Icons.grain_rounded, size: 19),
                  ),
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: TextField(
                  controller: _quickFatController,
                  decoration: const InputDecoration(
                    labelText: 'Grasas (g)',
                    prefixIcon: Icon(Icons.water_drop_outlined, size: 19),
                  ),
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _quickQuantityController,
                  decoration: const InputDecoration(
                    labelText: 'Cantidad',
                    prefixIcon: Icon(Icons.scale_outlined, size: 19),
                  ),
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _quickUnit,
                  decoration: const InputDecoration(labelText: 'Unidad'),
                  items: const [
                    DropdownMenuItem(value: 'serving', child: Text('porción')),
                    DropdownMenuItem(value: 'g', child: Text('gramos')),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _quickUnit = value;
                    });
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _quickWaterController,
            decoration: const InputDecoration(
              labelText: 'Agua estimada (ml, opcional)',
              hintText: 'Ej. 200 (para sopas, frutas, bebidas)',
              prefixIcon: Icon(
                Icons.water_drop_rounded,
                size: 19,
                color: Color(0xFF0284C7),
              ),
            ),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () async {
                final name = _quickNameController.text.trim();
                final cals =
                    double.tryParse(_quickCaloriesController.text) ?? 0;
                final protein =
                    double.tryParse(_quickProteinController.text) ?? 0;
                final carbs = double.tryParse(_quickCarbsController.text) ?? 0;
                final fat = double.tryParse(_quickFatController.text) ?? 0;
                final waterText = _quickWaterController.text.trim();
                final waterMl = waterText.isEmpty
                    ? null
                    : double.tryParse(waterText.replaceAll(',', '.'));
                final quantity =
                    double.tryParse(_quickQuantityController.text) ?? 1;
                final userId = ref.read(currentUserIdProvider);

                if (!quantity.isFinite ||
                    quantity <= 0 ||
                    [
                      cals,
                      protein,
                      carbs,
                      fat,
                      if (waterMl != null) waterMl,
                    ].any((value) => !value.isFinite || value < 0)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Revisa la cantidad y los nutrientes: no pueden ser negativos.',
                      ),
                    ),
                  );
                  return;
                }
                if (name.isNotEmpty && userId != null && userId.isNotEmpty) {
                  final log = MealLog(
                    userId: userId,
                    date: _selectedDate,
                    mealType: _mealType,
                    customName: name,
                    quantityConsumed: quantity,
                    unit: _quickUnit,
                    totalCalories: cals,
                    totalProtein: protein,
                    totalCarbs: carbs,
                    totalFat: fat,
                    waterMl: waterMl,
                    mealTime: _selectedTime,
                  );

                  await ref.read(foodRepositoryProvider).logMeal(log);

                  if (mounted) {
                    ref.invalidate(dailyLogsProvider);
                    ref.invalidate(allMealLogsProvider);
                    ref.invalidate(recentDaysLogsProvider);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Comida registrada correctamente.'),
                      ),
                    );
                    Navigator.pop(context);
                  }
                }
              },
              child: const Text('Guardar rápido'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchSuggestion(String query) {
    return ActionChip(
      label: Text(query),
      onPressed: () {
        _searchController.text = query;
        setState(() => _category = FoodCategory.all);
        _search();
      },
    );
  }

  Widget _buildFeatureInfo({
    required IconData icon,
    required String title,
    required String description,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 44, color: Colors.black87),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                description,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600, height: 1.4),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.arrow_forward),
                label: Text(actionLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    for (final controller in _stagedQtyControllers.values) {
      controller.dispose();
    }
    _stagedQtyControllers.clear();
    _tabController.dispose();
    _searchController.dispose();
    _aiPromptController.dispose();
    _quickNameController.dispose();
    _quickDescriptionController.dispose();
    _quickCaloriesController.dispose();
    _quickProteinController.dispose();
    _quickCarbsController.dispose();
    _quickFatController.dispose();
    _quickWaterController.dispose();
    _quickQuantityController.dispose();
    super.dispose();
  }
}

class _StagedFoodEntry {
  const _StagedFoodEntry({
    required this.product,
    required this.grams,
    this.mealTime,
  });

  final FoodProduct product;
  final double grams;
  final String? mealTime;

  double get calories => (product.calories ?? 0) * (grams / 100);
  double get protein => (product.proteins100g ?? 0) * (grams / 100);
}

class FoodDetailSheet extends ConsumerStatefulWidget {
  final FoodProduct product;
  final DateTime selectedDate;
  final MealType mealType;
  final String? initialMealTime;
  final void Function(double grams, String? mealTime)? onStageToPlate;

  const FoodDetailSheet({
    super.key,
    required this.product,
    required this.selectedDate,
    required this.mealType,
    this.initialMealTime,
    this.onStageToPlate,
  });

  @override
  ConsumerState<FoodDetailSheet> createState() => _FoodDetailSheetState();
}

class _FoodDetailSheetState extends ConsumerState<FoodDetailSheet> {
  static const _deepGreen = Color(0xFF123C32);
  static const _midGreen = Color(0xFF245441);
  static const _softMint = Color(0xFFE6F3E9);
  static const _border = Color(0xFFDFE8E1);

  final TextEditingController _quantityController = TextEditingController(
    text: '100',
  );
  double _quantity = 100;
  late String _mealTime;
  late DateTime _selectedDate;
  late MealType _mealType;

  @override
  void initState() {
    super.initState();
    _mealTime =
        widget.initialMealTime ?? MealLog.formatTimeOfDay(TimeOfDay.now());
    _selectedDate = DateUtils.dateOnly(widget.selectedDate);
    _mealType = widget.mealType;
    _quantityController.addListener(() {
      setState(() {
        final value = double.tryParse(
          _quantityController.text.replaceAll(',', '.'),
        );
        _quantity = value != null && value.isFinite && value > 0 ? value : 0;
      });
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = DateUtils.dateOnly(picked));
    }
  }

  String _formatDateLabel(DateTime date) {
    final today = DateUtils.dateOnly(DateTime.now());
    final target = DateUtils.dateOnly(date);
    final diff = target.difference(today).inDays;
    if (diff == 0) return 'Hoy';
    if (diff == -1) return 'Ayer';
    if (diff == 1) return 'Mañana';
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
    return '${target.day} ${months[target.month - 1]}';
  }

  String _mealTypeLabel(MealType type) {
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

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: MealLog.parseTime(_mealTime) ?? TimeOfDay.now(),
    );
    if (picked != null && mounted) {
      setState(() => _mealTime = MealLog.formatTimeOfDay(picked));
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  void _setQuantity(double grams) {
    final clamped = grams.clamp(5.0, 1000.0);
    HapticFeedback.selectionClick();
    _quantityController.text = clamped.round().toString();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final factor = _quantity / 100;
    final estimatedWaterMl = FoodWaterEstimator.estimateForProduct(p, _quantity);
    const quickGrams = [30.0, 50.0, 100.0, 150.0, 200.0, 250.0, 300.0];

    return SingleChildScrollView(
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          top: 14,
          left: 20,
          right: 20,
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
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                FoodVisualBadge(
                  name: p.productName,
                  brand: p.brand,
                  foodGroup: p.foodGroup,
                  imageUrl: p.imageUrl,
                  size: 54,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.productName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _deepGreen,
                          height: 1.15,
                        ),
                      ),
                      if (p.brand != null && p.brand!.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            p.brand!,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _softMint,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFC5E2CE)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 15,
                        color: _deepGreen,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${((p.calories ?? 0) * factor).round()} kcal',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: _deepGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _nutrientCard(
                    'Proteína',
                    '${((p.proteins100g ?? 0) * factor).round()}g',
                    const Color(0xFF15803D),
                    Icons.fitness_center_rounded,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _nutrientCard(
                    'Carbos',
                    '${((p.carbs100g ?? 0) * factor).round()}g',
                    const Color(0xFF1D4ED8),
                    Icons.grain_rounded,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _nutrientCard(
                    'Grasas',
                    '${((p.fats100g ?? 0) * factor).round()}g',
                    const Color(0xFFB45309),
                    Icons.water_drop_rounded,
                  ),
                ),
              ],
            ),
            if (estimatedWaterMl >= 15) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.water_drop_rounded,
                      size: 15,
                      color: Color(0xFF0284C7),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Aporta ~${estimatedWaterMl.round()} ml de agua a tu hidratación diaria',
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
            const SizedBox(height: 18),
            Row(
              children: [
                const Icon(
                  Icons.scale_outlined,
                  size: 16,
                  color: _midGreen,
                ),
                const SizedBox(width: 6),
                const Text(
                  'Porciones rápidas',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _deepGreen,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_quantity.round()} g',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _midGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final g in quickGrams) ...[
                    _QuickGramTile(
                      grams: g,
                      kcal: ((p.calories ?? 0) * (g / 100)).round(),
                      selected: _quantity.round() == g.round(),
                      onTap: () => _setQuantity(g),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: _midGreen,
                thumbColor: _deepGreen,
                inactiveTrackColor: _softMint,
                overlayColor: _deepGreen.withValues(alpha: 0.10),
              ),
              child: Slider(
                min: 10,
                max: 400,
                divisions: 39,
                value: _quantity.clamp(10.0, 400.0),
                onChanged: (v) => _setQuantity(v),
              ),
            ),
            Row(
              children: [
                IconButton.outlined(
                  tooltip: 'Restar 25 g',
                  style: IconButton.styleFrom(
                    foregroundColor: _deepGreen,
                    side: const BorderSide(color: _border),
                  ),
                  onPressed: () => _setQuantity(_quantity - 25),
                  icon: const Icon(Icons.remove_rounded),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _quantityController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: _deepGreen,
                    ),
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      labelText: 'Cantidad personalizada',
                      prefixIcon: const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: _midGreen,
                      ),
                      suffixText: 'g',
                      suffixStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: _midGreen,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF5F8F5),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: _border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: _border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: _deepGreen,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.outlined(
                  tooltip: 'Sumar 25 g',
                  style: IconButton.styleFrom(
                    foregroundColor: _deepGreen,
                    side: const BorderSide(color: _border),
                  ),
                  onPressed: () => _setQuantity(_quantity + 25),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: MealType.values.map((type) {
                final selected = _mealType == type;
                return ChoiceChip(
                  label: Text(_mealTypeLabel(type)),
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
            const SizedBox(height: 10),
            Row(
              children: [
                ActionChip(
                  avatar: const Icon(
                    Icons.calendar_today_rounded,
                    size: 14,
                    color: _deepGreen,
                  ),
                  label: Text(
                    _formatDateLabel(_selectedDate),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _deepGreen,
                    ),
                  ),
                  backgroundColor: _softMint,
                  side: const BorderSide(color: _border),
                  onPressed: _pickDate,
                ),
                const SizedBox(width: 8),
                ActionChip(
                  avatar: const Icon(
                    Icons.schedule_rounded,
                    size: 15,
                    color: _deepGreen,
                  ),
                  label: Text(
                    MealLog.formatDisplayTime(_mealTime),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _deepGreen,
                    ),
                  ),
                  backgroundColor: _softMint,
                  side: const BorderSide(color: _border),
                  onPressed: _pickTime,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (widget.onStageToPlate != null) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _deepGreen,
                        side: const BorderSide(color: _border),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _quantity <= 0
                          ? null
                          : () {
                              widget.onStageToPlate!(_quantity, _mealTime);
                              Navigator.pop(context);
                            },
                      icon: const Icon(Icons.playlist_add_rounded, size: 19),
                      label: const Text('Al plato'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _deepGreen,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _quantity <= 0
                        ? null
                        : () async {
                            final userId = ref.read(currentUserIdProvider);
                            if (userId == null || userId.isEmpty) return;
                            final messenger = ScaffoldMessenger.of(context);
                            final navigator = Navigator.of(context);
                            final log = MealLog(
                              userId: userId,
                              date: _selectedDate,
                              mealType: _mealType,
                              foodProductBarcode: p.barcode,
                              foodName: p.productName,
                              quantityConsumed: _quantity,
                              unit: 'g',
                              totalCalories: (p.calories ?? 0) * factor,
                              totalProtein: (p.proteins100g ?? 0) * factor,
                              totalCarbs: (p.carbs100g ?? 0) * factor,
                              totalFat: (p.fats100g ?? 0) * factor,
                              waterMl: estimatedWaterMl,
                              mealTime: _mealTime,
                            );

                            await ref.read(foodRepositoryProvider).logMeal(log);
                            ref.invalidate(dailyLogsProvider);
                            ref.invalidate(allMealLogsProvider);
                            ref.invalidate(recentDaysLogsProvider);
                            if (!mounted) return;
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('Alimento agregado al día.'),
                              ),
                            );
                            navigator.pop();
                          },
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text(
                      'Agregar alimento',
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

  Widget _nutrientCard(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickGramTile extends StatelessWidget {
  const _QuickGramTile({
    required this.grams,
    required this.kcal,
    required this.selected,
    required this.onTap,
  });

  final double grams;
  final int kcal;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const deepGreen = Color(0xFF123C32);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? deepGreen : const Color(0xFFF5F8F5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? deepGreen : const Color(0xFFD8E4DC),
            width: selected ? 1.5 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: deepGreen.withValues(alpha: 0.18),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${grams.round()} g',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : deepGreen,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$kcal kcal',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: selected
                    ? Colors.white.withValues(alpha: 0.78)
                    : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
