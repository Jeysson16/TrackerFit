import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/exercise_model.dart';
import '../../models/workout_day_model.dart';
import '../../repositories/training_repository.dart';
import '../widgets/exercise_image.dart';
import '../widgets/training_visuals.dart';

class ExercisePickerScreen extends ConsumerStatefulWidget {
  const ExercisePickerScreen({
    super.key,
    required this.trainingTypeIds,
    this.initialExercises = const [],
  });

  final List<String> trainingTypeIds;
  final List<ExerciseConfigModel> initialExercises;

  @override
  ConsumerState<ExercisePickerScreen> createState() =>
      _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends ConsumerState<ExercisePickerScreen> {
  final _searchController = TextEditingController();
  late final Set<String> _selectedIds;
  String? _activeTypeId;
  String? _activeMuscle;
  bool _onlySelected = false;

  @override
  void initState() {
    super.initState();
    _selectedIds = widget.initialExercises
        .map((item) => item.exerciseId)
        .toSet();
    _activeTypeId = widget.trainingTypeIds.firstOrNull;
    _searchController.addListener(() => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(trainingRepositoryProvider);
    final types = repo.getTrainingTypes();
    final visibleTypes = types
        .where((type) => widget.trainingTypeIds.contains(type.id))
        .toList();
    final allExercises = [...repo.getExercises()];
    final exercisesById = {for (final ex in allExercises) ex.id: ex};

    var byType = allExercises;
    if (_activeTypeId != null) {
      byType = byType
          .where((exercise) => exercise.trainingTypes.contains(_activeTypeId))
          .toList();
    }

    final availableMuscles = <String>{
      for (final ex in byType)
        for (final m in ex.primaryMuscles)
          if (m.trim().isNotEmpty) m.trim(),
    }.toList()..sort();

    if (_activeMuscle != null && !availableMuscles.contains(_activeMuscle)) {
      _activeMuscle = null;
    }

    final query = _searchController.text.trim().toLowerCase();
    var exercises = [...byType];
    if (_activeMuscle != null) {
      exercises = exercises
          .where(
            (ex) => ex.primaryMuscles
                .map((m) => m.trim())
                .contains(_activeMuscle),
          )
          .toList();
    }
    if (_onlySelected) {
      exercises = exercises
          .where((ex) => _selectedIds.contains(ex.id))
          .toList();
    }
    if (query.isNotEmpty) {
      exercises = exercises.where((exercise) {
        return '${exercise.name} ${exercise.description ?? ''} ${exercise.primaryMuscles.join(' ')}'
            .toLowerCase()
            .contains(query);
      }).toList();
    }
    exercises.sort((a, b) {
      final aSel = _selectedIds.contains(a.id) ? 0 : 1;
      final bSel = _selectedIds.contains(b.id) ? 0 : 1;
      if (aSel != bSel) return aSel.compareTo(bSel);
      return a.name.compareTo(b.name);
    });

    return Scaffold(
      backgroundColor: TrainingTheme.bgCanvas,
      appBar: AppBar(
        backgroundColor: TrainingTheme.bgCanvas,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Arma tu sesión',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: TrainingTheme.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          if (_selectedIds.isNotEmpty)
            TextButton.icon(
              onPressed: () => setState(() {
                _selectedIds.clear();
                _onlySelected = false;
              }),
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              label: const Text('Limpiar'),
              style: TextButton.styleFrom(
                foregroundColor: TrainingTheme.textSecondary,
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          _buildHeroBanner(exercises.length),
          _buildSearchBar(),
          if (visibleTypes.isNotEmpty || _selectedIds.isNotEmpty) ...[
            const SizedBox(height: 10),
            _buildTypeFilterRow(visibleTypes, allExercises),
          ],
          if (availableMuscles.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildMuscleFilterRow(availableMuscles),
          ],
          const SizedBox(height: 8),
          Expanded(
            child: exercises.isEmpty
                ? _buildEmptyState()
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.72,
                        ),
                    itemCount: exercises.length,
                    itemBuilder: (context, index) =>
                        _exerciseCard(exercises[index]),
                  ),
          ),
          _buildBottomDock(exercisesById),
        ],
      ),
    );
  }

  Widget _buildHeroBanner(int visibleCount) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [TrainingTheme.heroDark, TrainingTheme.heroMid],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: TrainingTheme.heroDark.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: TrainingTheme.accentLavender.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: TrainingTheme.accentLavender.withValues(alpha: 0.35),
              ),
            ),
            child: const Icon(
              Icons.auto_fix_high_rounded,
              color: TrainingTheme.accentLavender,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Personaliza tu entrenamiento',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Toca una tarjeta para agregar o el ícono de video para ver la técnica. $visibleCount disponibles.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TrainingTheme.borderSoft),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: 'Buscar ejercicio, músculo o equipo...',
            hintStyle: const TextStyle(
              color: TrainingTheme.textSecondary,
              fontSize: 14,
            ),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: TrainingTheme.accentPurple,
            ),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Borrar búsqueda',
                    icon: const Icon(Icons.close_rounded, size: 19),
                    onPressed: () => _searchController.clear(),
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTypeFilterRow(
    List visibleTypes,
    List<ExerciseModel> allExercises,
  ) {
    return SizedBox(
      height: 40,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        children: [
          _filterPill(
            label: 'Todos (${allExercises.length})',
            icon: Icons.grid_view_rounded,
            selected: _activeTypeId == null && !_onlySelected,
            onTap: () => setState(() {
              _activeTypeId = null;
              _onlySelected = false;
            }),
          ),
          if (_selectedIds.isNotEmpty)
            _filterPill(
              label: 'Elegidos (${_selectedIds.length})',
              icon: Icons.check_circle_rounded,
              selected: _onlySelected,
              onTap: () => setState(() => _onlySelected = !_onlySelected),
            ),
          ...visibleTypes.map((type) {
            final count = allExercises
                .where((ex) => ex.trainingTypes.contains(type.id))
                .length;
            return _filterPill(
              label: '${type.name} ($count)',
              icon: Icons.bolt_rounded,
              selected: _activeTypeId == type.id && !_onlySelected,
              onTap: () => setState(() {
                _activeTypeId = type.id;
                _onlySelected = false;
              }),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildMuscleFilterRow(List<String> muscles) {
    return SizedBox(
      height: 34,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        children: [
          _muscleChip(
            label: 'Todos los músculos',
            selected: _activeMuscle == null,
            onTap: () => setState(() => _activeMuscle = null),
          ),
          ...muscles.map(
            (muscle) => _muscleChip(
              label: muscle,
              selected: _activeMuscle == muscle,
              onTap: () => setState(
                () => _activeMuscle = _activeMuscle == muscle ? null : muscle,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterPill({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? TrainingTheme.accentPurple : Colors.white,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected
                    ? TrainingTheme.accentPurple
                    : TrainingTheme.borderSoft,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected ? Colors.white : TrainingTheme.accentPurple,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : TrainingTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _muscleChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? TrainingTheme.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? TrainingTheme.accentPurple
                  : TrainingTheme.borderSoft,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected
                  ? TrainingTheme.accentPurple
                  : TrainingTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: TrainingTheme.accentSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 32,
                color: TrainingTheme.accentPurple,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'No encontramos ejercicios para este filtro.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: TrainingTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Prueba borrando la búsqueda o cambiando el tipo o músculo.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: TrainingTheme.textSecondary,
              ),
            ),
            if (_activeTypeId != null ||
                _activeMuscle != null ||
                _onlySelected ||
                _searchController.text.isNotEmpty) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _activeTypeId = null;
                    _activeMuscle = null;
                    _onlySelected = false;
                  });
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Ver todos los ejercicios'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _exerciseCard(ExerciseModel exercise) {
    final selected = _selectedIds.contains(exercise.id);
    final visual = exerciseVisualFor(exercise);
    final musclesLabel = exercise.primaryMuscles.take(2).join(' · ');

    return GestureDetector(
      onTap: () => _toggleSelection(exercise.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFAF8FF) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? TrainingTheme.accentPurple
                : TrainingTheme.borderSoft,
            width: selected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? TrainingTheme.accentPurple.withValues(alpha: 0.16)
                  : Colors.black.withValues(alpha: 0.04),
              blurRadius: selected ? 14 : 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(18),
                      ),
                      child: ExerciseImage(exercise),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => _showExercisePreview(exercise),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.play_circle_fill_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Ver',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: AnimatedScale(
                      scale: selected ? 1.06 : 1.0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutBack,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: selected
                              ? TrainingTheme.accentPurple
                              : Colors.white.withValues(alpha: 0.94),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.16),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          selected ? Icons.check_rounded : Icons.add_rounded,
                          size: 18,
                          color: selected
                              ? Colors.white
                              : TrainingTheme.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 10, 11, 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exercise.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      height: 1.2,
                      color: TrainingTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        visual.icon,
                        size: 13,
                        color: TrainingTheme.accentPurple,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          musclesLabel.isEmpty
                              ? visual.categoryLabel
                              : musclesLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: TrainingTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomDock(Map<String, ExerciseModel> exercisesById) {
    final selectedList = _selectedIds.toList();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: TrainingTheme.borderSoft)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (selectedList.isNotEmpty) ...[
                SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: selectedList.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, index) {
                      final id = selectedList[index];
                      final name = exercisesById[id]?.name ?? id;
                      return Container(
                        padding: const EdgeInsets.only(left: 10, right: 4),
                        decoration: BoxDecoration(
                          color: TrainingTheme.accentSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 140),
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: TrainingTheme.accentPurple,
                                ),
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => _toggleSelection(id),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: TrainingTheme.accentPurple,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ],
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: TrainingTheme.heroDark,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFFE5E2F0),
                  disabledForegroundColor: TrainingTheme.textSecondary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _selectedIds.isEmpty ? null : _finish,
                icon: const Icon(Icons.check_circle_outline_rounded, size: 20),
                label: Text(
                  'Listo (${_selectedIds.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _onlySelected = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<void> _showExercisePreview(ExerciseModel exercise) async {
    final visual = exerciseVisualFor(exercise);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isSelected = _selectedIds.contains(exercise.id);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDAD6EA),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: TrainingTheme.accentSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          visual.icon,
                          color: TrainingTheme.accentPurple,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              exercise.name,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: TrainingTheme.textPrimary,
                              ),
                            ),
                            Text(
                              visual.categoryLabel,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: TrainingTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AspectRatio(
                    aspectRatio: 16 / 10,
                    child: ExerciseImage(
                      exercise,
                      caption: true,
                      showYoutubeAction: true,
                    ),
                  ),
                  if (exercise.primaryMuscles.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: exercise.primaryMuscles
                          .map(
                            (m) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: TrainingTheme.accentSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                m,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: TrainingTheme.accentPurple,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  if (exercise.description != null &&
                      exercise.description!.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      exercise.description!,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: TrainingTheme.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: isSelected
                          ? const Color(0xFFEEEBF8)
                          : TrainingTheme.accentPurple,
                      foregroundColor: isSelected
                          ? TrainingTheme.textPrimary
                          : Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      _toggleSelection(exercise.id);
                      setSheetState(() {});
                    },
                    icon: Icon(
                      isSelected
                          ? Icons.remove_circle_outline_rounded
                          : Icons.add_circle_outline_rounded,
                    ),
                    label: Text(
                      isSelected
                          ? 'Quitar de mi sesión'
                          : 'Agregar a mi sesión',
                      style: const TextStyle(fontWeight: FontWeight.w800),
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

  void _finish() {
    final existingIds = widget.initialExercises
        .map((e) => e.exerciseId)
        .toSet();
    final configs = [
      ...widget.initialExercises.where(
        (e) => _selectedIds.contains(e.exerciseId),
      ),
      for (final id in _selectedIds.where((id) => !existingIds.contains(id)))
        ExerciseConfigModel(
          exerciseId: id,
          sets: const [SetConfigModel(setOrder: 1)],
        ),
    ].indexed.map((e) => e.$2.copyWith(orderIndex: e.$1)).toList();
    Navigator.pop(context, configs);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
