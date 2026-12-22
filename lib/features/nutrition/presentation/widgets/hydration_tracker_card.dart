import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/app_auth_service.dart';
import '../../../../core/utils/nutrition_calculator.dart';
import '../../models/nutrition_targets.dart';
import '../../repositories/hydration_repository.dart';
import '../providers/nutrition_provider.dart';

class HydrationTrackerCard extends ConsumerStatefulWidget {
  const HydrationTrackerCard({
    super.key,
    required this.selectedDate,
    this.targets,
  });

  final DateTime selectedDate;
  final NutritionTargets? targets;

  @override
  ConsumerState<HydrationTrackerCard> createState() =>
      _HydrationTrackerCardState();
}

class _HydrationTrackerCardState extends ConsumerState<HydrationTrackerCard> {
  static const _deepGreen = Color(0xFF123C32);
  static const _border = Color(0xFFDFE8E1);
  static const _waterBlue = Color(0xFF0284C7);
  static const _foodWaterBlue = Color(0xFF38BDF8);
  static const _waterBg = Color(0xFFE0F2FE);
  static const _doneGreen = Color(0xFF16A34A);

  bool _updating = false;

  double _targetLiters() {
    final t = widget.targets;
    if (t?.hydrationLiters != null && t!.hydrationLiters! > 0) {
      return t.hydrationLiters!;
    }
    if (t?.weightKg != null && t!.weightKg! > 0) {
      return NutritionCalculator.calculateHydrationLiters(
        weightKg: t.weightKg!,
        trainingDaysPerWeek: t.trainingDaysPerWeek ?? 5,
      );
    }
    return 2.8;
  }

  Future<void> _adjustWater(int deltaMl) async {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null || userId.isEmpty || _updating) return;
    setState(() => _updating = true);
    try {
      await ref
          .read(hydrationRepositoryProvider)
          .addWaterMl(
            userId: userId,
            date: widget.selectedDate,
            deltaMl: deltaMl,
          );
      ref.invalidate(dailyWaterMlProvider);
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _openCustomAmountDialog(int currentMl) async {
    final controller = TextEditingController();
    final added = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Registrar agua'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Cantidad en ml (ej. 350)',
            suffixText: 'ml',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(controller.text.trim());
              if (parsed == null || parsed <= 0) return;
              Navigator.pop(ctx, parsed);
            },
            child: const Text('Sumar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (added != null && added > 0) {
      await _adjustWater(added);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hydration = ref.watch(dailyHydrationBreakdownProvider);
    final drinkMl = hydration.drinkMl;
    final foodMl = hydration.foodMl;
    final consumedMl = hydration.totalMl;
    final consumedLiters = consumedMl / 1000.0;
    final drinkLiters = drinkMl / 1000.0;
    final foodLiters = foodMl / 1000.0;
    final goalLiters = _targetLiters();
    final goalMl = (goalLiters * 1000).round();
    final progress = goalMl <= 0 ? 0.0 : (consumedMl / goalMl).clamp(0.0, 1.0);
    final drinkProgress = goalMl <= 0
        ? 0.0
        : (drinkMl / goalMl).clamp(0.0, 1.0);
    final goalReached = consumedMl >= goalMl && goalMl > 0;
    final remainingLiters = ((goalMl - consumedMl).clamp(0, goalMl)) / 1000.0;

    return Container(
      padding: const EdgeInsets.all(15),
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
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: goalReached ? const Color(0xFFDCFCE7) : _waterBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  goalReached
                      ? Icons.check_circle_outline_rounded
                      : Icons.water_drop_rounded,
                  color: goalReached ? _doneGreen : _waterBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Agua del día',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: _deepGreen,
                      ),
                    ),
                    Text(
                      goalReached
                          ? 'Meta de hidratación cumplida'
                          : 'Te faltan ${remainingLiters.toStringAsFixed(2)} L para tu meta',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: goalReached ? _doneGreen : Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${consumedLiters.toStringAsFixed(2)} L',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: goalReached ? _doneGreen : _waterBlue,
                    ),
                  ),
                  Text(
                    '/ ${goalLiters.toStringAsFixed(1)} L',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 7,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(color: const Color(0xFFEAF3F7)),
                  if (progress > 0)
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: progress,
                      child: Container(
                        color: goalReached ? _doneGreen : _foodWaterBlue,
                      ),
                    ),
                  if (drinkProgress > 0)
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: drinkProgress,
                      child: Container(
                        color: goalReached ? _doneGreen : _waterBlue,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (foodMl > 0) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                _hydrationLegend(
                  color: goalReached ? _doneGreen : _waterBlue,
                  label: 'Bebidas: ${drinkLiters.toStringAsFixed(2)} L',
                ),
                _hydrationLegend(
                  color: goalReached ? _doneGreen : _foodWaterBlue,
                  label: 'Alimentos: ${foodLiters.toStringAsFixed(2)} L',
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _quickChip(
                label: '+250 ml',
                onTap: () => _adjustWater(250),
                primary: true,
              ),
              _quickChip(
                label: '+500 ml',
                onTap: () => _adjustWater(500),
                primary: true,
              ),
              _quickChip(
                label: '+750 ml',
                onTap: () => _adjustWater(750),
                primary: false,
              ),
              _quickChip(
                label: 'Otro',
                onTap: () => _openCustomAmountDialog(drinkMl),
                primary: false,
              ),
              if (drinkMl > 0)
                _quickChip(
                  label: '-250 ml',
                  onTap: () => _adjustWater(-250),
                  subtle: true,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _hydrationLegend({required Color color, required String label}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: Colors.grey.shade700,
          ),
        ),
      ],
    );
  }

  Widget _quickChip({
    required String label,
    required VoidCallback onTap,
    bool primary = false,
    bool subtle = false,
  }) {
    final bg = primary
        ? _waterBg
        : subtle
        ? const Color(0xFFF3F4F6)
        : const Color(0xFFF4F8F6);
    final fg = primary
        ? const Color(0xFF0369A1)
        : subtle
        ? Colors.grey.shade700
        : _deepGreen;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: _updating ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}
