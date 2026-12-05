# BACY-10 — LiveKit connection recovery: minimum owner setup

## Latest verified result

[Read-only diagnostic run 47576683043](https://github.com/bacanyclinda-cloud/bacy-10-voice-assistant/actions/runs/47576683043) completed with failure. It confirmed:
- Five agent resolver regression cases passed.
- Five local configuration checks passed.
- Cloudflare memory service online.
- Owner token bridge configured but its project identity is mismatched or unverified.
- The currently configured LiveKit project accepted RTC authentication.
- Zero matching managed BACY-10 agents in the returned agent inventory.

No new production deployment was attempted. The above does not verify actual Gemini access, quota, audio or Android operation.

## Minimum owner action

1. In [LiveKit Cloud](https://cloud.livekit.io/), open the project containing the existing BACY-10 agent, or an independently authorised replacement project with available capacity. Record its exact secure WebSocket URL. Obtain the matching API key and secret using project settings. Do not create accounts to circumvent quotas.
2. In the [GitHub Actions secrets settings](https://github.com/bacanyclinda-cloud/bacy-10-voice-assistant/settings/secrets/actions), set the three existing secret names LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET to the matching project values. If the [livekit-production environment](https://github.com/bacanyclinda-cloud/bacy-10-voice-assistant/settings/environments) overrides these, update that environment instead. Do not change GOOGLE_API_KEY or BACY10_AGENT_KEY unless a separate verification shows they need replacement. Never send secret values in chat.
3. If the selected project differs from the existing owner token bridge, the BACY-10 token Worker must be configured with the matching trio and the tested project-identity change, keeping BACY10_PAIRING_KEY unchanged. Use the secure Worker settings; do not modify the memory Worker or Loop Secure. Verify the bridge before switching the phone. A replacement project also needs a correctly registered existing or explicitly provisioned agent, or a separately hosted worker. No automatic account or agent creation is included.
4. Run the [read-only preflight](https://github.com/bacanyclinda-cloud/bacy-10-voice-assistant/actions/workflows/bacy10-recovery-preflight.yml) on recovery/bacy10-livekit-safe-fix-20261205. Verify RTC, agent identity, bridge identity and memory health. A green preflight is not proof of voice or quota availability.
5. Only after independent quota and deployment verification, test actual Android microphone input, Gemini output, playback and memory retrieval. Keep original production and data intact until validation passes.

## Limits
The connected GitHub tools can edit repository source but cannot set GitHub secret values. No authenticated LiveKit account management capability was found. Credential generation and entry must use the secure provider interface. No paid service or new deployment has been initiated. Gemini remains the requested AI provider; the original memory and Android code are preserved.
