# BACY 10 research and browser controls

Start a new voice session to use the latest cloud agent. Try **“What can you do on this phone?”** or **“List every browser control.”** BACY can look through its function catalogue and the [136 individual phone controls](../phone-controls/README.md#individual-controls). Some controls hand off to an installed app or an Android settings page.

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

## Browser and phone

Say **“Open this page in your browser, inspect it, scroll down and find the pricing table.”** The hosted browser can open links, inspect or read pages, click, scroll, go back, type, press keys, take screenshots and request confirmation for sensitive actions. Its session is separate from your phone.

Say **“Open this link on my phone”** to use your Android browser. For WhatsApp, ask BACY to open the app or compose a draft. Review the recipient and send it on your phone. Browser results and drafts do not authorise outreach.

## Tor and privacy

For an exact page, paste its full v3 onion URL into the chat. The direct page reader accepts addresses beyond the directory and retrieves public text through a temporary Tor client. Interactive navigation and sign-in belong in [Tor Browser on Android](https://www.torproject.org/download/#android). Ask BACY to open Tor Browser if it is installed, then enter the address there.

**Speaking or pasting an address into a cloud assistant is not anonymous.** The assistant and voice service process your request. Conversation history may retain the address. Keep sensitive browsing, passwords, recovery codes and private links out of BACY. The agent never needs your browser password to use public search.

## All 50 functions in the deployed build

Say **“List your functions, then go through your phone controls page by page and explain which need my help.”** The catalogue looks up the tools in the active session when available. These are the build names for reference. You can use ordinary language.

| Task | Functions |
| --- | --- |
| Ask about capabilities | `list_capabilities`, `list_connected_services` |
| Search and compare sources | `check_business_websites`, `find_social_venues`, `read_onion_page`, `research_public_sources`, `search_the_web` |
| Control the hosted browser | `click`, `confirm_browser_action`, `go_back`, `inspect_page`, `open_url`, `press_key`, `read_page`, `scroll`, `take_screenshot`, `type_text` |
| Use memory and change voice | `forget_about_me`, `read_my_private_memory`, `remember_about_me`, `switch_bacy_voice` |
| Create images, lessons and PDFs | `export_pdf_to_phone`, `generate_image_with_ai`, `show_visual_lesson` |
| Prepare messages, review mail and draft events | `compose_whatsapp_message_on_phone`, `create_calendar_event_draft`, `draft_email_on_phone`, `draft_sms_message`, `draft_whatsapp_on_phone`, `list_latest_email_subjects` |
| Manage phone media, alarms and hardware | `control_phone_media`, `open_phone_camera`, `open_phone_photo_picker`, `open_selfie_camera`, `set_media_volume`, `set_phone_alarm`, `set_phone_timer`, `set_phone_torch`, `show_phone_alarms` |
| Use Android apps, screens, calls and settings | `android_control`, `android_system_navigation`, `enable_android_screen_controls`, `inspect_current_android_screen`, `list_installed_android_apps`, `navigate_on_android`, `open_android_app`, `open_device_settings`, `open_phone_dialer`, `open_website_on_phone`, `tap_visible_android_label` |

The [individual phone controls](../phone-controls/README.md#individual-controls) include the actions handled through `android_control` and other phone tools. Some features need **BACY 10 Controls 4.1**, Android permissions or another installed app. An action can appear in the catalogue even when the device cannot perform it.

### Example of a business search

“Find up to five barbers in Kempton Park, South Africa. Search each name and suburb, open likely matches and check the location. Give me links for those where you found only a directory or social profile. Mark uncertain matches separately.”

For a follow-up, try “Open the first listing in your browser, check its website link and read the business name on the destination page.” A matching name in another city is insufficient evidence.
