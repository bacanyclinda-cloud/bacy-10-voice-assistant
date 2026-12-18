# BACY Voice 4.4

Install BACY Voice 4.4 alongside your current app, enter your pairing code, and select **Settings → Accessibility → Installed apps → BACY Voice 4.4** on the phone. Turn off the old BACY wake listener and use only the new BACY accessibility service while testing. Start a new voice call from 4.4. The test package has a separate app ID because the CI signature changes. Existing settings and timers stay with the old app. To stop phone controls, disable this accessibility service.

The service can read visible controls, perform gestures, and type into focused fields. Spoken commands go through cloud voice processing. Keep login codes and passwords out of voice sessions.

## Try these commands
- Say “Share my screen” or tap the share arrow and approve Android capture. “Can you see my screen?” checks recent frames. “Stop sharing” ends capture.
- “Show numbers”, “Point to Search”, “Tap number 3”, “Scroll down on number 4” and “Hide numbers” use visible Android controls. Numbers expire after 25 seconds. Refresh after a screen change.
- “Tap Search”, then “Type red shoes”, “Delete the last word”, “Select all” or “Replace with blue shoes”. Edits never submit automatically.

- “Scroll down” reveals the next part of the page. “Scroll up” returns towards the top.
- “Swipe up” moves a finger upwards. In a vertical list this usually reveals the next items, just like “scroll down”.
- “Swipe left” and “swipe right” move a finger across the screen. Carousels choose which item appears next.
- “Tap Search” or “click Settings” uses the visible label. If two labels match, say “Tap the second Search”. Count from the top, then left to right.
- “Type morning tea” inserts dictation at the cursor in a focused editable field.
- For short follow-ups, keep the app you want to control in the foreground. For a hosted browser session, name the hosted browser explicitly.

For scrolling, 4.3 first requests a native scroll and falls back to a finger gesture if Android declines it. For a swipe, it sends a finger gesture directly. Android can deliver a gesture without moving the page, especially at the end of a list. App-specific gestures, custom drawings, protected screens, or controls without accessibility labels can still need manual input. Direct touch gestures require Android 7 or later.

## Older builds

Voice Controls 4.2 is an older, separately installed test build. Keep the older app and its data. Pair **BACY Voice Controls** with your existing code. Under Android Settings → Accessibility → Installed apps, enable **BACY Voice Controls**. Run one wake listener at a time. Start a new session and try “Open Chrome”, “Scroll down”, “Scroll right”, “Tap Search”, and “Type Cape Town events”. Use the exact label shown on screen. To disable the feature turn off the accessibility service.

