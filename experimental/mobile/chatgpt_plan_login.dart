// Experimental Android/desktop login coordinator. No hosted callback,
// no API key, no LiveKit, and no browser session scraping.
// Host app supplies system-browser launch, SHA-256, verified OIDC identity
// checks, and secure credential storage before this can be used.
import 'dart:async';
import 'dart:io';
import 'chatgpt_plan_oauth.dart';
import 'chatgpt_plan_client.dart';

class ChatGptPlanLogin {
  bool _busy = false;

  Future<Map<String, dynamic>> signIn({
    required String stableHostId,
    required Future<void> Function(Uri) openSystemBrowser,
    required List<int> Function(List<int>) sha256,
    required Future<void> Function(String, String, String) validateIdentity,
    required Future<void> Function(Map<String, dynamic>) persistSecurely,
    String? savedClientId,
  }) async {
    if (_busy) throw StateError('Sign-in already in progress.');
    _busy = true;
    HttpServer? server;
    StreamSubscription<HttpRequest>? subscription;
    try {
      final listener = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server = listener;
      final redirect = Uri.parse('http://127.0.0.1:${listener.port}/auth/callback');
      final attempt = ChatGptOAuthAttempt(
        hostId: stableHostId, redirectUri: redirect, savedClientId: savedClientId,
      );
      final callback = Completer<Uri>();
      subscription = listener.listen((request) async {
        final response = request.response;
        response.headers.contentType = ContentType.text;
        response.headers.set('Cache-Control', 'no-store');
        response.headers.set('Referrer-Policy', 'no-referrer');
        final uri = request.uri;
        if (request.method != 'GET' || uri.path != redirect.path ||
            request.headers.host != '127.0.0.1:${listener.port}' ||
            uri.queryParametersAll.values.any((v) => v.length != 1) ||
            uri.queryParameters['state'] != attempt.state || callback.isCompleted) {
          response.statusCode = 400;
          response.write('Invalid callback.');
          await response.close();
          return;
        }
        final returned = redirect.replace(query: uri.query);
        callback.complete(returned);
        response.write('Return to BACY 10 to complete sign-in.');
        await response.close();
      }, onError: (Object error, StackTrace stack) {
        if (!callback.isCompleted) callback.completeError(StateError('Local callback failed.'));
      }, onDone: () {
        if (!callback.isCompleted) callback.completeError(StateError('Local callback closed.'));
      });
      // Attach an error handler immediately while the browser opens.
      final pending = callback.future.timeout(const Duration(minutes: 5));
      unawaited(pending.then<void>((_) {}, onError: (Object _, StackTrace __) {}));
      await openSystemBrowser(attempt.authorizationUri(sha256));
      final returned = await pending;
      final credentials = await attempt.exchange(
        callback: returned, validateIdentity: validateIdentity,
      );
      await persistSecurely(credentials);
      return credentials;
    } finally {
      try {
        await subscription?.cancel();
        await server?.close(force: true);
      } finally {
        _busy = false;
      }
    }
  }

  // Call only after authorization and identity validation. The selected
  // model must come from the account's live catalog, not a guessed slug.
  Future<String> firstResponse({
    required Map<String, dynamic> validatedCredentials,
    required String selectedModel,
    void Function(String)? onDelta,
  }) async {
    final client = ChatGptPlanClient(
      accessToken: validatedCredentials['access_token'] as String,
      grantedScopes: (validatedCredentials['scope'] as String)
          .split(RegExp(r'\s+')).toSet(),
    );
    final catalog = await client.models();
    if (!catalog.any((model) => model['slug'] == selectedModel)) {
      throw StateError('Select an available model from your ChatGPT account.');
    }
    final result = await client.respond(
      model: selectedModel,
      history: const [{'role': 'user', 'content': 'Say hello in one short sentence.'}],
      instructions: 'You are BACY 10, a personal assistant. Speak naturally and concisely.',
      onDelta: onDelta,
    );
    if (result.trim().isEmpty) throw StateError('No text returned by the model.');
    return result;
  }
}
