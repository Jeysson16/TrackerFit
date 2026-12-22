import 'package:flutter/material.dart';

import '../../models/digestive_health.dart';

class DigestiveHealthFields extends StatelessWidget {
  final DigestiveHealth value;
  final ValueChanged<DigestiveHealth> onChanged;
  final bool enabled;

  const DigestiveHealthFields({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  static const _deepGreen = Color(0xFF123C32);
  static const _midGreen = Color(0xFF245441);
  static const _softMint = Color(0xFFE6F3E9);
  static const _border = Color(0xFFD5E1D8);

  InputDecoration _fieldDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _deepGreen, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F9F6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDFE8E1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _softMint,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.health_and_safety_outlined,
                  size: 17,
                  color: _midGreen,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Salud digestiva',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: _deepGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '¿Padeces alguna enfermedad del estómago o condición digestiva?',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<DigestiveHealthStatus>(
            initialValue: value.status,
            isExpanded: true,
            decoration: _fieldDecoration('Condición digestiva'),
            items: const [
              DropdownMenuItem(
                value: DigestiveHealthStatus.unspecified,
                child: Text('Prefiero no indicarlo'),
              ),
              DropdownMenuItem(
                value: DigestiveHealthStatus.none,
                child: Text('No tengo una condición conocida'),
              ),
              DropdownMenuItem(
                value: DigestiveHealthStatus.reported,
                child: Text('Sí, tengo una condición digestiva'),
              ),
            ],
            onChanged: enabled
                ? (status) {
                    if (status == null || status == value.status) return;
                    onChanged(DigestiveHealth(status: status));
                  }
                : null,
          ),
          if (value.status == DigestiveHealthStatus.reported) ...[
            const SizedBox(height: 12),
            TextFormField(
              initialValue: value.condition,
              enabled: enabled,
              maxLines: 2,
              decoration: _fieldDecoration(
                '¿Cuál o cuáles?',
                hint: 'Por ejemplo: gastritis, reflujo u otra condición',
              ),
              validator: (text) => (text ?? '').trim().isEmpty
                  ? 'Indica la condición digestiva'
                  : null,
              onChanged: (text) => onChanged(
                DigestiveHealth(
                  status: value.status,
                  condition: text,
                  dietaryNotes: value.dietaryNotes,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: value.dietaryNotes,
              enabled: enabled,
              maxLines: 3,
              decoration: _fieldDecoration(
                'Alimentos e indicaciones (opcional)',
                hint:
                    'Alimentos que te causan molestias o indicaciones de tu profesional de salud',
              ),
              onChanged: (text) => onChanged(
                DigestiveHealth(
                  status: value.status,
                  condition: value.condition,
                  dietaryNotes: text,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE3ECE5)),
              ),
              child: const Text(
                'Usaremos estos datos al sugerir comidas. Las sugerencias no sustituyen un plan indicado por tu profesional de salud.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Colors.black54,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
