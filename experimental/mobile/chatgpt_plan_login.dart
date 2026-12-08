// Experimental Android/desktop login coordinator. No hosted callback,
// no API key, no LiveKit, and no browser session scraping.
// Host app supplies system-browser launch, SHA-256, verified OIDC identity
// checks, and secure credential storage before this can be used.
import 'dart:async';
import 'dart:io';
import 'chatgpt_plan_oauth.dart';
import 'chatgpt_plan_client.dart';

class ChatGptPlanLogin {
  static bool _busy = false;

  // Dart parses Host into hostname and port separately. Validate the full
  // authority through the raw header, not the hostname getter alone.
  static bool validCallback(HttpRequest request, Uri redirect, String state) {
    final uri=request.uri;
    final authority=request.headers[HttpHeaders.hostHeader];
    return request.connectionInfo?.remoteAddress.isLoopback==true &&
      request.method=='GET' && uri.path==redirect.path &&
      authority!=null && authority.length==1 && authority.single=='127.0.0.1:'+redirect.port.toString() &&
      !uri.hasFragment && uri.queryParametersAll.values.every((v)=>v.length==1) &&
      uri.queryParameters['state']==state &&
      ((uri.queryParameters['code']?.isNotEmpty==true && !uri.queryParameters.containsKey('error')) ||
       (uri.queryParameters['error']?.isNotEmpty==true && !uri.queryParameters.containsKey('code')));
  }

  Future<Map<String, dynamic>> signIn({
    required String stableHostId,
    required Future<void> Function(Uri) openSystemBrowser,
    required List<int> Function(List<int>) sha256,
    required Future<void> Function(String, String, String) validateIdentity,
    required Future<void> Function(Map<String, dynamic>) persistSecurely,
    String? savedClientId,
    void Function(String)? onStage,
  }) async {
    if (_busy) throw StateError('Sign-in already in progress.');
    _busy = true;
    HttpServer? server;
    Future<void>? delivery;
    StreamSubscription<HttpRequest>? subscription;
    try {
      final listener = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server = listener;
      final redirect = Uri.parse('http://127.0.0.1:${listener.port}/auth/callback');
      final attempt = ChatGptOAuthAttempt(
        hostId: stableHostId, redirectUri: redirect, savedClientId: savedClientId,
      );
      final callback = Completer<Uri>();
      bool received=false;
      subscription = listener.listen((request) async {
        final response = request.response;
        response.headers.contentType = ContentType.text;
        response.headers.set('Cache-Control', 'no-store');
        response.headers.set('Referrer-Policy', 'no-referrer');
        final uri = request.uri;
        if (received || !validCallback(request, redirect, attempt.state)) {
          response.statusCode = 400;
          response.write('This sign-in request is invalid or expired. Return to BACY and start a new sign-in.');
          await response.close();
          return;
        }
        received=true;
        final returned = redirect.replace(query: uri.query);
        response.headers.contentType=ContentType.html;
        response.headers.set('Content-Security-Policy',"default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'");
        const orbit = bool.fromEnvironment('BACY_ORBIT_PREVIEW');
        // This link only foregrounds the app. The OAuth code stays on loopback
        // and is never included in a custom-scheme link.
        const back = 'intent://return#Intent;scheme=bacyorbit;package=za.co.bacy10.personalassistant.orbit;end';
        final declined=uri.queryParameters.containsKey('error');
        response.write('<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>BACY</title>'
          '<style>body{font:16px system-ui;background:#101622;color:#eef3ff;margin:0;padding:48px 24px}main{max-width:420px;margin:12vh auto}p{line-height:1.6}a{display:inline-block;padding:12px 16px;color:#101622;background:#bed3ff;border-radius:8px}</style>'
          '<main><h1>Return to BACY</h1><p>${declined ? 'Sign-in was not approved.' : 'BACY received the browser response. Check the app to see whether sign-in finished.'}</p>'
          '${orbit ? '<a href="$back">Open BACY Orbit</a>' : ''}</main></html>');
        // A slow or closed browser response must not delay the exchange.
        delivery=response.close().then<void>((_){}).timeout(const Duration(seconds:3))
          .catchError((Object _) { /* Browser may close its tab. */ });
        if (!callback.isCompleted) callback.complete(returned);
      }, onError: (Object error, StackTrace stack) {
        if (!callback.isCompleted) callback.completeError(StateError('Local callback failed.'));
      }, onDone: () {
        if (!callback.isCompleted) callback.completeError(StateError('Local callback closed.'));
      });
      // Attach an error handler immediately while the browser opens.
      final pending = callback.future.timeout(const Duration(minutes: 5));
      unawaited(pending.then<void>((_) {}, onError: (Object _, StackTrace __) {}));
      onStage?.call('Waiting for you to approve in Chrome…');
      await openSystemBrowser(attempt.authorizationUri(sha256));
      final returned = await pending;
      onStage?.call('Browser returned. Checking ChatGPT approval…');
      final credentials = await attempt.exchange(
        callback: returned, validateIdentity: validateIdentity,
      );
      onStage?.call('Saving this account securely…');
      await persistSecurely(credentials);
      return credentials;
    } finally {
      try {
        await delivery;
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
