import 'package:material_ui/material_ui.dart';

import '../../../i18n/gen/strings.g.dart';

/// Confirms that a code did not work, with an optional remark for the
/// coordinator. Null when the maker goes back; may be empty.
Future<String?> askMakerNote(BuildContext context) => showDialog<String>(
  context: context,
  builder: (_) => const _MakerNoteDialog(),
);

class _MakerNoteDialog extends StatefulWidget {
  const _MakerNoteDialog();

  @override
  State<_MakerNoteDialog> createState() => _MakerNoteDialogState();
}

class _MakerNoteDialogState extends State<_MakerNoteDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    return AlertDialog(
      title: Text(t.takerBond.makerNoteTitle),
      content: TextField(
        key: const Key('maker_note'),
        controller: _note,
        maxLength: 500,
        minLines: 1,
        maxLines: 4,
        decoration: InputDecoration(
          labelText: t.takerBond.makerNoteHint,
          helperText: t.takerBond.makerNoteHelp,
          helperMaxLines: 3,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.common.buttons.cancel),
        ),
        FilledButton(
          key: const Key('maker_note_confirm'),
          onPressed: () => Navigator.pop(context, _note.text.trim()),
          child: Text(t.takerBond.makerNoteConfirm),
        ),
      ],
    );
  }
}
