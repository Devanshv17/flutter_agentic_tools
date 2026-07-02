import 'dart:io';

import 'package:flutter_agentic/flutter_agentic.dart';

/// Sandboxed file tools — the agent can read/write/list/delete files, but
/// only inside the directory you hand it. Path traversal (`..`, absolute
/// paths) is rejected.
///
/// ```dart
/// final dir = await getApplicationDocumentsDirectory();
/// final agent = GenesisAgent(
///   provider: provider,
///   tools: FileTools(dir.path).all,
/// );
/// ```
class FileTools {
  /// Absolute path of the sandbox root. Files outside it are unreachable.
  final String baseDir;

  /// Refuse to write files larger than this many characters.
  final int maxWriteChars;

  /// Refuse to read files larger than this many bytes.
  final int maxReadBytes;

  FileTools(
    this.baseDir, {
    this.maxWriteChars = 100000,
    this.maxReadBytes = 1024 * 1024,
  });

  /// Resolves [relativePath] inside the sandbox, or throws on escape attempts.
  ///
  /// Two layers: a lexical check (rejects `..` and absolute paths) and, when
  /// the target already exists, a canonical check that follows symlinks — so
  /// a link inside the sandbox pointing outside cannot be used to escape.
  Future<String> _resolve(String relativePath) async {
    if (relativePath.trim().isEmpty) {
      throw const FileSystemException('Path must not be empty');
    }
    final resolved = File('$baseDir/$relativePath').absolute.uri
        .normalizePath()
        .toFilePath();
    final root = Directory(baseDir).absolute.uri.normalizePath().toFilePath();
    if (!_isWithin(root, resolved)) {
      throw FileSystemException(
          'Path escapes the sandbox: $relativePath', relativePath);
    }
    // Canonical (symlink-following) check on the deepest EXISTING part of
    // the path — catches both symlinked files and symlinked parent folders.
    var probe = resolved;
    while (await FileSystemEntity.type(probe) ==
        FileSystemEntityType.notFound) {
      final parent = File(probe).parent.path;
      if (parent == probe) break;
      probe = parent;
    }
    final canonicalRoot = await Directory(baseDir).resolveSymbolicLinks();
    final probeType = await FileSystemEntity.type(probe);
    if (probeType != FileSystemEntityType.notFound) {
      final canonical = await (probeType == FileSystemEntityType.directory
              ? Directory(probe)
              : File(probe))
          .resolveSymbolicLinks();
      if (!_isWithin(canonicalRoot, canonical)) {
        throw FileSystemException(
            'Path escapes the sandbox (symlink): $relativePath', relativePath);
      }
    }
    return resolved;
  }

  static bool _isWithin(String root, String path) {
    if (path == root) return true;
    final rootWithSep = root.endsWith(Platform.pathSeparator)
        ? root
        : '$root${Platform.pathSeparator}';
    return path.startsWith(rootWithSep);
  }

  GenesisTool get write => GenesisTool.define(
        name: 'file_write',
        description:
            'Saves text to a file (relative path inside the app\'s data '
            'folder). Creates parent folders automatically. Call this when '
            'the user asks to save, export, or remember something as a file.',
        params: {
          'path': ToolParam.string(
              description: 'Relative file path, e.g. "notes/todo.txt"',
              required: true),
          'content':
              ToolParam.string(description: 'Text to write', required: true),
          'append': ToolParam.boolean(
              description: 'Append instead of overwrite (default false)'),
        },
        execute: (args) async {
          final content = args['content'] as String? ?? '';
          if (content.length > maxWriteChars) {
            return {'error': 'Content exceeds $maxWriteChars characters.'};
          }
          try {
            final file = File(await _resolve(args['path'] as String));
            await file.parent.create(recursive: true);
            if (args['append'] == true) {
              await file.writeAsString(content, mode: FileMode.append);
            } else {
              await file.writeAsString(content);
            }
            return {'status': 'written', 'path': args['path'], 'bytes': content.length};
          } on FileSystemException catch (e) {
            return {'error': e.message};
          }
        },
      );

  GenesisTool get read => GenesisTool.define(
        name: 'file_read',
        description:
            'Reads a text file previously saved in the app\'s data folder.',
        params: {
          'path': ToolParam.string(
              description: 'Relative file path, e.g. "notes/todo.txt"',
              required: true),
        },
        execute: (args) async {
          try {
            final file = File(await _resolve(args['path'] as String));
            if (!await file.exists()) {
              return {'error': 'File not found: ${args['path']}'};
            }
            if (await file.length() > maxReadBytes) {
              return {'error': 'File larger than $maxReadBytes bytes.'};
            }
            return {'content': await file.readAsString()};
          } on FileSystemException catch (e) {
            return {'error': e.message};
          }
        },
      );

  GenesisTool get list => GenesisTool.define(
        name: 'file_list',
        description:
            'Lists files and folders in the app\'s data folder (or a '
            'subfolder). Use this to discover what files exist.',
        params: {
          'path': ToolParam.string(
              description: 'Relative folder path; empty for the root'),
        },
        execute: (args) async {
          try {
            final rel = (args['path'] as String?) ?? '';
            final dir =
                Directory(rel.trim().isEmpty ? baseDir : await _resolve(rel));
            if (!await dir.exists()) {
              return {'error': 'Folder not found: $rel'};
            }
            final entries = <Map<String, dynamic>>[];
            await for (final entity in dir.list()) {
              final name = entity.uri.pathSegments
                  .lastWhere((s) => s.isNotEmpty, orElse: () => '');
              entries.add({
                'name': name,
                'type': entity is Directory ? 'folder' : 'file',
              });
            }
            return {'entries': entries, 'count': entries.length};
          } on FileSystemException catch (e) {
            return {'error': e.message};
          }
        },
      );

  GenesisTool get delete => GenesisTool.define(
        name: 'file_delete',
        description:
            'Deletes a file from the app\'s data folder. Only call this when '
            'the user explicitly asks to delete a file.',
        params: {
          'path': ToolParam.string(
              description: 'Relative file path to delete', required: true),
        },
        execute: (args) async {
          try {
            final file = File(await _resolve(args['path'] as String));
            if (!await file.exists()) {
              return {'error': 'File not found: ${args['path']}'};
            }
            await file.delete();
            return {'status': 'deleted', 'path': args['path']};
          } on FileSystemException catch (e) {
            return {'error': e.message};
          }
        },
      );

  List<GenesisTool> get all => [write, read, list, delete];
}
