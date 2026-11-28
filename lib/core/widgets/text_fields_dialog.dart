import 'package:material_ui/material_ui.dart';

import '../utils/l10n_extensions.dart';

class DialogField {
  const DialogField(this.label, {this.key, this.hint, this.initial = '', this.number = false, this.required = false});
  final String label;
  final Key? key;
  final String? hint;
  final String initial;
  final bool number;
  final bool required;
}

/// Dialog with text fields that owns its controllers for its whole life
/// (including the closing animation). Returns trimmed values or null.
Future<List<String>?> showTextFieldsDialog(
  BuildContext context, {
  required String title,
  required List<DialogField> fields,
  String? intro,
  Key? okKey,
}) =>
    showDialog<List<String>>(
      context: context,
      builder: (_) => _TextFieldsDialog(title: title, fields: fields, intro: intro, okKey: okKey),
    );

class _TextFieldsDialog extends StatefulWidget {
  const _TextFieldsDialog({required this.title, required this.fields, this.intro, this.okKey});
  final String title;
  final List<DialogField> fields;
  final String? intro;
  final Key? okKey;

  @override
  State<_TextFieldsDialog> createState() => _TextFieldsDialogState();
}

class _TextFieldsDialogState extends State<_TextFieldsDialog> {
  late final _controllers = [for (final f in widget.fields) TextEditingController(text: f.initial)];
  late final _focus = [for (final _ in widget.fields) FocusNode()];
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.pop(context, [for (final c in _controllers) c.text.trim()]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (widget.intro != null) Text(widget.intro!, textDirection: TextDirection.ltr),
            for (final (i, f) in widget.fields.indexed)
              TextFormField(
                key: f.key,
                controller: _controllers[i],
                focusNode: _focus[i],
                autofocus: i == 0,
                keyboardType: f.number ? const TextInputType.numberWithOptions(decimal: true, signed: true) : null,
                decoration: InputDecoration(labelText: f.label, hintText: f.hint),
                textInputAction: i == widget.fields.length - 1 ? TextInputAction.done : TextInputAction.next,
                onFieldSubmitted: (_) => i == widget.fields.length - 1 ? _submit() : _focus[i + 1].requestFocus(),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (f.required && t.isEmpty) return l10n.fieldRequired;
                  if (f.number && t.isNotEmpty && double.tryParse(t.replaceAll(',', '.')) == null) {
                    return l10n.invalidNumber;
                  }
                  return null;
                },
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(
          key: widget.okKey,
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _submit,
          child: Text(l10n.ok),
        ),
      ],
    );
  }
}

double? parseNumber(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
