import 'package:material_ui/material_ui.dart';

import 'package:readora/core/strings/app_strings.dart';

Future<String?> showProfileTextDialog(
  BuildContext context,
  String label,
  String initial, {
  bool number = false,
  int? maxLength,
}) {
  var result = initial;
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(label),
      content: TextFormField(
        initialValue: initial,
        maxLength: maxLength,
        keyboardType: number ? TextInputType.number : null,
        onChanged: (value) => result = value,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, result),
          child: const Text(AppStrings.catalogSave),
        ),
      ],
    ),
  );
}

void showProfileSaveError(BuildContext context) => ScaffoldMessenger.of(context)
    .showSnackBar(const SnackBar(content: Text(AppStrings.profileSaveError)));
