import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:livekit_client/livekit_client.dart' as sdk;

import '../lib/support/bacy_agent_video.dart';

class _Track extends Fake implements sdk.RemoteVideoTrack {
  @override
  bool muted = false;
}

class _Publication extends Fake
    implements sdk.RemoteTrackPublication<sdk.RemoteVideoTrack> {
  @override
  final _Track track = _Track();
  @override
  bool muted = false;
  @override
  bool subscribed = true;
  @override
  sdk.TrackSource source = sdk.TrackSource.camera;
}

class _Participant extends Fake implements sdk.RemoteParticipant {
  _Participant(this.identity, this.kind, {String? onBehalf})
    : attributes = UnmodifiableMapView({
        if (onBehalf != null) 'lk.publish_on_behalf': onBehalf,
      });
  @override
  final String identity;
  @override
  final sdk.ParticipantKind kind;
  @override
  final UnmodifiableMapView<String, String> attributes;
  @override
  final List<_Publication> videoTrackPublications = [];
}

class _Room extends Fake implements sdk.Room {
  @override
  sdk.ConnectionState connectionState = sdk.ConnectionState.connected;
  final members = <String, sdk.RemoteParticipant>{};
  @override
  UnmodifiableMapView<String, sdk.RemoteParticipant> get remoteParticipants =>
      UnmodifiableMapView(members);
}

void main() {
  test(
    'the voice agent camera and its delegated avatar follow the session lifecycle',
    () {
      final room = _Room();
      final agent = _Participant('bacy', sdk.ParticipantKind.AGENT);
      final worker = _Participant(
        'renderer',
        sdk.ParticipantKind.AGENT,
        onBehalf: 'bacy',
      );
      final other = _Participant(
        'guest',
        sdk.ParticipantKind.STANDARD,
        onBehalf: 'bacy',
      );
      room.members.addAll({
        for (final p in [other, worker, agent]) p.identity: p,
      });
      final camera = _Publication(), avatar = _Publication();
      other.videoTrackPublications.add(_Publication());
      expect(bacyAvatarVideo(room), isNull);
      worker.videoTrackPublications.add(avatar);
      expect(bacyAvatarVideo(room), same(avatar.track));
      agent.videoTrackPublications.add(camera);
      expect(bacyAvatarVideo(room), same(camera.track));
      camera.source = sdk.TrackSource.screenShareVideo;
      expect(bacyAvatarVideo(room), same(avatar.track));
      avatar.muted = true;
      expect(bacyAvatarVideo(room), isNull);
      avatar.muted = false;
      avatar.subscribed = false;
      expect(bacyAvatarVideo(room), isNull);
      avatar.subscribed = true;
      room.connectionState = sdk.ConnectionState.reconnecting;
      expect(bacyAvatarVideo(room), isNull);
      room.connectionState = sdk.ConnectionState.connected;
      expect(bacyAvatarVideo(room), same(avatar.track));
      room.members.remove(agent.identity);
      expect(bacyAvatarVideo(room), isNull);
    },
  );
}
