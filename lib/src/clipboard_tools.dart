import 'package:flutter/services.dart';
import 'package:flutter_agentic/flutter_agentic.dart';

/// Clipboard tools — let the agent read and set the system clipboard.
class ClipboardTools {
  ClipboardTools._();

  /// Reads the current text on the clipboard.
  static final GenesisTool read = GenesisTool.define(
    name: 'clipboard_read',
    description:
        'Reads the current text content of the device clipboard. Call this '
        'when the user refers to something they copied.',
    params: {},
    execute: (args) async {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      return {'text': data?.text ?? '', 'empty': data?.text == null};
    },
  );

  /// Writes text to the clipboard.
  static final GenesisTool write = GenesisTool.define(
    name: 'clipboard_write',
    description:
        'Copies text to the device clipboard so the user can paste it '
        'elsewhere. Call this when the user asks to copy something.',
    params: {
      'text': ToolParam.string(
        description: 'The text to place on the clipboard',
        required: true,
      ),
    },
    execute: (args) async {
      final text = args['text'] as String? ?? '';
      await Clipboard.setData(ClipboardData(text: text));
      return {'status': 'copied', 'characters': text.length};
    },
  );

  static List<GenesisTool> get all => [read, write];
}
