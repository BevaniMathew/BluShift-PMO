import 'package:flutter/material.dart';

Future<String?> showPhaseDialog(BuildContext context, {String? initialName}) {
  var phaseName = initialName ?? '';
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(initialName == null ? 'Add phase' : 'Rename phase'),
      content: SizedBox(
        width: 420,
        child: TextFormField(
          key: const Key('phase-name-field'),
          autofocus: true,
          initialValue: initialName,
          decoration: const InputDecoration(
            labelText: 'Phase name',
            hintText: 'e.g. Discovery',
          ),
          onChanged: (value) => phaseName = value,
          onFieldSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.of(context).pop(value.trim());
            }
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('submit-phase-button'),
          onPressed: () {
            if (phaseName.trim().isNotEmpty) {
              Navigator.of(context).pop(phaseName.trim());
            }
          },
          child: Text(initialName == null ? 'Add phase' : 'Save name'),
        ),
      ],
    ),
  );
}
