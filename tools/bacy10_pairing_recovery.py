"""Surface LiveKit token failures through the generated Android controller."""
from pathlib import Path

from bacy10_v49_documents_messages import once

ERROR_DART = """import 'package:livekit_client/livekit_client.dart' as sdk;

enum BacyTokenFailure implements Exception {
  invalidPairingCode,
  tokenMintFailed;

  String get message => switch (this) {
    invalidPairingCode =>
      'Pairing code rejected. In AI providers, enter the current private pairing code for your LiveKit connection, save, and reconnect.',
    tokenMintFailed =>
      'The voice token endpoint could not issue a session. Check the LiveKit connection settings and try again.',
  };
}

/// Keep endpoint response bodies and URLs out of LiveKit's session logs.
sdk.CustomTokenSource bacyTokenSource(sdk.TokenSourceConfigurable source) =>
    sdk.CustomTokenSource((options) async {
      try {
        return await source.fetch(options);
      } on sdk.TokenSourceHttpException catch (error) {
        throw error.statusCode == 401
            ? BacyTokenFailure.invalidPairingCode
            : BacyTokenFailure.tokenMintFailed;
      } on FormatException {
        throw BacyTokenFailure.tokenMintFailed;
      } on TypeError {
        throw BacyTokenFailure.tokenMintFailed;
      }
    });

Future<void> startBacySession(sdk.Session session) async {
  await session.start();
  // LiveKit reports join failures through Session.error and resolves start().
  final error = session.error;
  if (error?.kind == sdk.SessionErrorKind.connection) {
    throw error!.cause;
  }
}
"""

TEST_DART = """import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:livekit_client/livekit_client.dart' as sdk;

import '../lib/support/bacy10_session_start.dart';

void main() {
  for (final (status, body, failure) in [
    (401, '{"error":"Invalid pairing code"}', BacyTokenFailure.invalidPairingCode),
    (403, '<html>Access denied</html>', BacyTokenFailure.tokenMintFailed),
    (503, '{"error":"Token server awaiting secure configuration"}', BacyTokenFailure.tokenMintFailed),
    (201, 'invalid json', BacyTokenFailure.tokenMintFailed),
  ]) {
    test('token response $status reaches the Android connection handler', () async {
      final endpoint = sdk.EndpointTokenSource(
        url: Uri.https('example.test', '/token'),
        client: MockClient((request) async => http.Response(body, status)),
      );
      final room = sdk.Room();
      final session = sdk.Session.fromConfigurableTokenSource(
        bacyTokenSource(endpoint),
        options: sdk.SessionOptions(room: room, preConnectAudio: false),
      );
      addTearDown(() async {
        await session.dispose();
        await room.dispose();
      });

      await expectLater(startBacySession(session), throwsA(same(failure)));
      expect(session.connectionState, sdk.ConnectionState.disconnected);
    });
  }
}
"""


def apply(root: Path) -> None:
    mobile = root / "mobile"
    (mobile / "lib/support/bacy10_session_start.dart").write_text(ERROR_DART, encoding="utf-8")
    (mobile / "test/bacy10_session_start_test.dart").write_text(TEST_DART, encoding="utf-8")

    ctrl = mobile / "lib/controllers/app_ctrl.dart"
    source = ctrl.read_text(encoding="utf-8")
    source = once(source, "import '../support/bacy10_token_client.dart';",
                  "import '../support/bacy10_token_client.dart';\n"
                  "import '../support/bacy10_session_start.dart';")
    source = once(source, "      tokenSource,", "      bacyTokenSource(tokenSource),")
    source = once(source, "      await session.start();", "      await startBacySession(session);")
    source = once(source, "No LiveKit session was established. Check that the agent is deployed.",
                  "No LiveKit session was established. Check your connection and try again.")
    source = once(source, """    } catch (error, stackTrace) {
      _logger.severe('Connection error: $error', error, stackTrace);
      final reason = error.toString().toLowerCase();
      if (reason.contains('ice') || reason.contains('mediaconnectexception') ||
          reason.contains('peerconnection')) {""", """    } catch (error) {
      _logger.warning('Voice connection failed (${error.runtimeType}).');
      final reason = error.toString().toLowerCase();
      if (error is BacyTokenFailure) {
        connectionError = error.message;
      } else if (error is sdk.MediaConnectException || reason.contains('peerconnection')) {""")
    source = once(source, """      } else if (reason.contains('invalid pairing code') || reason.contains('401')) {
        connectionError = 'Pairing code rejected. Open AI providers, LiveKit connection, enter your current private pairing code, save, then reconnect.';
      } else if (reason.contains('403') || reason.contains('unauthorized') ||""",
                  """      } else if ((error is sdk.ConnectException &&
          (error.statusCode == 401 || error.statusCode == 403)) ||
          reason.contains('unauthorized') ||""")
    ctrl.write_text(source, encoding="utf-8")

    banner = mobile / "lib/widgets/session_error_banner.dart"
    source = banner.read_text(encoding="utf-8")
    source = once(source, "        final sessionError = session.error;", """        // The connection controller presents an actionable, sanitized message.
        final sessionError = session.error;
        if (sessionError?.kind == sdk.SessionErrorKind.connection) {
          return const SizedBox.shrink();
        }""")
    banner.write_text(source, encoding="utf-8")
