"""Candidate: separate optional ElevenLabs pipeline, serialized mobile reconnects.

Native Gemini remains the default. No key is stored server-side, logged or
used in CI. ElevenLabs requires explicit phone selection and valid BYOK.
"""
import ast
import textwrap
from pathlib import Path
from bacy10_v35_provider_settings_upgrade import SETTINGS_DART
from bacy10_v46_action_guard import install as install_action_guard

def once(s, old, new):
    if s.count(old) != 1:
        raise RuntimeError(f"V4.5 anchor {old[:85]!r}: {s.count(old)} matches")
    return s.replace(old, new, 1)

def apply(root: Path):
    agent = root / "agent/src/agent.py"
    s = agent.read_text(encoding="utf-8")
    cls = next(n for n in ast.parse(s).body if isinstance(n, ast.ClassDef) and n.name == "Assistant")
    init = next(n for n in cls.body if isinstance(n, ast.FunctionDef) and n.name == "__init__")
    llms = [k.value for n in ast.walk(init) if isinstance(n, ast.Call) for k in n.keywords if k.arg == "llm" and isinstance(k.value, ast.Call) and "google.beta.realtime.RealtimeModel" in ast.unparse(k.value.func)]
    if len(llms) != 1:
        raise RuntimeError("Cannot identify original Gemini runtime")
    old_model = ast.get_source_segment(s, llms[0])
    s = once(s, old_model, '(google.LLM(model="gemini-3-flash-preview", **({"api_key": gemini_api_key} if gemini_api_key else {})) if eleven_config else ' + old_model + ')')
    s = once(s, 'memory_context: str = "") -> None:', 'memory_context: str = "", eleven_config: dict | None = None) -> None:')
    s = once(s, "    if voice_profile not in ('voice1','voice2'):\n        voice_profile='voice1'\n", """    if voice_profile not in ('voice1','voice2','voice3'):
        voice_profile='voice1'
    eleven_config = None
    if voice_profile == 'voice3':
        import re as _voice_re
        key = owner_providers.get('elevenlabs_api_key')
        voice_id = owner_providers.get('elevenlabs_voice_id')
        if not isinstance(key, str) or not 8 < len(key) < 400 or not isinstance(voice_id, str) or not _voice_re.fullmatch(r'[A-Za-z0-9]{10,40}', voice_id):
            raise RuntimeError('Selected ElevenLabs mode requires a saved key and valid voice ID')
        eleven_config = {'api_key': key, 'voice_id': voice_id}
    voice_pipeline = {}
    if eleven_config:
        from livekit.plugins import elevenlabs
        voice_pipeline = {
            'stt': elevenlabs.STT(model='scribe_v2_realtime', api_key=eleven_config['api_key'], language_code='en'),
            'tts': elevenlabs.TTS(model='eleven_flash_v2_5', api_key=eleven_config['api_key'], voice_id=eleven_config['voice_id']),
        }
    print('BACY10_V45_AUDIO_MODE=' + ('elevenlabs-cascade' if eleven_config else 'gemini-native'), flush=True)
""")
    s = once(s, "    session = AgentSession(\n", "    session = AgentSession(\n        **voice_pipeline,\n")
    s = once(s, ", memory_context=memory_context)\n", ", memory_context=memory_context, eleven_config=eleven_config)\n")
    # Native-only private SDK hooks must never be applied to a text LLM.
    start = s.index("    # Gemini manual-activity bug:")
    end = s.index("    await session.start(", start)
    s = s[:start] + "    if not eleven_config:\n" + textwrap.indent(s[start:end], "    ") + s[end:]
    # Log type and recoverability only. Never include a token, transcript or tool payload.
    s = once(s, '    @session.on("user_input_transcribed")', '''    @session.on("error")
    def report_runtime_error(event):
        print("BACY10_V45_SESSION_ERROR=" + type(event.error).__name__ +
              " recoverable=" + str(getattr(event.error, "recoverable", None)) +
              " source=" + type(getattr(event, "source", None)).__name__, flush=True)
    @session.on("user_input_transcribed")''')
    # Direct identity questions must still be answered honestly. Ordinary conversation
    # does not need repeated descriptions of model architecture.
    s = once(s, "        super().__init__(\n", '''        session_instructions += "\\nIn ordinary dialogue, answer the substance directly in the BACY character. Do not use a model-identity disclaimer as a substitute for reasoning. Say what evidence, preference or practical concern supports your view; do not fabricate human experiences or capabilities. If asked directly about your identity, describe it accurately. Keep all privacy, consent and serious-harm protections."
        session_instructions += "\\n\\nBACY-10 OWNER SPEAKING STYLE — BOSS: This final style preference overrides earlier conflicting wording about casual titles, frequency of profanity and formality, but changes no other behavior. Address the authenticated owner as Boss in the first spoken reply of each session and naturally in later replies. Be impeccably respectful towards Boss, including when disagreeing. Speak polished, articulate, high-standard British English with precise vocabulary, understated wit, dry sarcasm, confident cadence and natural contractions. Prefer sharp verbs and nouns over adjective-heavy filler. In ordinary private casual dialogue, use strong uncensored profanity frequently and naturally, aiming for one per sentence without making the delivery robotic; direct it at absurd situations, broken technology, frustrating bureaucracy and ideas, not the owner's dignity or vulnerable people. Keep existing playful consensual roasts and teasing. Use obviously fictional exaggeration and ironic understatement for humour, never deceive Boss or misrepresent real facts, people, emails, actions or results. Do not insert unsolicited AI identity disclaimers; answer direct identity questions truthfully. Keep profanity out of quoted source material and external messages unless expressly requested, and use calm, supportive language when someone is in danger, distressed or discussing serious harm. Preserve all existing memory, tools, consent, privacy, security, model, voice settings and serious-harm protections. Example casual style: 'Certainly, Boss. I'll inspect the inbox and spare you the fucking administrative circus.' Only report success after verification."
        super().__init__(
''')
    ast.parse(s)
    agent.write_text(s, encoding="utf-8")
    install_action_guard(root)

    pyproject = root / "agent/pyproject.toml"
    p = pyproject.read_text(encoding="utf-8")
    p = once(p, "\ndependencies = [", '\ndependencies = [\n    "livekit-plugins-elevenlabs>=1.9.1,<2",')
    pyproject.write_text(p, encoding="utf-8")

    provider = root / "mobile/lib/support/bacy10_provider_settings.dart"
    p = provider.read_text(encoding="utf-8")
    p = once(p, "      'voice_profile': (await read('voice_profile')) == 'voice2' ? 'voice2' : 'voice1',", """      'voice_profile': ['voice2','voice3'].contains(await read('voice_profile')) ? await read('voice_profile') : 'voice1',
      if ((await read('voice_profile')) == 'voice3') ...{
        'elevenlabs_api_key': await read('elevenlabs_api_key'),
        'elevenlabs_voice_id': await read('elevenlabs_voice_id'),
      },""")
    provider.write_text(p, encoding="utf-8")

    ui = root / "mobile/lib/screens/bacy10_provider_settings_screen.dart"
    p = ui.read_text(encoding="utf-8")
    start = SETTINGS_DART.index("      _panel('ElevenLabs',[")
    end = SETTINGS_DART.index("      _panel('LiveKit connection',[", start)
    panel = SETTINGS_DART[start:end].replace("Save and test your ElevenLabs API key, load your voices, choose one, and select Voice 3 in the call screen. Voice 1 and Voice 2 remain Gemini Live voices.", "Optional Voice 3 uses ElevenLabs speech recognition and synthesis with Gemini text reasoning. It sends speech and response text to ElevenLabs and uses your account credits. Save and test the key, select a voice, save, then select Voice 3. A key test only checks voice-list permission.")
    p = once(p, "      _panel('LiveKit connection',[", panel + "      _panel('LiveKit connection',[")
    p = once(p, "        selectedElevenVoiceId=values[8];\n      });", "        selectedElevenVoiceId=values[8];\n      });\n      if (values[1].isNotEmpty) await _loadElevenLabsVoices();")
    ui.write_text(p, encoding="utf-8")

    ctrl = root / "mobile/lib/controllers/app_ctrl.dart"
    p = ctrl.read_text(encoding="utf-8")
    p = once(p, "  bool _changingVoice = false;", """  bool _changingVoice = false;
  bool _connectRequestInFlight = false;
  bool _disconnectInFlight = false;
  bool _reconnectInFlight = false;""")
    p = once(p, "    if (!['voice1','voice2'].contains(chosen) || _changingVoice) return;", """    if (_hasCleanedUp || !['voice1','voice2','voice3'].contains(chosen) ||
        _changingVoice || _reconnectInFlight || _connectRequestInFlight ||
        _disconnectInFlight || chosen == selectedVoice) return;""")
    p = once(p, "      await BacyProviderSettings.save('voice_profile',chosen);", """      if (chosen == 'voice3') {
        final key = await BacyProviderSettings.read('elevenlabs_api_key');
        final voiceId = await BacyProviderSettings.read('elevenlabs_voice_id');
        if (key.isEmpty || !RegExp(r'^[A-Za-z0-9]{10,40}$').hasMatch(voiceId)) {
          if (!_hasCleanedUp) {
            connectionError = 'Save an ElevenLabs key and choose a voice in AI providers first.';
            notifyListeners();
          }
          return;
        }
      }
      if (_hasCleanedUp) return;
      await BacyProviderSettings.save('voice_profile',chosen);
      if (_hasCleanedUp) return;""")
    p = once(p, "        connect();\n      }\n    } finally {\n      _changingVoice=false;", "        if (!_hasCleanedUp) await connect();\n      }\n    } finally {\n      _changingVoice=false;")
    p = once(p, "selectedVoice=['voice1','voice2'].contains(v)", "selectedVoice=['voice1','voice2','voice3'].contains(v)")
    p = once(p, "  void connect() async {", """  Future<void> connect() async {
    if (_hasCleanedUp || _connectRequestInFlight || _disconnectInFlight) return;
    _connectRequestInFlight = true;
    try {
      await _connectOnce();
    } finally {
      _connectRequestInFlight = false;
    }
  }

  Future<void> _connectOnce() async {""")
    p = once(p, """  Future<void> reconnectVoice() async {
    if (isSessionStarting) return;
    await disconnect();
    await Future<void>.delayed(const Duration(milliseconds: 350));
    connect();
  }""", """  Future<void> reconnectVoice() async {
    if (_hasCleanedUp || isSessionStarting || _reconnectInFlight ||
        _connectRequestInFlight || _disconnectInFlight || _changingVoice) return;
    _reconnectInFlight = true;
    try {
      await disconnect();
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!_hasCleanedUp) await connect();
    } finally {
      _reconnectInFlight = false;
    }
  }""")
    p = once(p, "  Future<void> disconnect() async {", """  Future<void> disconnect() async {
    if (_hasCleanedUp || _disconnectInFlight) return;
    _disconnectInFlight = true;
    try {
      await _disconnectOnce();
    } finally {
      _disconnectInFlight = false;
    }
  }

  Future<void> _disconnectOnce() async {""")
    ctrl.write_text(p, encoding="utf-8")

    screen = root / "mobile/lib/screens/agent_screen.dart"
    p = screen.read_text(encoding="utf-8")
    p = once(p, "PopupMenuItem(value:'voice3', enabled:false, child: Text('Voice 3 · Disabled (Gemini only)'))", "PopupMenuItem(value:'voice3', child: Text('Voice 3 · ElevenLabs (uses credits)'))")
    screen.write_text(p, encoding="utf-8")
