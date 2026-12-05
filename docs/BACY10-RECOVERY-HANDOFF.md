# BACY-10 recovery handoff — 2026-12-05 UTC

## Evidence and current state

- Main baseline: 60f161cdbc788431afef789721e595fd4752f112. Preserved branch: recovery/bacy10-preserved-main-20261205.
- Original Android source reconstruction and release artifacts remain available; build 304 compiled and published, but its cloud deployment failed.
- Historical successful deployment: Actions run 45252101627, 2026-11-23. Agent ID was CA_4rt8fujSg5pZ; its current availability is not verified.
- The original token bridge is configured for wss://bacy-22h6ytqv.livekit.cloud. GitHub's newer deployment targeted wss://vgf-bg4iwvpa.livekit.cloud.
- Latest read-only verification: Actions run 47574358619. Five resolver regression cases passed. Token bridge reported online/configured; memory service reported online. GitHub's current credential pair was rejected by the original project's RTC room API and accepted by the later project's RTC room API. Neither agent list returned records and historical agent status was unavailable for both. These results do not prove deletion or account ownership.
- Existing D1 memory database and bindings were identified and queried read-only in the earlier audit. No conversation contents or credentials are recorded here. No production database or Worker was changed.
- Recovery branch corrects stdout contamination in agent resolution and fails closed on a project mismatch or absent agent. No automatic agent creation. Main remains unchanged. CI regression tests do not prove production voice connectivity.

## Architecture (existing design, not an end-to-end test)

Android Flutter/Kotlin app -> HTTPS token bridge -> LiveKit room <-> Python voice agent -> configured Gemini realtime or hybrid TTS provider.

Android app <-> authenticated Cloudflare memory Worker -> D1 database. Memory Worker uses the token bridge via a service binding. Agent exchanges authorized memory and provider configuration via room RPC. Lovable web service is an additional existing dependency; it is not a replacement for Android.

Preserve the existing memory database and phone's secure storage. Do not invoke reset endpoints. The inspected memory source caps stored turns at 800 and returns the latest 80; evaluate retention and encrypted export only after voice recovery and a verified backup.

## Safe next steps

1. In LiveKit Cloud dashboard, locate the original project by its exact URL and verify its agent inventory and billing/quota. If inaccessible, recover account access before selecting a different project.
2. Obtain a matching project API key/secret with appropriate permissions. Enter them directly in GitHub Actions secrets (including the livekit-production environment if it overrides repository secrets). Set LIVEKIT_URL to the verified original URL. Never paste values into chat, issues, source, or logs.
3. Rerun the read-only preflight. Require the original RTC API to authenticate and a unique existing BACY-10 agent to be identified. If historical agent is genuinely absent, explicitly decide whether a new registration in the same project is appropriate and affordable; do not create duplicates.
4. Review and merge the tested minimal repair after project/agent identity is reconciled. Verify deployment status and runtime audio using the existing workflow, followed by actual Android microphone, playback, interruption, reconnection, and memory retrieval tests.
5. Back up existing memory before schema/retention modifications. Preserve separate Loop Secure resources.
