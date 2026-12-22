import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class DictationButton extends StatefulWidget {
  const DictationButton({
    super.key,
    required this.controller,
    this.enabled = true,
  });
  final TextEditingController controller;
  final bool enabled;

  @override
  State<DictationButton> createState() => _DictationButtonState();
}

class _DictationButtonState extends State<DictationButton> {
  bool listening = false;

  Future<void> _listen() async {
    setState(() => listening = true);
    try {
      final text = await const MethodChannel(
        'trackerfit/dictation',
      ).invokeMethod<String>('listen');
      if (mounted && text != null && text.trim().isNotEmpty) {
        final value = [
          widget.controller.text.trim(),
          text.trim(),
        ].where((s) => s.isNotEmpty).join(' ');
        widget.controller.value = TextEditingValue(
          text: value,
          selection: TextSelection.collapsed(offset: value.length),
        );
      }
    } on PlatformException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Dictado no disponible.')),
        );
    } finally {
      if (mounted) setState(() => listening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android)
      return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Dictar en español',
      onPressed: listening || !widget.enabled ? null : _listen,
      icon: const Icon(Icons.mic_none),
    );
  }
}
