// Requires package:jose. Never trust decoded JWT claims without verification.
import 'dart:convert';
import 'dart:io';
import 'package:jose/jose.dart';

class ChatGptOidcValidation {
  static const issuer = 'https://auth.openai.com';

  static Map<String, dynamic> _segment(String value) {
    final decoded = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(value))));
    if (decoded is! Map<String, dynamic>) throw const FormatException('Invalid token.');
    return decoded;
  }

  static Future<String> verify({
    required String token,
    required String clientId,
    required String nonce,
    String? expectedSubject,
  }) async {
    final parts = token.split('.');
    if (parts.length != 3 || parts.any((p) => p.isEmpty)) {
      throw const FormatException('Invalid identity token.');
    }
    final header = _segment(parts[0]);
    final kid = header['kid'];
    if (header['alg'] != 'RS256' || kid is! String || kid.isEmpty) {
      throw StateError('Unsupported identity signature.');
    }
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await http.getUrl(Uri.https('auth.openai.com', '/.well-known/jwks.json'));
      request.followRedirects = false;
      final response = await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) throw StateError('Cannot verify identity keys.');
      final jwks = jsonDecode(await response.transform(utf8.decoder).join()
        .timeout(const Duration(seconds: 20)));
      if (jwks is! Map || jwks['keys'] is! List) {
        throw const FormatException('Invalid identity keys.');
      }
      final matching = (jwks['keys'] as List).whereType<Map<String, dynamic>>()
        .where((key) => key['kid'] == kid && key['kty'] == 'RSA' &&
          (key['use'] == null || key['use'] == 'sig') &&
          (key['alg'] == null || key['alg'] == 'RS256')).toList();
      if (matching.length != 1) throw StateError('No unique trusted signing key.');
      final store = JsonWebKeyStore()..addKey(JsonWebKey.fromJson(matching.single));
      final verified = await JsonWebToken.decodeAndVerify(token, store,
        allowedArguments: const ['RS256']);
      if (verified.isVerified != true) throw StateError('Identity signature invalid.');
      // Parse the identical, now signature-verified compact payload.
      final claims = _segment(parts[1]);
      final aud = claims['aud'];
      final audMatches = aud == clientId || (aud is List &&
        aud.isNotEmpty && aud.every((a) => a is String) && aud.contains(clientId) &&
        (aud.length == 1 || claims['azp'] == clientId));
      final exp = claims['exp'];
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final nbf = claims['nbf'];
      final iat = claims['iat'];
      final subject = claims['sub'];
      if (claims['iss'] != issuer || !audMatches ||
          (claims['azp'] != null && claims['azp'] != clientId) ||
          exp is! num || exp <= now - 30 ||
          (nbf != null && (nbf is! num || nbf > now + 30)) ||
          (iat != null && (iat is! num || iat > now + 30)) ||
          claims['nonce'] != nonce || subject is! String || subject.isEmpty ||
          (expectedSubject != null && expectedSubject != subject)) {
        throw StateError('Identity claims do not match authorization.');
      }
      return subject;
    } finally {
      http.close(force: true);
    }
  }
}
