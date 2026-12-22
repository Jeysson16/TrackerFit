import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/services/app_auth_service.dart';
import '../../../models/sport_model.dart';
import '../../../models/workout_template_model.dart';
import '../../../repositories/training_repository.dart';
import '../template_editor_screen.dart';

class TemplateMaintainerScreen extends ConsumerStatefulWidget {
  const TemplateMaintainerScreen({super.key, this.initialTemplate});

  final WorkoutTemplateModel? initialTemplate;

  @override
  ConsumerState<TemplateMaintainerScreen> createState() =>
      _TemplateMaintainerScreenState();
}

class _TemplateMaintainerScreenState
    extends ConsumerState<TemplateMaintainerScreen> {
  int _refresh = 0;

  Future<void> _openEditor([WorkoutTemplateModel? template]) async {
    final result = await Navigator.push<WorkoutTemplateModel>(
      context,
      MaterialPageRoute(
        builder: (_) => TemplateEditorScreen(initialTemplate: template),
      ),
    );
    if (result != null && mounted) setState(() => _refresh++);
  }

  Future<void> _delete(WorkoutTemplateModel template) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar distribución'),
        content: Text(
          '¿Eliminar "${template.name}"? Esta acción no borra tus sesiones registradas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final repo = ref.read(trainingRepositoryProvider);
    await repo.deleteTemplate(template.id);
    final userId = ref.read(currentUserIdProvider);
    if (userId != null && userId.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection('user_workout_templates')
          .doc(template.id)
          .delete();
    }
    if (mounted) setState(() => _refresh++);
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(trainingRepositoryProvider);
    final sports = repo.getSports();
    final templates = repo.getTemplates();
    return Scaffold(
      appBar: AppBar(title: const Text('Distribuciones semanales')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add),
        label: const Text('Nueva distribución'),
      ),
      body: templates.isEmpty
          ? const Center(
              child: Text('Crea una distribución para organizar tu semana.'),
            )
          : ListView.separated(
              key: ValueKey(_refresh),
              padding: const EdgeInsets.all(16),
              itemCount: templates.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final template = templates[index];
                final typeDays = template.days
                    .where((day) => !day.isRestDay)
                    .length;
                final names = _sportNames(template, sports).join(' · ');
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    onTap: () => _openEditor(template),
                    leading: const CircleAvatar(
                      child: Icon(Icons.calendar_month_outlined),
                    ),
                    title: Text(
                      template.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '$names\n$typeDays día(s) de entrenamiento por semana',
                    ),
                    isThreeLine: true,
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Eliminar distribución',
                      onPressed: () => _delete(template),
                    ),
                  ),
                );
              },
            ),
    );
  }

  List<String> _sportNames(
    WorkoutTemplateModel template,
    List<SportModel> sports,
  ) {
    final ids = template.sportIds.isEmpty
        ? [template.sportId]
        : template.sportIds;
    return ids
        .map(
          (id) => sports
              .firstWhere(
                (sport) => sport.id == id,
                orElse: () => SportModel(id: id, name: id),
              )
              .name,
        )
        .toList();
  }
}