In 4.2, scrolling depends on the app exposing a scroll action in that direction. Dictation enters words at the cursor or replaces selected text in an editable field. It does not press Send. Use one instruction at a time. Keep passwords, confidential data and login codes out of cloud voice sessions. These controls use the connected BACY session. They do not supply the full numbered overlay of [Google Voice Access](https://support.google.com/accessibility/android/answer/6151854?hl=en).

### Set up only what you use

1. Keep V4 Plus installed. The new app uses a separate package and a test signature. Pair it with your existing code. The old app's private local files do not migrate automatically.
2. For flashlight and photos, allow Camera. For calls, check the exact recipient at the confirmation dialog. Phone, Contacts and SMS access are requested separately. Message submission is not proof of delivery.
3. For brightness and rotation, allow Modify system settings. For Do Not Disturb, allow notification policy access. For timers and alarms, allow both notifications and Alarms and reminders. For notification review or precise media seeking, enable notification access only if needed.
4. For visible app controls, enable the BACY accessibility service. If Android marks a sideloaded service restricted, review the app and your device's security requirements before granting anything.
5. To view health data on the phone, use Android 14 or newer with a Health Connect data source. The app doesn't pair with a watch by itself. For connected devices, configure the relevant home or fitness app before asking BACY to open it.

Start with “Check my battery and tell me my media volume.” Then try “Set a timer called Tea for five minutes” and “How much time is left on Tea?” Allow the requested access and repeat a command if Android showed a permission prompt. Keep the app in the foreground for prompts and camera controls.

**Access is optional.** Grant only the access you want to use. Accessibility can read visible screen content and tap controls. Notification access can see messages. Health readings and notification previews are shown locally. Avoid screen sharing while viewing private data. Revoking a permission disables dependent features.

BACY timers and alarms use exact-alarm access and Android notifications. Check notification sound, Do Not Disturb and battery settings, and test a short timer before relying on it. Keep important alarms in your regular Clock until you have tested delivery on your phone. A call or audio routing can affect audible alerts.

## Individual controls

The table describes software paths, not physical device verification. Existing features come from the original Android sources. New features use the added native handlers. Settings and Confirm require user interaction. Handoff needs another app or service and may open a screen without finishing the task. Assisted actions use the voice model and available phone tools.

| Control | Support | Requirement or behaviour |
| --- | --- | --- |
| Turn flashlight on | Existing | Camera permission and a flash |
| Turn flashlight off | Existing | Camera permission |
| Turn Wi-Fi on | Settings | Use Wi-Fi switch |
| Turn Wi-Fi off | Settings | Can disconnect the voice session |
| Turn Bluetooth on | Settings | Use Bluetooth switch |
| Turn Bluetooth off | Settings | Can disconnect headsets |
| Turn airplane mode on | Settings | Disconnects mobile voice data |
| Turn airplane mode off | Settings | Use system switch |
| Turn Battery Saver on | Settings | Battery Saver page |
| Turn Battery Saver off | Settings | Battery Saver page |
| Turn Do Not Disturb on | New | Notification policy access. Requests priority mode |
| Turn Do Not Disturb off | New | Other Android modes can remain enabled |
| Turn NFC on | Settings | Requires NFC hardware |
| Turn NFC off | Settings | Requires NFC hardware |
| Check volume levels | New | Returns media, notifications, ring and alarm levels |
| Turn overall volume up | New | Adjusts Android's active stream |
| Turn overall volume down | New | Adjusts Android's active stream |
| Mute volume | New | Active or specified stream |
| Unmute volume | New | Active or specified stream |
| Set media volume by level | New | Android stream index |
| Set media volume by percentage | Existing | Rounded to an available level |
| Set notification volume by level | New | Some phones link it to ring volume |
| Set notification volume by percentage | New | Some phones link it to ring volume |
| Set ring volume by level | New | Crossing silent mode may require notification policy access |
| Set ring volume by percentage | New | Crossing silent mode may require notification policy access |
| Set alarm volume by level | New | Android may impose a minimum |
| Set alarm volume by percentage | New | Android may impose a minimum |
| Check brightness | New | System brightness setting and adaptive mode |
| Increase brightness | New | Modify system settings access. Changes to manual |
| Decrease brightness | New | Modify system settings access. Changes to manual |
| Set brightness percentage | New | Modify system settings access. Changes to manual |
| Enable adaptive brightness | New | Modify system settings access |
| Disable adaptive brightness | New | Modify system settings access |
| Enable dark theme | Settings | Display |
| Disable dark theme | Settings | Display |
| Enable Night Light or Eye Comfort Shield | Settings | Night Display or Display on supported phones |
| Disable Night Light or Eye Comfort Shield | Settings | Night Display or Display on supported phones |
| Enable auto-rotate | New | Modify system settings access |
| Disable auto-rotate | New | Modify system settings access |
| Open Wi-Fi settings | Existing | System activity |
| Open Bluetooth settings | Existing | System activity |
| Open Display settings | Existing | System activity |
| Open Battery settings | Existing | Battery Saver page |
| Open Sound settings | Existing | System activity |
| Open Storage settings | New | Internal storage settings |
| Open Location settings | Existing | System activity |
| Open Accessibility settings | Existing | System activity |
| Check battery percentage | New | System battery reading |
| Check charging status | New | Charging, full or unplugged |
| Check Ring, Vibrate or Silent | New | Ringer mode |
| Check mobile data by app | New | Usage access. Local monthly usage by UID, names when available |
| Power off phone | Confirm | Accessibility opens power menu. Choose Power off |
| Restart phone | Confirm | Accessibility opens power menu. Choose Restart |
| Lock screen | New | Accessibility, Android 9+ |
| Take photo | New | Visible camera saves to gallery |
| Take selfie | New | Visible front camera |
| Take photo after three seconds | New | Visible countdown, up to 60 seconds |
| Take photo after ten seconds | New | Keep camera visible |
| Record video | Confirm | Start and stop in camera app |
| Take screenshot | New | Accessibility, Android 9+. Secure screens can block capture |
| Set alarm for time | New | BACY clock or system Clock handoff |
| Set alarm after duration | New | BACY clock |
| Set named alarm | New | Use a unique label |
| Set recurring alarm | New | Local weekdays |
| List upcoming alarms | New | BACY list. Open Clock for other apps |
| Change alarm time | New | BACY alarms |
| Rename alarm | New | BACY alarms |
| Enable alarm | New | BACY alarms |
| Disable alarm | New | BACY alarms |
| Snooze ringing alarm | New | BACY or supported Android Clock intent |
| Dismiss ringing alarm | New | BACY or supported Android Clock intent |
| Delete specific alarm | New | BACY alarms |
| Delete all alarms | Confirm | BACY alarms only. Confirm dialog |
| Set countdown timer | New | BACY timer or Clock handoff |
| Set named timer | New | Unique label |
| Set multiple simultaneous timers | New | Different labels |
| Check timer remaining | New | BACY timer list |
| Pause timer | New | BACY timers |
| Resume timer | New | BACY timers |
| Add time to timer | New | BACY timers |
| Stop timer | New | Delete the named BACY timer |
| Cancel timer | New | Delete the named BACY timer |
| Start stopwatch | New | Local stopwatch |
| Pause stopwatch | New | Retains elapsed time |
| Stop stopwatch | New | Retains elapsed time |
| Reset stopwatch | New | Clears elapsed time |
| Trigger Google Assistant routine | Handoff | Default assistant may require repeating the request |
| Trigger Gemini routine | Handoff | Depends on assistant integration |
| Call saved contact | Confirm | Contacts and phone permissions, exact match |
| Dial spoken number | Confirm | Check number in native dialog |
| Place speakerphone call | Confirm | Telecom and dialler support |
| Place video call | Confirm | Requires video-capable calling account |
| Draft SMS | Existing | System messaging app |
| Draft RCS | Handoff | Messaging app chooses RCS if available |
| Draft chat message | Existing | WhatsApp draft |
| Send SMS | Confirm | Review exact recipient and content on device. Needs SEND_SMS and a default SIM. Use a Messages draft if Android restricts this permission |
| Send RCS | Confirm | Tap Send in RCS-capable messaging app |
| Send chat message | Confirm | Tap Send in chat app |
| Read notifications aloud | Confirm | Notification access. Tap Read aloud locally |
| Read notifications on screen | New | Notification access. Unlocked device |
| Reply to incoming message | Confirm | Notification access and an inline reply action |
| Open installed app by name | Existing | Launchable apps |
| Open website | Existing | HTTP or HTTPS link |
| Analyse current screen | Existing | Accessible text or screen sharing |
| Summarise current screen | Existing | Accessible text or screen sharing |
| Translate current screen | Existing | Accessible text or screen sharing |
| Answer questions about current screen | Existing | Accessible text or screen sharing |
| Play music | Handoff | Compatible media search app |
| Play specific song | Handoff | Player search |
| Play album | Handoff | Player search |
| Play artist | Handoff | Player search |
| Play playlist | Handoff | Player search |
| Pause playback | Existing | Active media player |
| Resume playback | Existing | Active media player |
| Next track | Existing | Player media key |
| Previous track | Existing | Player media key |
| Replay current track | New | Notification access and seekable media session |
| Fast-forward by duration | New | Notification access and seekable media session |
| Rewind by duration | New | Notification access and seekable media session |
| Identify nearby song | Handoff | Google music search if installed |
| Identify on-device song | Handoff | Requires compatible listening app. No internal audio capture |
| Start workout | Handoff | Fitness intent or supported visible app control |
| Pause workout | Handoff | Requires app support |
| Resume workout | Handoff | Requires app support |
| End workout | Handoff | Requires app support |
| Check heart rate | New | Android 14+ Health Connect. Latest synced sample today on device |
| Check daily steps | New | Android 14+ Health Connect. Aggregated steps today on device |
| Control smart lights | Handoff | Connected assistant or home app |
| Control smart plugs | Handoff | Connected assistant or home app |
| Control thermostat | Handoff | Connected assistant or home app |
| Control smart locks | Handoff | Use home app and complete authentication yourself |
| Control home cameras | Handoff | Use connected camera app |
| Activate smart home scene | Handoff | Connected assistant or home app |
| Create custom home widget | Confirm | Pin a custom text tile launching BACY. No Gemini widget generator |
| Perform cross-app tasks | Assisted | Check current screen, open apps and tap permitted visible labels with Accessibility |
| Combine phone controls | Assisted | Sequential tool calls. Confirm prompts before continuing |
| Scroll up | Voice 4.2 | Accessibility and a supported vertical view |
| Scroll down | Voice 4.2 | Accessibility and a supported vertical view |
| Scroll left | Voice 4.2 | Accessibility and horizontal scrolling support |
| Scroll right | Voice 4.2 | Accessibility and horizontal scrolling support |
| Type dictated text | Voice 4.2 | Visible focused editable field. Replaces selected text. Does not send |
| Tap visible label | Existing | Android Accessibility and exact visible label |
| Swipe up | Voice 4.3 | Finger moves up, usually revealing items below |
| Swipe down | Voice 4.3 | Finger moves down, usually revealing earlier items |
| Swipe left | Voice 4.3 | Finger moves left across a carousel |
| Swipe right | Voice 4.3 | Finger moves right across a carousel |
| Tap a repeated label by position | Voice 4.3 | Say the first or second matching label, counted from the top |
| Start screen sharing | Voice 4.4 | Approve Android capture |
| Stop screen sharing | Voice 4.4 | End the screen video |
| Check screen sharing | Voice 4.4 | Check whether recent frames arrived |
| Scan visible controls | Voice 4.4 | List exposed controls with positions |
| Show numbers | Voice 4.4 | Number visible controls |
| Hide numbers | Voice 4.4 | Remove pointers and numbers |
| Point to a control | Voice 4.4 | Highlight a visible target without tapping |
| Tap a numbered control | Voice 4.4 | Tap a button, section or text field |
| Scroll a numbered panel | Voice 4.4 | Specify the direction and panel number |
| Swipe a numbered panel | Voice 4.4 | Specify finger direction and panel number |
| Insert text at cursor | Voice 4.4 | Dictate into focused editable field |
| Append text | Voice 4.4 | Add text at end |
| Replace field text | Voice 4.4 | Specify replacement |
| Clear field | Voice 4.4 | Clear focused field |
| Backspace | Voice 4.4 | Delete selection or previous character |
| Delete last word | Voice 4.4 | Delete word before cursor |
| Select all text | Voice 4.4 | Select focused field contents |
| Move cursor left | Voice 4.4 | Previous character |
| Move cursor right | Voice 4.4 | Next character |
| Move cursor to start | Voice 4.4 | Start of field |
| Move cursor to end | Voice 4.4 | End of field |
| Insert space | Voice 4.4 | Space at cursor |
| Insert new line | Voice 4.4 | Multiline field |
