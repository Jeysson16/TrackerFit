import 'package:flutter/material.dart';

const recipes = [
  (
    'Quinua con pollo y zapallo',
    '½ taza de quinua cocida, 100 g de pollo y ½ taza de zapallo.',
    'Cocina el zapallo al vapor y el pollo a la plancha. Mezcla con la quinua caliente.',
  ),
  (
    'Avena con plátano',
    '½ taza de avena, 1 plátano y 1 taza de leche o bebida vegetal.',
    'Cuece la avena en la leche, remueve y añade el plátano en rodajas.',
  ),
  (
    'Tortilla de espinaca y papa',
    '2 huevos, 1 papa cocida y 1 puñado de espinaca.',
    'Saltea la espinaca, añade la papa en rodajas y los huevos batidos. Cocina por ambos lados.',
  ),
  (
    'Guiso de lentejas con arroz',
    '½ taza de lentejas cocidas, ½ taza de arroz cocido, 1 zanahoria y caldo.',
    'Cuece la zanahoria picada en el caldo. Añade las lentejas y sirve con el arroz.',
  ),
  (
    'Pescado con camote',
    '1 filete de pescado, 1 camote y perejil.',
    'Hornea el camote en cubos y añade el pescado hasta que esté cocido. Termina con perejil.',
  ),
  (
    'Crema de zapallo y garbanzos',
    '1 taza de zapallo, ½ taza de garbanzos cocidos y caldo.',
    'Cocina el zapallo en el caldo. Licúa con los garbanzos y ajusta la textura con caldo.',
  ),
  (
    'Yogur con papaya y avena',
    '¾ taza de yogur, ½ taza de papaya y 2 cucharadas de avena.',
    'Corta la papaya y sírvela con el yogur y la avena.',
  ),
  (
    'Arroz salteado con tofu',
    '½ taza de arroz cocido, 100 g de tofu y ½ taza de verduras.',
    'Dora el tofu en cubos, saltea las verduras y añade el arroz hasta calentarlo.',
  ),
];

class RecipeBrowser extends StatefulWidget {
  const RecipeBrowser({super.key});
  @override
  State<RecipeBrowser> createState() => _RecipeBrowserState();
}

class _RecipeBrowserState extends State<RecipeBrowser> {
  String query = '';
  String normalize(String value) => value
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u');

  @override
  Widget build(BuildContext context) {
    final matches = recipes.where(
      (r) => normalize('${r.$1} ${r.$2}').contains(normalize(query.trim())),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Recetas')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            decoration: const InputDecoration(
              labelText: 'Buscar por plato o ingrediente',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => query = v),
          ),
          if (matches.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Sin recetas con ese ingrediente.'),
            ),
          for (final r in matches)
            ExpansionTile(
              key: ValueKey(r.$1),
              title: Text(r.$1),
              expandedAlignment: Alignment.centerLeft,
              childrenPadding: const EdgeInsets.all(12),
              children: [
                Text(r.$2),
                const SizedBox(height: 8),
                Text(r.$3),
                TextButton(
                  onPressed: () => Navigator.pop(
                    context,
                    'Adapta esta receta a mi perfil y estima los macros por porción: ${r.$1}. ${r.$2} ${r.$3}',
                  ),
                  child: const Text('Personalizar con Gemini'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
