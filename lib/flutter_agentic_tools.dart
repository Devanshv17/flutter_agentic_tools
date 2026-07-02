/// flutter_agentic_tools — ready-made device tools for Flutter AI agents.
///
/// Clipboard, sandboxed file access, guarded HTTP, and system info tools
/// that plug straight into a `AgenticAgent` from flutter_agentic.
///
/// ```dart
/// import 'package:flutter_agentic_tools/flutter_agentic_tools.dart';
///
/// final agent = AgenticAgent(
///   provider: provider,
///   tools: [
///     ...ClipboardTools.all,
///     ...FileTools(docsDir.path).all,
///     ...HttpTools(allowedHosts: ['api.example.com']).all,
///     ...SystemTools.all,
///   ],
/// );
/// ```
library;

export 'src/clipboard_tools.dart';
export 'src/file_tools.dart';
export 'src/http_tools.dart';
export 'src/system_tools.dart';
