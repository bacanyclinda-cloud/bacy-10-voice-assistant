// Experimental: host app must supply secure storage, browser launch,
// loopback listener, SHA-256, and cryptographic OIDC validation.
// Never log or forward these credentials to BACY's cloud backend.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

class ChatGptOAuthAttempt {
  static const resource = 'https://api.openai.com/v1';
  static const scopes =
      'openid profile email offline_access resource.invoke chatgpt.tokens.use.direct';
  final String hostId;
  final String? savedClientId;
  final Uri redirectUri;
  final String state;
  final String nonce;
  final String verifier;
  bool _used = false;

  static String _random() {
    final rng = Random.secure();
    return base64UrlEncode(List<int>.generate(32, (_) => rng.nextInt(256)))
        .replaceAll('=', '');
  }

  ChatGptOAuthAttempt({
    required this.hostId,
    required this.redirectUri,
    this.savedClientId,
  })  : state = _random(),
        nonce = _random(),
        verifier = _random() {
    if (!RegExp(r'^urn:uuid:[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-4[0-9a-fA-F]{3}-[89aAbB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$').hasMatch(hostId) ||
        redirectUri.scheme != 'http' ||
        redirectUri.host != '127.0.0.1' ||
        !redirectUri.hasPort ||
        redirectUri.port == 0 ||
        redirectUri.path != '/auth/callback' ||
        redirectUri.hasQuery || redirectUri.hasFragment ||
        redirectUri.userInfo.isNotEmpty ||
        (savedClientId != null && (savedClientId!.isEmpty || savedClientId == 'dynamic_agent_client'))) {
      throw ArgumentError('Invalid OAuth host or callback configuration.');
    }
  }

  // sha256 must return the real 32-byte SHA-256 digest, e.g. package:crypto.
  Uri authorizationUri(List<int> Function(List<int>) sha256) {
    final digest = sha256(ascii.encode(verifier));
    if (digest.length != 32) throw ArgumentError('Invalid SHA-256 digest.');
    return Uri.https('auth.openai.com', '/api/accounts/authorize', {
      'client_id': savedClientId ?? 'dynamic_agent_client',
      if (savedClientId == null) 'agent_name_hint': 'BACY 10',
      'ext_agent_host_id': hostId,
      'redirect_uri': redirectUri.toString(),
      'response_type': 'code',
      'resource': resource,
      'scope': scopes,
      'state': state,
      'nonce': nonce,
      'code_challenge_method': 'S256',
      'code_challenge': base64UrlEncode(digest).replaceAll('=', ''),
    });
  }

  // validateIdentity MUST verify JWKS signature, issuer, audience, expiry,
  // nonce and returning subject before returning successfully.
  // Persist only after validation; never persist a partial token exchange.
  Future<Map<String, dynamic>> exchange({
    required Uri callback,
    required Future<void> Function(String idToken, String clientId, String nonce) validateIdentity,
  }) async {
    if (_used) throw StateError('Authorization attempt already used.');
    if (callback.scheme != redirectUri.scheme ||
        callback.host != redirectUri.host ||
        callback.port != redirectUri.port ||
        callback.path != redirectUri.path ||
        callback.userInfo.isNotEmpty || callback.hasFragment ||
        callback.queryParametersAll.values.any((values) => values.length != 1) ||
        callback.queryParameters['state'] != state) {
      throw StateError('Invalid authorization callback.');
    }
    _used = true;
    final params = callback.queryParameters;
    if (params.containsKey('error')) throw StateError('Authorization declined or failed.');
    final code = params['code'];
    final clientId = params['client_id'] ?? savedClientId;
    if (code == null || code.isEmpty || clientId == null || clientId.isEmpty ||
        clientId == 'dynamic_agent_client' ||
        (savedClientId != null && savedClientId != clientId)) {
      throw StateError('Incomplete or mismatched authorization.');
    }
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await http.postUrl(Uri.https('auth.openai.com', '/api/accounts/oauth/token'));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/x-www-form-urlencoded');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.write(Uri(queryParameters: {
        'grant_type': 'authorization_code',
        'client_id': clientId,
        'code': code,
        'code_verifier': verifier,
        'redirect_uri': redirectUri.toString(),
        'resource': resource,
      }).query);
      final response = await request.close().timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw StateError('Token exchange returned HTTP ${response.statusCode}.');
      }
      final body = jsonDecode(await response.transform(utf8.decoder).join()
          .timeout(const Duration(seconds: 30)));
      if (body is! Map<String, dynamic> ||
          body['id_token'] is! String ||
          (body['id_token'] as String).isEmpty) {
        throw const FormatException('Invalid token response.');
      }
      await validateIdentity(body['id_token'] as String, clientId, nonce);
      final granted = (body['scope'] is String ? body['scope'] as String : '')
          .split(RegExp(r'\s+')).toSet();
      if (!granted.containsAll({'resource.invoke', 'chatgpt.tokens.use.direct'}) ||
          body['access_token'] is! String ||
          (body['access_token'] as String).isEmpty ||
          (body['token_type'] is! String) ||
          (body['token_type'] as String).toLowerCase() != 'bearer') {
        throw StateError('ChatGPT plan permission not granted.');
      }
      return {...body, 'client_id': clientId, 'ext_agent_host_id': hostId};
    } finally {
      http.close(force: true);
    }
  }
}
