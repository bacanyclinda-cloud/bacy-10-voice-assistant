# BACY-10 self-host recovery runbook

Status: launcher validated locally against five synthetic configuration cases. No live agent deployment or Android audio test yet.

## Preserve the existing assistant
Use the recovery branch. Keep the existing Android application, memory Worker, D1 records, and owner pairing configuration. Do not reset memory, change Loop Secure, or replace the production token bridge during testing.

## Prepare a host
Use an authorised machine or VM capable of running Python 3.12 and uv. Do not use a GitHub Actions runner for persistent hosting. Check the host's costs, availability and applicable LiveKit RTC and Gemini limits before startup.

From the repository root:
```sh
python tools/bacy10_self_host.py --self-test
python tools/bacy10_build_livekit_package.py --output build/BACY10-LIVEKIT-FULL-SOURCE
cd build/BACY10-LIVEKIT-FULL-SOURCE/agent
uv lock --python 3.12
uv sync --python 3.12 --locked
cd ../../..
```

The existing generated agent uses Gemini Live. Verify the configured model, voice and optional provider settings before a real session. Keep the original memory RPC and agent dispatch name.

## Configure privately
Inject LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET and GOOGLE_API_KEY through the host's protected environment or secret store. Never commit these values or put them in the Android app. The credentials must belong to the verified LiveKit project used by the token bridge. A valid local configuration does not prove remote authentication.

```sh
python tools/bacy10_self_host.py --project-url "$LIVEKIT_URL"
```

For an actual independent project identity check, replace the argument with the URL verified from the dashboard, not an unverified environment value. Before starting, verify RTC authentication, authorized session capacity, existing dispatch configuration, and Gemini access. Avoid competing agents with the same dispatch name in the same project. An operator must explicitly authorize starting the worker.

```sh
python tools/bacy10_self_host.py --project-url "<verified-wss-origin>" --start
```

## Failure recovery and acceptance
- Verify worker registration and a real test room with the original Android app.
- Check microphone capture, Gemini response, audio playback, interruption and reconnect.
- Verify permitted memory retrieval without exposing memory in logs.
- On authentication or quota failure, stop and report the cause; do not rotate free accounts or repeatedly retry.
- For authorized redundancy, use independently approved capacity and keep project URL, token signer and worker deployment coordinated. No automatic failover has been implemented by this launcher.
- No managed agent creation or production deployment is performed by the test workflow.

Keep the production deployment unchanged until tests succeed. No cost-free or uninterrupted operation is guaranteed.
