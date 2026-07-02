import 'dart:io';

import 'package:flutter_agentic_tools/flutter_agentic_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;
  late FileTools tools;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('file_tools_test');
    tools = FileTools(tempDir.path);
  });

  tearDown(() => tempDir.delete(recursive: true));

  test('write then read round-trips', () async {
    final written = await tools.write.execute({
      'path': 'notes/todo.txt',
      'content': 'buy milk',
    });
    expect(written['status'], 'written');

    final read = await tools.read.execute({'path': 'notes/todo.txt'});
    expect(read['content'], 'buy milk');
  });

  test('append mode adds to the file', () async {
    await tools.write.execute({'path': 'log.txt', 'content': 'a'});
    await tools.write.execute({
      'path': 'log.txt',
      'content': 'b',
      'append': true,
    });
    final read = await tools.read.execute({'path': 'log.txt'});
    expect(read['content'], 'ab');
  });

  test('read missing file returns an error, not a throw', () async {
    final result = await tools.read.execute({'path': 'ghost.txt'});
    expect(result['error'], contains('not found'));
  });

  test('list shows files and folders', () async {
    await tools.write.execute({'path': 'a.txt', 'content': 'x'});
    await tools.write.execute({'path': 'sub/b.txt', 'content': 'y'});
    final result = await tools.list.execute({'path': ''});
    final entries = result['entries'] as List;
    final names = entries.map((e) => (e as Map)['name']).toSet();
    expect(names, {'a.txt', 'sub'});
  });

  test('delete removes the file', () async {
    await tools.write.execute({'path': 'x.txt', 'content': 'x'});
    final result = await tools.delete.execute({'path': 'x.txt'});
    expect(result['status'], 'deleted');
    final read = await tools.read.execute({'path': 'x.txt'});
    expect(read['error'], isNotNull);
  });

  group('sandbox escapes are blocked', () {
    test('.. traversal', () async {
      final result = await tools.read.execute({'path': '../secret.txt'});
      expect(result['error'], contains('escapes'));
    });

    test('nested .. traversal', () async {
      final result = await tools.write.execute({
        'path': 'a/../../evil.txt',
        'content': 'x',
      });
      expect(result['error'], contains('escapes'));
    });

    test('list outside sandbox', () async {
      final result = await tools.list.execute({'path': '../..'});
      expect(result['error'], contains('escapes'));
    });

    test('delete outside sandbox', () async {
      final result = await tools.delete.execute({'path': '../victim'});
      expect(result['error'], contains('escapes'));
    });

    test('symlink pointing outside the sandbox is blocked', () async {
      final outside = await Directory.systemTemp.createTemp('outside');
      addTearDown(() => outside.delete(recursive: true));
      final secret = File('${outside.path}/secret.txt')
        ..writeAsStringSync('classified');
      await Link('${tempDir.path}/sneaky.txt').create(secret.path);

      final read = await tools.read.execute({'path': 'sneaky.txt'});
      expect(read['error'], contains('escapes'));
      final write = await tools.write.execute({
        'path': 'sneaky.txt',
        'content': 'overwrite',
      });
      expect(write['error'], contains('escapes'));
      expect(secret.readAsStringSync(), 'classified'); // untouched
    });

    test('symlinked directory outside the sandbox is blocked', () async {
      final outside = await Directory.systemTemp.createTemp('outside_dir');
      addTearDown(() => outside.delete(recursive: true));
      await Link('${tempDir.path}/portal').create(outside.path);

      final result = await tools.write.execute({
        'path': 'portal/evil.txt',
        'content': 'x',
      });
      expect(result['error'], contains('escapes'));
    });
  });

  test('oversized write is refused', () async {
    final small = FileTools(tempDir.path, maxWriteChars: 5);
    final result = await small.write.execute({
      'path': 'big.txt',
      'content': '123456',
    });
    expect(result['error'], contains('exceeds'));
  });

  test('oversized read is refused', () async {
    await tools.write.execute({'path': 'big.txt', 'content': 'x' * 100});
    final small = FileTools(tempDir.path, maxReadBytes: 10);
    final result = await small.read.execute({'path': 'big.txt'});
    expect(result['error'], contains('larger'));
  });

  test('all exposes the four tools with unique names', () {
    final names = tools.all.map((t) => t.name).toList();
    expect(names, ['file_write', 'file_read', 'file_list', 'file_delete']);
  });
}
