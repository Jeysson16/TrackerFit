import 'package:flutter/material.dart';

import '../../../../core/utils/nutrition_calculator.dart';
import '../../models/digestive_health.dart';
import '../../models/nutrition_targets.dart';

class NutritionPlanBreakdownCard extends StatefulWidget {
  const NutritionPlanBreakdownCard({
    super.key,
    required this.targets,
    required this.onRecalculate,
    this.initiallyExpanded = true,
  });

  final NutritionTargets targets;
  final VoidCallback onRecalculate;
  final bool initiallyExpanded;

  @override
  State<NutritionPlanBreakdownCard> createState() =>
      _NutritionPlanBreakdownCardState();
}

class _NutritionPlanBreakdownCardState
    extends State<NutritionPlanBreakdownCard> {
  static const _deepGreen = Color(0xFF123C32);
  static const _midGreen = Color(0xFF245441);
  static const _softMint = Color(0xFFE6F3E9);
  static const _surface = Color(0xFFF6F9F6);
  static const _border = Color(0xFFDFE8E1);

  late bool _expanded;
  bool _showIdealDay = true;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  String _formatNumber(int value) {
    final s = value.toString();
    if (s.length <= 3) return s;
    final buf = StringBuffer();
    final rem = s.length % 3;
    for (var i = 0; i < s.length; i++) {
      if (i != 0 && (i - rem) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.targets;
    final creatine =
        t.creatineGrams ??
        (t.weightKg != null
            ? NutritionCalculator.calculateCreatineGrams(t.weightKg!)
            : 5);
    final hydration =
        t.hydrationLiters ??
        (t.weightKg != null
            ? NutritionCalculator.calculateHydrationLiters(
                weightKg: t.weightKg!,
                trainingDaysPerWeek: t.trainingDaysPerWeek ?? 5,
              )
            : 2.8);
    final parsedActivity = NutritionCalculator.parseActivityLevel(
      t.activityLevel,
    );
    final activityName = parsedActivity != null
        ? NutritionCalculator.activityShortLabel(parsedActivity)
        : 'Personalizado';
    final activityFactor = t.activityFactor ?? parsedActivity?.value;
    final trainingDays = t.trainingDaysPerWeek;
    final idealDay = NutritionCalculator.buildIdealDay(
      calories: t.calories,
      protein: t.protein,
      carbs: t.carbs,
      fat: t.fat,
      creatineGrams: creatine,
    );
    final hasDigestiveCondition =
        t.digestiveHealth.status == DigestiveHealthStatus.reported &&
        t.digestiveHealth.condition.trim().isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _softMint,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.local_fire_department_outlined,
                      color: _midGreen,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Plan metabólico y consideraciones',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _deepGreen,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_formatNumber(t.calories.round())} kcal / día'
                          '${trainingDays != null ? ' · $trainingDays días de entreno' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: _midGreen,
                  ),
                ],
              ),
            ),
          ),
          if (!_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _compactChip(
                    Icons.bolt_rounded,
                    '${creatine}g creatina',
                  ),
                  _compactChip(
                    Icons.water_drop_outlined,
                    '${hydration.toStringAsFixed(1)}L agua',
                  ),
                  if (hasDigestiveCondition)
                    _compactChip(
                      Icons.health_and_safety_outlined,
                      t.digestiveHealth.condition.trim(),
                    ),
                ],
              ),
            ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 1, color: Color(0xFFE9F0EB)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _macroPill(
                          '${t.protein.round()}g',
                          'PROTEÍNAS',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _macroPill(
                          '${t.carbs.round()}g',
                          'CARBOHIDRATOS',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _macroPill(
                          '${t.fat.round()}g',
                          'GRASAS',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (t.hasMetabolicBreakdown) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: _surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _border),
                      ),
                      child: Column(
                        children: [
                          _metabolicRow(
                            title: 'Metabolismo basal',
                            value: '${_formatNumber(t.bmrCalories!)} kcal',
                            detail: 'Gasto en reposo (Mifflin-St Jeor)',
                          ),
                          const Divider(height: 16, color: Color(0xFFE3ECE5)),
                          _metabolicRow(
                            title: 'Nivel de actividad',
                            value: activityFactor != null
                                ? '$activityName · ×${activityFactor.toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')}'
                                : activityName,
                            detail: 'Actividad diaria y entrenamientos',
                          ),
                          const Divider(height: 16, color: Color(0xFFE3ECE5)),
                          _metabolicRow(
                            title: 'Gasto total diario',
                            value: '${_formatNumber(t.tdeeCalories!)} kcal',
                            detail: 'Equilibrio calórico previo al objetivo',
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Completa edad, peso, altura y actividad para ver tu Metabolismo basal y Gasto total diario.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                                height: 1.35,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilledButton.tonal(
                            style: FilledButton.styleFrom(
                              backgroundColor: _softMint,
                              foregroundColor: _deepGreen,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                            onPressed: widget.onRecalculate,
                            child: const Text(
                              'Calcular',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _supplementTile(
                          icon: Icons.bolt_rounded,
                          value: '${creatine}g',
                          title: 'CREATINA',
                          subtitle: 'post entreno',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _supplementTile(
                          icon: Icons.water_drop_outlined,
                          value: '${hydration.toStringAsFixed(1)}L',
                          title: 'HIDRATACIÓN',
                          subtitle: 'agua mínima diaria',
                        ),
                      ),
                    ],
                  ),
                  if (hasDigestiveCondition) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.health_and_safety_outlined,
                            size: 18,
                            color: _midGreen,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Salud digestiva: ${t.digestiveHealth.condition.trim()}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: _deepGreen,
                                  ),
                                ),
                                if (t.digestiveHealth.dietaryNotes
                                    .trim()
                                    .isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    t.digestiveHealth.dietaryNotes.trim(),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _showIdealDay = !_showIdealDay),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Tu día ideal',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: _deepGreen,
                              ),
                            ),
                          ),
                          Icon(
                            _showIdealDay
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: _midGreen,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_showIdealDay) ...[
                    const SizedBox(height: 6),
                    Container(
                      decoration: BoxDecoration(
                        color: _surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _border),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < idealDay.length; i++) ...[
                            if (i > 0)
                              const Divider(
                                height: 1,
                                indent: 12,
                                endIndent: 12,
                                color: Color(0xFFE3ECE5),
                              ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: double.infinity,
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 2,
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          '${idealDay[i].name} · ${idealDay[i].percent}%',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                            color: _deepGreen,
                                          ),
                                        ),
                                        Text(
                                          '${idealDay[i].calories} kcal · ${idealDay[i].proteinGrams}g P',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                            color: _midGreen,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    idealDay[i].guidance,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: _midGreen,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: widget.onRecalculate,
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: Text(
                        t.hasMetabolicBreakdown
                            ? 'Ajustar plan y consideraciones'
                            : 'Calcular plan completo',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _compactChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: _midGreen),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _deepGreen,
            ),
          ),
        ],
      ),
    );
  }

  Widget _macroPill(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: _deepGreen,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
              color: _midGreen.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metabolicRow({
    required String title,
    required String value,
    required String detail,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _deepGreen,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: _deepGreen,
            ),
          ),
        ),
      ],
    );
  }

  Widget _supplementTile({
    required IconData icon,
    required String value,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: _softMint,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: _midGreen, size: 16),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$value $title',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: _deepGreen,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
