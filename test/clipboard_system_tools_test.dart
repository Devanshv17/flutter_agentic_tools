import 'package:flutter/services.dart';
import 'package:flutter_agentic_tools/flutter_agentic_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ClipboardTools', () {
    String? clipboardText;

    setUp(() {
      clipboardText = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              clipboardText = (call.arguments as Map)['text'] as String?;
              return null;
            }
            if (call.method == 'Clipboard.getData') {
              // The real platform returns null when the clipboard is empty.
              return clipboardText == null ? null : {'text': clipboardText};
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    test('clipboard_write copies text', () async {
      final result = await ClipboardTools.write.execute({
        'text': 'hello world',
      });
      expect(result['status'], 'copied');
      expect(result['characters'], 11);
      expect(clipboardText, 'hello world');
    });

    test('clipboard_read returns copied text', () async {
      clipboardText = 'from clipboard';
      final result = await ClipboardTools.read.execute({});
      expect(result['text'], 'from clipboard');
      expect(result['empty'], isFalse);
    });

    test('clipboard_read on empty clipboard reports empty', () async {
      final result = await ClipboardTools.read.execute({});
      expect(result['text'], '');
      expect(result['empty'], isTrue);
    });

    test('all exposes read and write', () {
      expect(ClipboardTools.all.map((t) => t.name), [
        'clipboard_read',
        'clipboard_write',
      ]);
    });
  });

  group('SystemTools', () {
    test('system_info reports platform and locale', () async {
      final result = await SystemTools.info.execute({});
      expect(result['platform'], isNotEmpty);
      expect(result.containsKey('locale'), isTrue);
      expect(result.containsKey('timeZone'), isTrue);
    });
  });
}
