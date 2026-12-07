# BACY 10 temporary Nuance compatibility lab

This is an isolated developer tool, not the Android application, not a replacement for the BACY brain, and not a deployed service. The lab uses the provider's reference persona only during manual testing. Do not use it for extracting or training on proprietary assets or output; review and comply with the developer agreement and regional availability.

## Run (Node.js 20+)

From the repository root on the research branch, run the offline checks:

    node --test tools/bacy-nuance-lab.test.mjs

Set NUANCE_API_KEY privately in your terminal environment or a local secret manager. Never commit a key, enter it into a browser field, or expose this local server through a tunnel.

Read real account usage without creating a conversation:

    node tools/bacy-nuance-lab.mjs --usage

Start the loopback-only compatibility lab:

    node tools/bacy-nuance-lab.mjs

Open http://127.0.0.1:38410 on the same computer. Check credits, then manually start a session if authorized and available. A session has a requested 60-second service limit; the browser also attempts to disconnect after 90 seconds. There is no automatic session startup, no camera enabled by the client, no transcript persistence, no BACY memory export, and no connection to Loop Secure. A provider reference face is shown only in this lab. Use non-sensitive speech. Nuance receives microphone audio during the conversation.

Official references: https://docs.nuancelabs.ai/reference/api/server/get-your-usage and https://docs.nuancelabs.ai/js-sdk .

## Before production or Android integration

Verify the real key and region, test the documented SDK on a supported browser, check remaining usage after ending, and confirm there are no active sessions. Never treat an offline test as live verification. Do not expose the lab to the internet: a future mobile test endpoint needs verified owner authentication, server-side secrets, throttling and enforced session limits. The independent own-face renderer is a separate implementation using permitted assets and models; test actual device performance before enabling it. Preserve current voice and memory paths.
