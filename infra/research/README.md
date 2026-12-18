# BACY 10 research and browser controls

Start a new voice session to use the latest cloud agent. Try **“What can you do on this phone?”** or **“List every browser control.”** BACY can look through its function catalogue and the [170 individual phone controls](../phone-controls/README.md#individual-controls). Some controls hand off to an installed app or an Android settings page.

## Things to ask

| Request | What to expect |
| --- | --- |
| “Compare two independent sources on the latest South African repo rate. Include the announcement date.” | Web results with publisher names and links. Ask BACY to check the primary source if the numbers disagree. |
| “Find three papers on solar energy storage. Give me the DOI links.” | Crossref bibliographic records. A title alone cannot establish a study’s conclusions. |
| “What’s the weather in Pretoria this weekend?” | Local forecast from Open-Meteo for up to seven days. |
| “Convert 100 dollars into rand and give me the rate date.” | Frankfurter’s dated reference rate. Your bank may use a different rate or add fees. |
| “Find five restaurants in Cape Town that may need a website. Check each name and include evidence.” | BACY can look up public listings, check the trading name and area, and look for an independent website. A missing link is a lead to check. It does not prove a business has no website. |
| “Show me the nearest Wayback snapshot of https://example.com/ from 2020-01-01.” | Closest recorded capture if available. A snapshot is historical evidence only. |
| “List the public news publishers in your onion directory.” | A selection of published addresses from the Tor Project's directory and featured services, with source links. |
| “Read the Tor Project homepage through its published onion address. Summarise the headline.” | BACY attempts a Tor connection to retrieve visible text. The listing is separate from a live connection. |

## Google Maps and business contacts

The cloud browser works in a new session. For voice typing, numbered controls and targeted scrolling, download the [BACY Voice 4.4 Android test build](https://github.com/bacanyclinda-cloud/bacy-10-voice-assistant/actions/runs/50243318751/artifacts/17202989294) while the GitHub artifact is available. GitHub may require signing in. See [setup and permissions](../phone-controls/README.md). The signed APK passed an Android 16 emulator installation and launch test. Individual controls still depend on the handset and app.

APK SHA-256 `9ba4a72f8b4a78cc16b6c236b2c7675fd623baff9d22835deaed4f990f71854f`

- **“Browse Google Maps for barbers in Kempton Park, South Africa. Check the first three listings for websites and public business phone numbers. Show the sources.”** BACY can inspect the results in the hosted browser. It can also search public contact pages for a matching name and suburb. A missing website button or telephone field is inconclusive. A phone number listed for a shop may be outdated.
- **“Show me those barbers in Google Maps on my phone.”** BACY sends a [Google Maps search URL](https://developers.google.com/maps/documentation/urls/get-started) to Android. The Maps app or a browser handles the link. Use the phone for near-me searches.
- **“Scroll down.” “Tap [visible listing name].” “Read the business hours.”** BACY relies on the active app's accessible labels. It cannot guarantee that all buttons or results are readable.
- Use the precise name, city and branch for a follow-up. A directory may have a telephone number even when a map pin has none. Ask BACY to flag conflicts and show a source before calling. No automatic contact is made during a search.

APK SHA-256 `02d6ee03d8e802562fff3988cc8a91520c1f4802af281b96b53deae8e7470c7f`

## Voice control on Android

1. Pair the new app, enable its Accessibility service, and start a new call. Disable the previous BACY service and wake listener to avoid duplicate actions. Keep the older installation for its local settings and alarms.
2. Open an app and say “Show numbers”. Say “Tap number two” or “Scroll down on number four”. A number labels a visible Android control. For repeated buttons, try “Tap the second Next”. To highlight without tapping, say “Point to Search”.
3. Say “Hide numbers” to clear the display. Ask for numbers again after a screen change or after 25 seconds. Some apps hide or combine controls. You may need to tap a custom view yourself.
4. Try “Tap the search box”, “Type red shoes”, “Delete the last word” and “Type boots”. To replace the selection say “Select all” and dictate the new text. Dictation leaves the result in the field. Check it before sending.
5. For visual help, tap the share arrow on the call screen or say “Share my screen”. Approve Android capture. Ask “Can you see my screen?” to check the video. Say “Stop sharing” or use Android’s recording notification to end it. Shared video and voice go to cloud services. Keep passwords and private details off screen.

## Browser and phone

“Swipe up” moves a finger upwards. “Scroll down” asks for content further down the page. Both usually reveal later items in a list. Use “Tap Search” for a visible label or “Tap the second Next” when there are multiple matches. Make one request at a time. If you need another movement, say “again”.

[Android 16 emulator checks](https://github.com/bacanyclinda-cloud/bacy-10-voice-assistant/actions/runs/50001629713) measured actual list positions, horizontal movement, duplicate button selection and touch direction in a test app using the same accessibility service. Individual apps can respond differently.

Say **“Open this page in your browser, inspect it, scroll down and find the pricing table.”** The hosted browser can open links, inspect or read pages, click, scroll, go back, type, press keys, take screenshots and request confirmation for sensitive actions. Its session is separate from your phone.

Say **“Open gov dot za”** or **“Open this link on my phone”** to use your Android browser. For WhatsApp, ask BACY to open the app or compose a draft. Review the recipient and send it on your phone. Browser results and drafts do not authorise outreach.

## Tor and privacy

For an exact page, paste its full v3 onion URL into the chat. The direct page reader accepts addresses beyond the directory and retrieves public text through a temporary Tor client. Interactive navigation and sign-in belong in [Tor Browser on Android](https://www.torproject.org/download/#android). Ask BACY to open Tor Browser if it is installed, then enter the address there.

**Speaking or pasting an address into a cloud assistant is not anonymous.** The assistant and voice service process your request. Conversation history may retain the address. Keep sensitive browsing, passwords, recovery codes and private links out of BACY. The agent never needs your browser password to use public search.

## All 56 functions in the deployed build

Say **“List your functions, then go through your phone controls page by page and explain which need my help.”** The catalogue looks up the tools in the active session when available. These are the build names for reference. You can use ordinary language.

| Task | Functions |
| --- | --- |
| Ask about capabilities | `list_capabilities`, `list_connected_services` |
| Search and compare sources | `browse_google_maps`, `check_business_websites`, `find_social_venues`, `read_onion_page`, `research_public_sources`, `search_the_web` |
| Control the hosted browser | `click`, `confirm_browser_action`, `go_back`, `inspect_page`, `open_url`, `press_key`, `read_page`, `scroll`, `take_screenshot`, `type_text` |
| Use memory and change voice | `forget_about_me`, `read_my_private_memory`, `remember_about_me`, `switch_bacy_voice` |
| Create images, lessons and PDFs | `export_pdf_to_phone`, `generate_image_with_ai`, `show_visual_lesson` |
| Prepare messages, review mail and draft events | `compose_whatsapp_message_on_phone`, `create_calendar_event_draft`, `draft_email_on_phone`, `draft_sms_message`, `draft_whatsapp_on_phone`, `list_latest_email_subjects` |
| Manage phone media, alarms and hardware | `control_phone_media`, `open_phone_camera`, `open_phone_photo_picker`, `open_selfie_camera`, `set_media_volume`, `set_phone_alarm`, `set_phone_timer`, `set_phone_torch`, `show_phone_alarms` |
| Share screen, point to controls and edit text | `screen_sharing`, `android_screen_targets`, `edit_android_text` |
| Use Android apps, screens, calls and settings | `android_control`, `control_android_screen`, `swipe_android_screen`, `android_system_navigation`, `enable_android_screen_controls`, `inspect_current_android_screen`, `list_installed_android_apps`, `navigate_on_android`, `open_android_app`, `open_device_settings`, `open_phone_dialer`, `open_website_on_phone`, `tap_visible_android_label` |

The [individual phone controls](../phone-controls/README.md#individual-controls) include the actions handled through `android_control` and other phone tools. Use **BACY Voice 4.4** with Accessibility enabled to swipe, scroll, select a repeated label by position or dictate into a focused field. Other features may need **BACY 10 Controls 4.1** or newer, Android permissions or another installed app. An action can appear in the catalogue even when the device cannot perform it.

### Example of a business search

“Find up to five barbers in Kempton Park, South Africa. Search each name and suburb, open likely matches and check the location. Give me links for those where you found only a directory or social profile. Mark uncertain matches separately.”

For a follow-up, try “Open the first listing in your browser, check its website link and read the business name on the destination page.” A matching name in another city is insufficient evidence.
