import 'dart:convert';

import 'package:flutter_agentic_tools/flutter_agentic_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('http_get returns status and body', () async {
    final tools = HttpTools(
      client: MockClient((r) async => http.Response('hello', 200)),
    );
    final result = await tools.get.execute({
      'url': 'https://api.example.com/data',
    });
    expect(result['status'], 200);
    expect(result['body'], 'hello');
  });

  test('http_get truncates long bodies', () async {
    final tools = HttpTools(
      maxResponseChars: 10,
      client: MockClient((r) async => http.Response('x' * 100, 200)),
    );
    final result = await tools.get.execute({'url': 'https://a.com'});
    expect((result['body'] as String).length, 10);
    expect(result['truncated'], isTrue);
  });

  test('invalid URL returns an error', () async {
    final tools = HttpTools(
      client: MockClient((r) async => http.Response('', 200)),
    );
    final result = await tools.get.execute({'url': 'not a url'});
    expect(result['error'], contains('Invalid URL'));
  });

  test('non-http scheme is rejected', () async {
    final tools = HttpTools(
      client: MockClient((r) async => http.Response('', 200)),
    );
    final result = await tools.get.execute({'url': 'file:///etc/passwd'});
    expect(result['error'], contains('Invalid URL'));
  });

  test('allowedHosts blocks other hosts', () async {
    final tools = HttpTools(
      allowedHosts: ['api.safe.com'],
      client: MockClient((r) async => http.Response('ok', 200)),
    );
    final blocked = await tools.get.execute({'url': 'https://evil.com/x'});
    expect(blocked['error'], contains('Host not allowed'));
    final allowed = await tools.get.execute({'url': 'https://api.safe.com/x'});
    expect(allowed['status'], 200);
  });

  test('http_post_json sends JSON body with content-type header', () async {
    late http.Request captured;
    final tools = HttpTools(
      client: MockClient((r) async {
        captured = r;
        return http.Response('{"ok":true}', 201);
      }),
    );
    final result = await tools.postJson.execute({
      'url': 'https://api.example.com/items',
      'body': jsonEncode({'name': 'x'}),
    });
    expect(result['status'], 201);
    expect(captured.headers['Content-Type'], startsWith('application/json'));
    expect(jsonDecode(captured.body), {'name': 'x'});
  });

  test('http_post_json rejects invalid JSON before sending', () async {
    var called = false;
    final tools = HttpTools(
      client: MockClient((r) async {
        called = true;
        return http.Response('', 200);
      }),
    );
    final result = await tools.postJson.execute({
      'url': 'https://a.com',
      'body': 'not json{',
    });
    expect(result['error'], contains('valid JSON'));
    expect(called, isFalse);
  });

  test('redirect to a disallowed host is blocked', () async {
    final tools = HttpTools(
      allowedHosts: ['api.safe.com'],
      client: MockClient((r) async {
        if (r.url.host == 'api.safe.com') {
          return http.Response(
            '',
            302,
            headers: {'location': 'https://evil.com/steal'},
          );
        }
        return http.Response('leaked', 200);
      }),
    );
    final result = await tools.get.execute({'url': 'https://api.safe.com/x'});
    expect(result['error'], contains('Redirect blocked'));
  });

  test('redirect within allowed hosts is followed', () async {
    final tools = HttpTools(
      allowedHosts: ['api.safe.com'],
      client: MockClient((r) async {
        if (r.url.path == '/old') {
          return http.Response(
            '',
            301,
            headers: {'location': 'https://api.safe.com/new'},
          );
        }
        return http.Response('moved content', 200);
      }),
    );
    final result = await tools.get.execute({'url': 'https://api.safe.com/old'});
    expect(result['status'], 200);
    expect(result['body'], 'moved content');
  });

  test('redirect loop terminates with an error', () async {
    final tools = HttpTools(
      client: MockClient(
        (r) async =>
            http.Response('', 302, headers: {'location': 'https://a.com/loop'}),
      ),
    );
    final result = await tools.get.execute({'url': 'https://a.com/loop'});
    expect(result['error'], contains('Too many redirects'));
  });

  test('network failure returns an error map', () async {
    final tools = HttpTools(
      client: MockClient((r) async => throw http.ClientException('down')),
    );
    final result = await tools.get.execute({'url': 'https://a.com'});
    expect(result['error'], contains('Request failed'));
  });
}
