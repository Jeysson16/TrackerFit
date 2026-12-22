import '../../widgets/exercise_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../../core/services/app_auth_service.dart';
import '../../../models/exercise_model.dart';
import '../../../models/training_type_model.dart';
import '../../../repositories/training_repository.dart';

class ExerciseMaintainerScreen extends ConsumerStatefulWidget {
  const ExerciseMaintainerScreen({super.key});

  @override
  ConsumerState<ExerciseMaintainerScreen> createState() =>
      _ExerciseMaintainerScreenState();
}

class _ExerciseMaintainerScreenState
    extends ConsumerState<ExerciseMaintainerScreen> {
  final _searchController = TextEditingController();
  final Set<String> _selectedTypeIds = {};

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(trainingRepositoryProvider);
    final types = repo.getTrainingTypes();
    final query = _searchController.text.trim().toLowerCase();
    var exercises = repo.getExercises();
    if (_selectedTypeIds.isNotEmpty) {
      exercises = exercises
          .where(
            (exercise) => exercise.trainingTypes.any(_selectedTypeIds.contains),
          )
          .toList();
    }
    if (query.isNotEmpty) {
      exercises = exercises
          .where(
            (exercise) =>
                '${exercise.name} ${exercise.description ?? ''} ${exercise.primaryMuscles.join(' ')}'
                    .toLowerCase()
                    .contains(query),
          )
          .toList();
    }
    exercises.sort((a, b) => a.name.compareTo(b.name));

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: AppBar(title: const Text('Biblioteca de ejercicios')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final saved = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (_) => const _CustomExerciseScreen()),
          );
          if (saved == true && mounted) setState(() {});
        },
        icon: const Icon(Icons.add),
        label: const Text('Ejercicio personal'),
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF111827),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'Explora el catálogo por tipo de entrenamiento o crea ejercicios propios para tus sesiones.',
              style: TextStyle(color: Colors.white, height: 1.35),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Buscar ejercicio, músculo o equipo',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 42,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: types
                  .map(
                    (type) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(type.name),
                        selected: _selectedTypeIds.contains(type.id),
                        onSelected: (selected) => setState(
                          () => selected
                              ? _selectedTypeIds.add(type.id)
                              : _selectedTypeIds.remove(type.id),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: exercises.isEmpty
                ? const Center(
                    child: Text('No hay ejercicios para este filtro.'),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                    itemCount: exercises.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _exerciseTile(exercises[index], types),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _exerciseTile(
    ExerciseModel exercise,
    List<TrainingTypeModel> allTypes,
  ) {
    final linkedTypes = allTypes.where(
      (type) => exercise.trainingTypes.contains(type.id),
    );
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 58,
            height: 58,
            child: ExerciseImage(exercise),
          ),
        ),
        title: Text(
          exercise.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              exercise.primaryMuscles.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 4,
              children: linkedTypes
                  .take(2)
                  .map(
                    (type) => Chip(
                      label: Text(
                        type.name,
                        style: const TextStyle(fontSize: 10),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}

class _CustomExerciseScreen extends ConsumerStatefulWidget {
  const _CustomExerciseScreen();

  @override
  ConsumerState<_CustomExerciseScreen> createState() =>
      _CustomExerciseScreenState();
}

class _CustomExerciseScreenState extends ConsumerState<_CustomExerciseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final Set<String> _typeIds = {};
  final Set<String> _primaryMuscles = {};

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _typeIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Indica al menos un tipo de entrenamiento.'),
        ),
      );
      return;
    }
    final repo = ref.read(trainingRepositoryProvider);
    final types = repo.getTrainingTypes();
    final primarySport = types
        .firstWhere((type) => _typeIds.contains(type.id))
        .sportId;
    final exercise = ExerciseModel(
      id: const Uuid().v4(),
      name: _name.text.trim(),
      sportId: primarySport,
      description: _description.text.trim().isEmpty
          ? null
          : _description.text.trim(),
      primaryMuscles: _primaryMuscles.toList(),
      trainingTypes: _typeIds.toList(),
      secondaryMuscles: const [],
    );
    await repo.saveExercise(exercise);
    final userId = ref.read(currentUserIdProvider);
    if (userId != null && userId.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection('user_exercises')
          .doc(exercise.id)
          .set({
            ...exercise.toJson(),
            'user_id': userId,
          }, SetOptions(merge: true));
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(trainingRepositoryProvider);
    final types = repo.getTrainingTypes();
    final muscles = repo.getMuscleGroups();
    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo ejercicio personal')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nombre'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Ingresa un nombre'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Descripción o indicaciones',
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Tipos de entrenamiento',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: types
                  .map(
                    (type) => FilterChip(
                      label: Text(type.name),
                      selected: _typeIds.contains(type.id),
                      onSelected: (selected) => setState(
                        () => selected
                            ? _typeIds.add(type.id)
                            : _typeIds.remove(type.id),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 20),
            const Text(
              'Músculos principales',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: muscles
                  .map(
                    (muscle) => FilterChip(
                      label: Text(muscle.name),
                      selected: _primaryMuscles.contains(muscle.id),
                      onSelected: (selected) => setState(
                        () => selected
                            ? _primaryMuscles.add(muscle.id)
                            : _primaryMuscles.remove(muscle.id),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Guardar ejercicio'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }
}
