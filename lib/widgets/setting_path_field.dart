import 'package:flutter/material.dart';

class SettingPathField extends StatelessWidget {
  const SettingPathField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.onPick,
    this.folder = false,
    super.key,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final Future<String?> Function() onPick;
  final bool folder;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder(),
            isDense: true,
            suffixIcon: IconButton(
              tooltip: folder
                  ? 'Ordner auswählen / Browse for folder'
                  : 'Datei auswählen / Browse for file',
              icon: Icon(
                  folder ? Icons.folder_open_rounded : Icons.file_open_rounded),
              onPressed: () async {
                final selected = await onPick();
                if (selected != null && selected.isNotEmpty) {
                  controller.text = selected;
                }
              },
            ),
          ),
        ),
      );
}
