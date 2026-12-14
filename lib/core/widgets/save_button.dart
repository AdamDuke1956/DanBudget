import 'package:flutter/material.dart';

/// Keeps a submitted form mounted on failure and prevents repeated writes.
class SaveButton extends StatefulWidget {
  const SaveButton({super.key, required this.label, required this.onPressed});
  final String label;
  final Future<void> Function()? onPressed;

  @override
  State<SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends State<SaveButton> {
  bool _saving = false;
  bool _failed = false;

  Future<void> _submit() async {
    final save = widget.onPressed;
    if (_saving || save == null) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await save();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_failed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                'Couldn’t save changes. Check your entries and try again.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        FilledButton(
          onPressed: _saving || widget.onPressed == null ? null : _submit,
          child: Text(
            _saving ? 'Saving…' : widget.label,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
