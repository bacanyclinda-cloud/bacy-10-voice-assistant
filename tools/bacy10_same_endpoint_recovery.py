"""Bounded same-endpoint token recovery for the pinned BACY-10 Android source."""
from pathlib import Path
import sys

DART = r'''import 'package:http/http.dart' as http;

/// Retry only transient transport failures on the same endpoint.
/// Never rotate projects or retry a quota/authentication rejection.
Future<http.StreamedResponse> sendVoiceTokenRequest(
  http.Client client, http.BaseRequest source, Uri endpoint, {
  Future<void> Function(Duration)? wait,
  bool allowIndependentBackup = false,
}) async {
  final pause = wait ?? Future<void>.delayed;
  final body = await source.finalize().toBytes();
  final headers = Map<String, String>.from(source.headers);
  http.Request makeRequest(Uri target) {
    final request = http.Request(source.method, target)
      ..followRedirects = false
      ..persistentConnection = source.persistentConnection
      ..bodyBytes = body;
    request.headers.addAll(headers);
    return request;
  }
  for (var attempt = 0; attempt < 3; attempt++) {
    try {
      final response = await client.send(makeRequest(endpoint));
      if (!const {502, 503, 504}.contains(response.statusCode)) return response;
      if (attempt == 2) {
        if (!allowIndependentBackup || endpoint.scheme != 'https' || endpoint.path != '/token' || endpoint.hasQuery) return response;
        try {
          final backup = await client.send(makeRequest(endpoint.replace(path:'/token/backup')));
          if (backup.statusCode == 200 || backup.statusCode == 201) {
            await response.stream.drain<void>();
            return backup;
          }
          await backup.stream.drain<void>();
        } on http.ClientException { /* Keep original failure. */ }
        return response;
      }
      await response.stream.drain<void>();
    } on http.ClientException {
      if (attempt == 2) rethrow;
    }
    await pause(Duration(milliseconds: 350 * (attempt + 1)));
  }
  throw StateError('Unreachable token retry state');
}
'''
TEST = r'''import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import '../lib/support/bacy10_token_recovery.dart';

void main() {
  final endpoint = Uri.parse('https://voice.example.test/token');
  Future<void> noWait(Duration _) async {}
  http.Request input() => http.Request('POST', endpoint)
    ..headers['Authorization'] = 'Bearer fake-test-only'
    ..body = '{"room":"test"}';

  test('recovers transient gateway failure on the same endpoint', () async {
    var calls = 0;
    final c = MockClient((r) async {
      calls++;
      expect(r.url, endpoint);
      expect(r.headers['authorization'], 'Bearer fake-test-only');
      expect(r.body, '{"room":"test"}');
      expect(r.followRedirects, isFalse);
      return http.Response('', calls == 1 ? 503 : 201);
    });
    final response = await sendVoiceTokenRequest(c, input(), endpoint, wait: noWait);
    expect(response.statusCode, 201);
    expect(calls, 2);
  });

  for (final status in [401, 403, 429, 302]) {
    test('does not retry or redirect status $status', () async {
      var calls = 0;
      final c = MockClient((r) async {
        calls++;
        return http.Response('', status);
      });
      final response = await sendVoiceTokenRequest(c, input(), endpoint, wait: noWait);
      expect(response.statusCode, status);
      expect(calls, 1);
    });
  }

  test('stops after three transient failures', () async {
    var calls = 0;
    final c = MockClient((r) async {
      calls++;
      return http.Response('', 502);
    });
    final response = await sendVoiceTokenRequest(c, input(), endpoint, wait: noWait);
    expect(response.statusCode, 502);
    expect(calls, 3);
  });

  test('uses same-origin independent backup only after transient gateway failures', () async {
    var calls = 0;
    final c = MockClient((r) async {
      calls++;
      expect(r.url.host, endpoint.host);
      expect(r.headers['authorization'], 'Bearer fake-test-only');
      if (calls <= 3) {expect(r.url.path, '/token');return http.Response('',503);}
      expect(r.url.path, '/token/backup');
      return http.Response('',201);
    });
    final result=await sendVoiceTokenRequest(c,input(),endpoint,wait:noWait,allowIndependentBackup:true);
    expect(result.statusCode,201);
    expect(calls,4);
  });
  test('quota and authentication errors never activate independent backup', () async {
    for(final status in [401,403,429]) {
      var calls=0;
      final c=MockClient((r) async {calls++;return http.Response('',status);});
      final result=await sendVoiceTokenRequest(c,input(),endpoint,wait:noWait,allowIndependentBackup:true);
      expect(result.statusCode,status);expect(calls,1);
    }
  });
  test('recovers a client transport exception', () async {
    var calls = 0;
    final c = MockClient((r) async {
      if (++calls == 1) throw http.ClientException('test network failure');
      return http.Response('', 201);
    });
    final response = await sendVoiceTokenRequest(c, input(), endpoint, wait: noWait);
    expect(response.statusCode, 201);
    expect(calls, 2);
  });
}
'''
def apply(mobile):
    token = mobile / 'lib/support/bacy10_token_client.dart'
    s = token.read_text()
    old = """    final custom = await BacyProviderSettings.tokenEndpoint();
    if (custom != null) {
      // The user manually selected this endpoint. Send the existing pairing
      // token only to this HTTPS server, never to a third-party API provider.
      final bytes = await request.finalize().toBytes();
      final relay = http.Request(request.method, Uri.parse(custom));
      relay.headers.addAll(request.headers);
      relay.bodyBytes = bytes;
      return _delegate.send(relay);
    }
    return _delegate.send(request);"""
    if s.count(old) != 1:
        raise RuntimeError('Token client source changed; refusing unsafe replacement')
    s = s.replace(old, """    final custom = await BacyProviderSettings.tokenEndpoint();
    final endpoint = custom == null ? request.url : Uri.parse(custom);
    return sendVoiceTokenRequest(_delegate, request, endpoint, allowIndependentBackup: custom == null);""")
    imp = "import 'bacy10_provider_settings.dart';"
    if s.count(imp) != 1:
        raise RuntimeError('Provider import mismatch')
    token.write_text(s.replace(imp, imp+"\nimport 'bacy10_token_recovery.dart';"))
    (mobile/'lib/support/bacy10_token_recovery.dart').write_text(DART)
    (mobile/'test').mkdir(exist_ok=True)
    (mobile/'test/bacy10_token_recovery_test.dart').write_text(TEST)

if __name__ == '__main__':
    apply(Path(sys.argv[1]))
