import 'package:flutter/material.dart';
import 'package:livekit_components/livekit_components.dart' as components;
import 'package:provider/provider.dart';

import '../controllers/app_ctrl.dart';

/// Only presentation: all call controls still operate the original LiveKit session.
class ControlBar extends StatelessWidget {
  const ControlBar({super.key});

  @override
  Widget build(BuildContext context) => components.MediaDeviceContextBuilder(
    builder: (context, _, media) {
      final app = context.watch<AppCtrl>();
      final colors = Theme.of(context).colorScheme;
      final mic = media.microphoneOpened;
      return Center(
        child: Material(
          color: colors.surfaceContainer,
          borderRadius: BorderRadius.circular(28),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                IconButton.filledTonal(
                  tooltip: mic ? 'Mute microphone' : 'Unmute microphone',
                  onPressed: () {
                    if (mic) {
                      media.disableMicrophone();
                    } else {
                      media.enableMicrophone();
                    }
                  },
                  icon: Icon(
                    mic ? Icons.mic_none_rounded : Icons.mic_off_outlined,
                  ),
                ),
                if (media.canSwitchSpeakerphone)
                  IconButton(
                    tooltip: media.isSpeakerOn == true
                        ? 'Use default audio'
                        : 'Use speaker',
                    onPressed: () =>
                        media.setSpeakerphoneOn(media.isSpeakerOn != true),
                    icon: Icon(
                      media.isSpeakerOn == true
                          ? Icons.volume_up_rounded
                          : Icons.hearing_outlined,
                    ),
                  ),
                IconButton(
                  tooltip:
                      app.agentScreenState == AgentScreenState.transcription
                      ? 'Show voice'
                      : 'Show transcript',
                  onPressed: app.toggleAgentScreenMode,
                  icon: const Icon(Icons.notes_rounded),
                ),
                PopupMenuButton<int>(
                  tooltip: 'More call controls',
                  onSelected: (value) {
                    if (value == 0) {
                      app.toggleUserCamera(media);
                    } else {
                      app.toggleScreenShare();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 0,
                      child: Text(
                        media.cameraOpened
                            ? 'Turn off camera'
                            : 'Turn on camera',
                      ),
                    ),
                    PopupMenuItem(
                      value: 1,
                      child: Text(
                        app.isScreenshareEnabled
                            ? 'Stop sharing screen'
                            : 'Share screen',
                      ),
                    ),
                  ],
                ),
                IconButton.filled(
                  tooltip: 'End voice call',
                  style: IconButton.styleFrom(
                    backgroundColor: colors.errorContainer,
                    foregroundColor: colors.onErrorContainer,
                  ),
                  onPressed: () => app.disconnect(),
                  icon: const Icon(Icons.call_end_rounded),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
