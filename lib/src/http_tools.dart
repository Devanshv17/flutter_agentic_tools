import 'dart:convert';

import 'package:flutter_agentic/flutter_agentic.dart';
import 'package:http/http.dart' as http;

/// HTTP tools — let the agent call web APIs.
///
/// Restrict where the agent may reach with [allowedHosts]; requests to any
/// other host return an error to the model instead of executing.
///
/// ```dart
/// final tools = HttpTools(allowedHosts: ['api.example.com']).all;
/// ```
class HttpTools {
  /// Hosts the agent may contact. Empty means any host is allowed.
  final List<String> allowedHosts;

  /// Response bodies longer than this are truncated before being returned
  /// to the model (protects the context window).
  final int maxResponseChars;

  final Duration timeout;
  final http.Client _client;

  HttpTools({
    this.allowedHosts = const [],
    this.maxResponseChars = 20000,
    this.timeout = const Duration(seconds: 20),
    http.Client? client,
  }) : _client = client ?? http.Client();

  Map<String, dynamic>? _checkUrl(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      return {'error': 'Invalid URL: $raw'};
    }
    if (allowedHosts.isNotEmpty && !allowedHosts.contains(uri.host)) {
      return {'error': 'Host not allowed: ${uri.host}'};
    }
    return null;
  }

  /// GET that validates the allow-list on **every redirect hop**, so an
  /// allowed host cannot 302 the agent to a disallowed one.
  Future<Map<String, dynamic>> _guardedGet(Uri uri) async {
    var current = uri;
    for (var hop = 0; hop < 5; hop++) {
      final request = http.Request('GET', current)..followRedirects = false;
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed);
      final location = response.headers['location'];
      if (response.statusCode >= 300 &&
          response.statusCode < 400 &&
          location != null) {
        current = current.resolve(location);
        final blocked = _checkUrl(current.toString());
        if (blocked != null) {
          return {'error': 'Redirect blocked: ${blocked['error']}'};
        }
        continue;
      }
      return _respond(response);
    }
    return {'error': 'Too many redirects'};
  }

  Map<String, dynamic> _respond(http.Response response) {
    var body = response.body;
    final truncated = body.length > maxResponseChars;
    if (truncated) body = body.substring(0, maxResponseChars);
    return {
      'status': response.statusCode,
      'body': body,
      if (truncated) 'truncated': true,
    };
  }

  GenesisTool get get => GenesisTool.define(
        name: 'http_get',
        description:
            'Performs an HTTP GET request and returns the response body. '
            'Call this to fetch data from a web API or page.',
        params: {
          'url': ToolParam.string(
              description: 'Full URL including https://', required: true),
        },
        execute: (args) async {
          final url = args['url'] as String? ?? '';
          final blocked = _checkUrl(url);
          if (blocked != null) return blocked;
          try {
            return await _guardedGet(Uri.parse(url));
          } catch (e) {
            return {'error': 'Request failed: $e'};
          }
        },
      );

  GenesisTool get postJson => GenesisTool.define(
        name: 'http_post_json',
        description:
            'Performs an HTTP POST with a JSON body and returns the response. '
            'Call this to send data to a web API.',
        params: {
          'url': ToolParam.string(
              description: 'Full URL including https://', required: true),
          'body': ToolParam.string(
              description: 'The JSON body to send, as a string',
              required: true),
        },
        execute: (args) async {
          final url = args['url'] as String? ?? '';
          final blocked = _checkUrl(url);
          if (blocked != null) return blocked;
          final rawBody = args['body'] as String? ?? '{}';
          try {
            jsonDecode(rawBody); // validate early so the model gets feedback
          } on FormatException {
            return {'error': 'body is not valid JSON'};
          }
          try {
            final response = await _client
                .post(Uri.parse(url),
                    headers: {'Content-Type': 'application/json'},
                    body: rawBody)
                .timeout(timeout);
            return _respond(response);
          } catch (e) {
            return {'error': 'Request failed: $e'};
          }
        },
      );

  List<GenesisTool> get all => [get, postJson];
}
