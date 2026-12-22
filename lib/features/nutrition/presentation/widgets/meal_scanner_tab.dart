import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/services/app_auth_service.dart';
import '../../../../core/services/gemini_nutrition_service.dart';
import '../../models/meal_log.dart';
import '../../models/meal_scan_estimate.dart';
import '../../repositories/food_repository.dart';
import '../providers/nutrition_provider.dart';

class MealScannerTab extends ConsumerStatefulWidget {
  final DateTime date;
  final MealType mealType;
  final String? mealTime;
  final Future<XFile?> Function(ImageSource source)? pickImage;
  final ValueChanged<String>? onBarcode;

  const MealScannerTab({
    super.key,
    required this.date,
    required this.mealType,
    this.mealTime,
    this.pickImage,
    this.onBarcode,
  });

  @override
  ConsumerState<MealScannerTab> createState() => _MealScannerTabState();
}

class _MealScannerTabState extends ConsumerState<MealScannerTab>
    with AutomaticKeepAliveClientMixin {
  final _notes = TextEditingController();
  final _barcode = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  Uint8List? _photo;
  MealScanEstimate? _estimate;
  String? _resultNotes;
  String? _error;
  bool _loading = false;
  bool _saving = false;

  @override
  bool get wantKeepAlive => true;

  Future<void> _takePhoto(ImageSource source) async {
    if (_loading || _saving) return;
    final service = ref.read(geminiNutritionServiceProvider);
    if (!service.isConfigured) {
      setState(
        () => _error =
            'El análisis de fotos no está disponible en esta instalación.',
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final file =
          await (widget.pickImage?.call(source) ??
              ImagePicker().pickImage(
                source: source,
                imageQuality: 85,
                maxWidth: 1600,
              ));
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photo = bytes;
        _estimate = null;
        _resultNotes = null;
      });
      final mime =
          file.mimeType ??
          (file.name.toLowerCase().endsWith('.png')
              ? 'image/png'
              : 'image/jpeg');
      final result = await service.analyzeMealImage(
        imageBytes: bytes,
        mimeType: mime,
        barcode: _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
        userNotes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      );
      if (!mounted) return;
      if (result['error'] != null) {
        setState(
          () => _error =
              'No pudimos analizar esta foto. Prueba con más luz o añade una nota sobre el plato.',
        );
        return;
      }
      final estimate = MealScanEstimate.fromJson(result);
      final consumed = result['consumed'] as Map?;
      final detected = consumed?['quantity'] as num?;
      final sameUnit = consumed?['unit'] == estimate.basisUnit;
      _quantity.text =
          sameUnit && detected != null && detected.isFinite && detected > 0
          ? detected.toString()
          : estimate.basisQuantity.toString();
      setState(() {
        _estimate = estimate;
        _resultNotes = result['notes']?.toString();
      });
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo abrir la cámara o analizar la imagen. Revisa los permisos y tu conexión.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  double? get _consumedQuantity {
    final quantity = double.tryParse(_quantity.text.replaceAll(',', '.'));
    return quantity != null && quantity.isFinite && quantity > 0
        ? quantity
        : null;
  }

  Future<void> _save() async {
    final estimate = _estimate;
    final quantity = _consumedQuantity;
    final uid = ref.read(currentUserIdProvider);
    if (estimate == null || quantity == null || uid == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final macros = estimate.forQuantity(quantity);
      await ref
          .read(foodRepositoryProvider)
          .logMeal(
            MealLog(
              userId: uid,
              date: widget.date,
              mealType: widget.mealType,
              customName: estimate.mealName,
              quantityConsumed: quantity,
              unit: estimate.basisUnit,
              totalCalories: macros['calories'],
              totalProtein: macros['protein'],
              totalCarbs: macros['carbs'],
              totalFat: macros['fat'],
              waterMl: macros['water_ml'],
              mealTime:
                  widget.mealTime ?? MealLog.formatTimeOfDay(TimeOfDay.now()),
            ),
          );
      if (!mounted) return;
      ref.invalidate(dailyLogsProvider);
      ref.invalidate(allMealLogsProvider);
      ref.invalidate(recentDaysLogsProvider);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Comida registrada')));
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo guardar tu comida. Tus datos siguen aquí para reintentarlo.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    _barcode.dispose();
    _quantity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final busy = _loading || _saving;
    final estimate = _estimate;
    final totals = estimate != null && _consumedQuantity != null
        ? estimate.forQuantity(_consumedQuantity!)
        : null;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Una foto de tu comida',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Fotografía tu plato, fruta o bebida. También puedes leer una etiqueta nutricional.',
                style: TextStyle(color: Colors.grey.shade700, height: 1.4),
              ),
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: AspectRatio(
                  aspectRatio: 1.7,
                  child: _photo != null
                      ? Image.memory(
                          _photo!,
                          fit: BoxFit.cover,
                          semanticLabel: 'Foto seleccionada de la comida',
                        )
                      : Container(
                          color: const Color(0xFFEFF5EF),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_a_photo_outlined,
                                size: 52,
                                color: Color(0xFF37634B),
                              ),
                              SizedBox(height: 12),
                              Text(
                                'Tu plato completo, con buena luz',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              SizedBox(height: 4),
                              Text('No necesitas un código de barras'),
                            ],
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 14),
              if (_loading) const LinearProgressIndicator(),
              if (!_loading && estimate == null)
                const Text(
                  '1. Toma o elige una foto.\n2. Revisa los alimentos y la cantidad.\n3. Confirma para registrar tu comida.',
                  style: TextStyle(height: 1.7),
                ),
              if (estimate != null) ...[
                const SizedBox(height: 8),
                Text(
                  estimate.mealName,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                if (_resultNotes?.isNotEmpty == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_resultNotes!),
                  ),
                const SizedBox(height: 14),
                TextField(
                  controller: _quantity,
                  enabled: !busy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Cantidad consumida (${estimate.unitLabel})',
                    helperText:
                        'Base de la estimación: ${estimate.basisQuantity} ${estimate.unitLabel}',
                    errorText: _consumedQuantity == null
                        ? 'Ingresa una cantidad mayor que cero'
                        : null,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                if (totals != null)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(label: Text('${totals['calories']!.round()} kcal')),
                      Chip(
                        label: Text(
                          '${totals['protein']!.toStringAsFixed(1)} g proteína',
                        ),
                      ),
                      Chip(
                        label: Text(
                          '${totals['carbs']!.toStringAsFixed(1)} g carbos',
                        ),
                      ),
                      Chip(
                        label: Text(
                          '${totals['fat']!.toStringAsFixed(1)} g grasa',
                        ),
                      ),
                      if ((totals['water_ml'] ?? 0) >= 15)
                        Chip(
                          avatar: const Icon(
                            Icons.water_drop_rounded,
                            size: 16,
                            color: Color(0xFF0284C7),
                          ),
                          label: Text(
                            '~${totals['water_ml']!.round()} ml agua',
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 6),
                const Text(
                  'La foto proporciona una estimación. Ajusta la cantidad antes de guardarla.',
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ],
              const SizedBox(height: 12),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Añadir detalles (opcional)'),
                subtitle: const Text('Notas del plato o código de un producto'),
                children: [
                  TextField(
                    controller: _notes,
                    enabled: !busy,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: '¿Qué hay en el plato?',
                      hintText: 'Ej. pollo con arroz, media porción, sin salsa',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _barcode,
                    enabled: !busy,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Código de barras de un envase',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.qr_code),
                      suffixIcon: IconButton(
                        tooltip: 'Buscar producto',
                        icon: const Icon(Icons.search),
                        onPressed: busy || widget.onBarcode == null
                            ? null
                            : () => widget.onBarcode!(_barcode.text.trim()),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
              if (_error != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1EA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Color(0xFF8A3A22)),
                  ),
                ),
            ],
          ),
        ),
        Material(
          color: Colors.white,
          elevation: 8,
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: busy
                        ? null
                        : estimate == null
                        ? () => _takePhoto(ImageSource.camera)
                        : _consumedQuantity == null
                        ? null
                        : _save,
                    icon: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            estimate == null
                                ? Icons.photo_camera_outlined
                                : Icons.check,
                          ),
                    label: Text(
                      _saving
                          ? 'Guardando…'
                          : _loading
                          ? 'Analizando tu comida…'
                          : estimate == null
                          ? 'Fotografiar comida'
                          : 'Registrar esta comida',
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (estimate != null || _photo != null)
                      Expanded(
                        child: TextButton.icon(
                          onPressed: busy
                              ? null
                              : () => _takePhoto(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Otra foto'),
                        ),
                      ),
                    Expanded(
                      child: TextButton.icon(
                        onPressed: busy
                            ? null
                            : () => _takePhoto(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Elegir de galería'),
                      ),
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
}
