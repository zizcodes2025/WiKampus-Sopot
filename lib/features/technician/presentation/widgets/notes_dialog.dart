import 'package:flutter/material.dart';

import '../../../../core/app_colors.dart';

/// Resolution notes must say what was done; the database rejects empty
/// notes when resolving.
String? validateResolutionNotes(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Please describe what you did to fix it';
  if (text.length < 10) {
    return 'Please add a little more detail (at least 10 characters)';
  }
  if (text.length > 2000) return 'Notes must be 2000 characters or fewer';
  return null;
}

/// Dialog that asks for notes. Pops with the trimmed text, or null when
/// cancelled. When [required] is false an empty answer pops with ''.
class NotesDialog extends StatefulWidget {
  const NotesDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.hintText,
    this.required = true,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String? hintText;
  final bool required;

  @override
  State<NotesDialog> createState() => _NotesDialogState();
}

class _NotesDialogState extends State<NotesDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.message,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _controller,
              autofocus: true,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: widget.hintText),
              validator: widget.required
                  ? validateResolutionNotes
                  : (value) => (value?.trim().length ?? 0) > 2000
                      ? 'Notes must be 2000 characters or fewer'
                      : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _confirm, child: Text(widget.confirmLabel)),
      ],
    );
  }
}
