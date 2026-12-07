import 'package:livekit_client/livekit_client.dart' as sdk;

/// Only the selected voice agent or its server-designated avatar can supply
/// the face. A participant sharing their camera or screen is never a fallback.
sdk.RemoteVideoTrack? bacyAvatarVideo(sdk.Room room) {
  if (room.connectionState != sdk.ConnectionState.connected) return null;
  final agent = room.agentParticipant;
  if (agent == null) return null;
  final publishers = [
    agent,
    ...room.remoteParticipants.values.where(
      (p) =>
          p.kind == sdk.ParticipantKind.AGENT &&
          p.attributes['lk.publish_on_behalf'] == agent.identity,
    ),
  ];
  for (final publisher in publishers) {
    for (final publication in publisher.videoTrackPublications) {
      final track = publication.track;
      if (publication.source == sdk.TrackSource.camera &&
          publication.subscribed &&
          !publication.muted &&
          track != null &&
          !track.muted) {
        return track;
      }
    }
  }
  return null;
}
