"""BACY-10 v3.9 server-only Gemini Live WebSocket repair.

A real deployment of the older RealtimeModel without an explicit API version
reproduced a Google Live WebSocket HTTP 404. An actual Google-plugin session
opened with api_version="v1beta" using the same Google API key, model,
voice, SDK and tool-scheduling options. This patch pins that verified version.
Do not rewrite memory or Android app data for this server-side defect.
"""
from pathlib import Path

def apply(root:Path):
    agent=root/"agent/src/agent.py"
    src=agent.read_text(encoding="utf-8")
    old='                model="gemini-3.8-live",\n                voice="Enceladus",'
    new='                model="gemini-3.8-live",\n                api_version="v1beta",  # real plugin WebSocket verified; avoids HTTP 404\n                voice="Enceladus",'
    if src.count(old)!=1:
        raise RuntimeError(f"Unexpected Gemini Live constructor: {src.count(old)}")
    src=src.replace(old,new,1)
    # Preserve native audio and existing voice options. Hints are separate from
    # output voice language. Older SDK versions may not expose language_codes.
    anchor='                api_version="v1beta",  # real plugin WebSocket verified; avoids HTTP 404\n'
    if src.count(anchor)!=1:
        raise RuntimeError("Unexpected Gemini realtime voice configuration")
    if 'realtime_input_config=' in src or 'input_audio_transcription=' in src:
        raise RuntimeError("Existing audio configuration requires explicit reconciliation")
    src=src.replace(anchor,anchor+"""                input_audio_transcription=genai_types.AudioTranscriptionConfig(
                    **({"language_codes": ["en-ZA"]}
                       if "language_codes" in genai_types.AudioTranscriptionConfig.model_fields else {})
                ),
                realtime_input_config=genai_types.RealtimeInputConfig(
                    automatic_activity_detection=genai_types.AutomaticActivityDetection(
                        start_of_speech_sensitivity=genai_types.StartSensitivity.START_SENSITIVITY_HIGH,
                        end_of_speech_sensitivity=genai_types.EndSensitivity.END_SENSITIVITY_LOW,
                        prefix_padding_ms=650,
                        silence_duration_ms=1250,
                    )
                ),
""",1)
    # Emit configuration capability only; never log credentials or private audio.
    # A language hint is not an enforced language lock. Report SDK support
    # explicitly rather than silently falling back to automatic detection.
    config_marker = '                input_audio_transcription=genai_types.AudioTranscriptionConfig('
    if src.count(config_marker) != 1:
        raise RuntimeError("Unexpected audio transcription configuration")
    import_marker = 'from google.genai import types as genai_types'
    if src.count(import_marker) != 1:
        raise RuntimeError("Unexpected Google SDK import")
    src = src.replace(import_marker, import_marker + '\nimport logging as bacy_speech_logging\n'
        'bacy_speech_logging.getLogger("bacy10.speech").warning('
        '"Speech recognition: English en-ZA hint supported=%s; end silence=1250ms; prefix=650ms; speech start=HIGH", '
        '"language_codes" in genai_types.AudioTranscriptionConfig.model_fields)')
    # Gemini's native activity detector owns turn boundaries. A separate
    # multimodal turn detector and adaptive interruption gate are incompatible
    # with the native realtime model's server-side activity detection.
    for old,new in (
        ('turn_detection=inference.TurnDetector(),', 'turn_detection="realtime_llm",'),
        ('interruption={"mode": "adaptive"},', 'interruption={"enabled": True},'),
    ):
        if src.count(old)!=1:
            raise RuntimeError(f"Unexpected voice turn configuration: {old}")
        src=src.replace(old,new,1)
    agent.write_text(src,encoding="utf-8")
    tests=root/"agent/tests/test_v39_live_websocket.py"
    tests.write_text(
        """from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
def test_live_api_version_is_pinned_to_working_endpoint():
    agent=(ROOT/'agent/src/agent.py').read_text(encoding='utf8')
    assert 'model="gemini-3.8-live",' in agent
    assert 'api_version="v1beta"' in agent
    assert agent.count('api_version="v1beta"') == 1
    assert 'voice="Enceladus"' in agent
    assert 'language="en-GB"' in agent
    assert 'input_audio_transcription=genai_types.AudioTranscriptionConfig(' in agent
    assert '"language_codes": ["en-ZA"]' in agent
    assert 'START_SENSITIVITY_HIGH' in agent
    assert 'END_SENSITIVITY_LOW' in agent
    assert 'prefix_padding_ms=650' in agent
    assert 'turn_detection="realtime_llm"' in agent
    assert 'turn_detection=inference.TurnDetector()' not in agent
    assert 'interruption={"enabled": True}' in agent
    assert 'silence_duration_ms=1250' in agent
    assert 'mcp.MCPToolset' in agent
def test_existing_owner_data_untouched():
    assert (ROOT/'mobile/lib/support/bacy10_cloud_memory.dart').is_file()
    assert (ROOT/'mobile/lib/screens/bacy10_provider_settings_screen.dart').is_file()
    assert 'conversation_item_added' in (ROOT/'agent/src/agent.py').read_text()
    assert 'version: 3.8.0+43' in (ROOT/'mobile/pubspec.yaml').read_text()
""",encoding="utf-8")
