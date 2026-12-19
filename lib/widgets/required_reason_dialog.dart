import 'package:flutter/material.dart';

Future<String?> showRequiredReasonDialog(
  BuildContext context, {
  required String title,
  String? prompt,
  String fieldLabel = 'Alasan',
  String confirmLabel = 'Lanjutkan',
  String cancelLabel = 'Kembali',
}) {
  final form = GlobalKey<FormState>();
  var reason = '';
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (prompt != null) ...[Text(prompt), const SizedBox(height: 16)],
            TextFormField(
              autofocus: true,
              maxLength: 1000,
              maxLines: 3,
              decoration: InputDecoration(labelText: fieldLabel),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Alasan wajib diisi.' : null,
              onSaved: (value) => reason = value!.trim(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(cancelLabel),
        ),
        FilledButton(
          onPressed: () {
            final formState = form.currentState!;
            if (!formState.validate()) return;
            formState.save();
            Navigator.pop(dialogContext, reason);
          },
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}
