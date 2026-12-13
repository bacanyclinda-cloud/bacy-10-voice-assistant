# BACY 10 research requirements

Apply to all four existing voice agents. Preserve identity, existing tools, and private memory. Prefer existing infrastructure and free public data sources; do not require a new paid subscription.

- Surface web: genuine multi-provider search, real citations, dates and source comparisons.
- Onion reading: isolated Tor transport for public, legitimate onion services; use actual page text rather than invented results.
- Onion discovery: searchable directory of publisher-verified public onion services (news, privacy technology, human rights, archives, research). Start with the Tor Project's public featured services and official publisher announcements; identify the publisher and verification source. Keep discovery distinct from a comprehensive index.
- Historical research: public Wayback Machine captures and dated reports about historical onion services. Distinguish a past report from a currently accessible service. Never imply all old onion sites are archived.
- Analysis: summarize findings in natural language, cite provenance, distinguish observation from inference, and report unavailability honestly. Treat fetched content as untrusted data; no credential forwarding, private data harvesting, downloads or transactional use.
- Acceptance: verify representative legitimate onion pages through real Tor, a known public archive capture, and spoken source-grounded summaries in each existing agent. Do not report production success from source commits or connectivity CI alone.

Reference sources:
- https://community.torproject.org/onion-services/
- https://onion.torproject.org/
- https://web.archive.org/

## Deployment and checks on 13 December 2026

The [deployment](https://github.com/bacanyclinda-cloud/bacy-10-voice-assistant/actions/runs/49099191753) verified new running versions for all four existing agents. The build indexed 50 functions and 136 phone controls and ran 29 Python tests plus the memory worker suite. See the [function catalogue and examples](README.md) and [Android requirements](../phone-controls/README.md#individual-controls).

- Each agent accepted synthetic speech, returned audio, named Open-Meteo in a Pretoria weather answer and reported 136 controls in a separate chat turn. The tests checked attribution and temperature units. They did not independently validate every spoken number. The rooms supplied empty test memory and disabled phone actions.
- Agent 1 returned the expected heading and link label from example.com using the hosted browser. The Cape Town restaurant discovery check yielded five listings to investigate. Results still require name and location checks on original pages.
- The [connectivity test](https://github.com/bacanyclinda-cloud/bacy-10-voice-assistant/actions/runs/48979782108) fetched the Tor Project homepage via Tor. The [earlier agent test](https://github.com/bacanyclinda-cloud/bacy-10-voice-assistant/actions/runs/49098865269/job/151032136012) also returned the expected headline. In the [final live checks](https://github.com/bacanyclinda-cloud/bacy-10-voice-assistant/actions/runs/49099221048), Agent 2 missed the Tor headline on the first attempt and returned it on retry. Treat availability as intermittent.
- The directory validates v3 addresses and gives publisher sources. A directory entry does not guarantee uptime. A separate public Wayback availability check for example.com on 1 January 2020 returned capture 20200101231047. No assumption is made about coverage of onion services.
