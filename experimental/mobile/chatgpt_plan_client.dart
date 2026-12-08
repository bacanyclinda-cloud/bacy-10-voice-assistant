// Experimental, not wired into the production APK.
// The caller MUST supply a locally stored, validated OAuth access token
// with chatgpt.tokens.use.direct granted. Never forward it to a backend.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

class ChatGptPlanHttpException extends StateError {
  final int statusCode;
  ChatGptPlanHttpException(this.statusCode)
      : super('ChatGPT plan request returned HTTP $statusCode.');
}

/// Consume Responses SSE and keep provider failures separate from empty text.
/// Never expose provider payloads in errors or logs.
Future<String> readChatGptText(Stream<String> lines,
    {void Function(String)? onDelta}) async {
  final data = <String>[];
  final output = <String, StringBuffer>{};
  await for (final line in lines) {
    if (line.startsWith('data:')) {
      data.add(line.substring(5).replaceFirst(RegExp(r'^ '), ''));
      continue;
    }
    if (line.isNotEmpty || data.isEmpty) continue;
    final payload = data.join('\n');
    data.clear();
    if (payload == '[DONE]') break;
    final event = jsonDecode(payload);
    if (event is! Map) throw const FormatException('Invalid response event.');
    final type = event['type'];
    if (type == 'response.output_text.delta' ||
        type == 'response.refusal.delta') {
      final delta = event['delta'];
      if (delta is! String || delta.isEmpty) continue;
      final key = "${event['output_index']}:${event['content_index']}";
      (output[key] ??= StringBuffer()).write(delta);
      onDelta?.call(delta);
    } else if (type == 'response.completed') {
      final response = event['response'];
      final items = response is Map ? response['output'] : null;
      final finalParts = <String>[];
      if (items is List) {
        for (final item in items.whereType<Map>()) {
          final parts = item['content'];
          if (item['type'] != 'message' || parts is! List) continue;
          for (final part in parts.whereType<Map>()) {
            final value = switch (part['type']) {
              'output_text' => part['text'],
              'refusal' => part['refusal'],
              _ => null,
            };
            if (value is String && value.trim().isNotEmpty) {
              finalParts.add(value);
            }
          }
        }
      }
      final answer = finalParts.isEmpty
          ? output.values.map((part) => part.toString()).join('\n')
          : finalParts.join('\n');
      if (answer.trim().isEmpty) {
        throw const FormatException('ChatGPT returned no displayable reply.');
      }
      return answer;
    } else if (const ['response.failed', 'response.incomplete', 'error'].contains(type)) {
      throw StateError('ChatGPT response did not complete.');
    }
  }
  throw StateError('ChatGPT stream ended before completion.');
}

class ChatGptPlanClient {
  static const _scope = 'chatgpt.tokens.use.direct';
  final String _accessToken;
  ChatGptPlanClient({required String accessToken, required Set<String> grantedScopes})
      : _accessToken = accessToken {
    if (accessToken.trim().isEmpty || !grantedScopes.contains(_scope)) {
      throw StateError('ChatGPT plan authorization is required.');
    }
  }

  Future<HttpClientResponse> _request(HttpClient client, String method,
      String path, {Map<String, Object>? body}) async {
    final request = await client.openUrl(
      method, Uri.https('api.openai.com', path),
    ).timeout(const Duration(seconds: 20));
    request.followRedirects = false;
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_accessToken');
    request.headers.set(HttpHeaders.acceptHeader,
        body == null ? 'application/json' : 'text/event-stream');
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close().timeout(const Duration(seconds: 60));
    if (response.statusCode != 200) {
      // Do not log response bodies or authorization material.
      throw ChatGptPlanHttpException(response.statusCode);
    }
    return response;
  }

  HttpClient _client() => HttpClient()..connectionTimeout = const Duration(seconds: 15);

  Future<List<Map<String, String>>> models() async {
    final client = _client();
    try {
      final response = await _request(client, 'GET', '/v1/models');
      final raw = jsonDecode(await response.transform(utf8.decoder)
          .join().timeout(const Duration(seconds: 30)));
      if (raw is! Map || raw['models'] is! List) {
        throw const FormatException('Invalid ChatGPT model catalog.');
      }
      return (raw['models'] as List).whereType<Map>().where((model) =>
          model['visibility'] == 'list' && model['slug'] is String &&
          model['display_name'] is String).map((model) => <String, String>{
        'slug': model['slug'] as String,
        'display_name': model['display_name'] as String,
      }).toList(growable: false);
    } finally {
      client.close(force: true);
    }
  }

  // The caller renders deltas provisionally; commit to conversation history
  // only if this future succeeds. No retries or implicit paid fallback.
  Future<String> respond({
    required String model,
    required List<Map<String, String>> history,
    required String instructions,
    List<Map<String,String>> attachments=const [],
    void Function(String)? onDelta,
  }) async {
    if (model.trim().isEmpty || history.isEmpty ||
        history.any((item) => !const ['user', 'assistant'].contains(item['role']) ||
            (item['content'] ?? '').trim().isEmpty)) {
      throw ArgumentError('A model and valid local conversation history are required.');
    }
    final client = _client();
    try {
      final response = await _request(client, 'POST', '/v1/responses', body: {
        'model': model,
        'instructions': instructions,
        'input': [for(var i=0;i<history.length;i++)
          if(i==history.length-1&&attachments.isNotEmpty)
            {'role':'user','content':[
              {'type':'input_text','text':history[i]['content']!},...attachments
            ]}
          else {'role':history[i]['role']!,'content':history[i]['content']!}
        ],
        'store': false,
        'stream': true,
      });
      return await readChatGptText(response.transform(utf8.decoder)
          .transform(const LineSplitter()).timeout(const Duration(seconds: 35)),
          onDelta: onDelta);
    } finally {
      client.close(force: true);
    }
  }
}
