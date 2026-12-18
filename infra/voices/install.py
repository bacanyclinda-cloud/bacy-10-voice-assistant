"""Install the optional speech renderer without editing BACY persona or memory."""
from pathlib import Path
import sys,shutil,json,ast
base=Path(sys.argv[1])
src=base/'src'
here=Path(__file__).parent
for name in ('selection.py','speech_output.py','verified.json'):
    shutil.copy(here/name,src/name)
shutil.copy(here/'test_voices.py',base/'tests/test_voices.py')
def replace(file,old,new):
    path=src/file
    text=path.read_text()
    assert text.count(old)==1,old[:70]
    path.write_text(text.replace(old,new))
def prompt():
    return [n.value for n in ast.walk(ast.parse((src/'agent.py').read_text())) if isinstance(n,ast.Constant) and isinstance(n.value,str) and '# Output rules' in n.value]
before=prompt()
assert len(before)==1
replace('agent.py','class Assistant(Agent):','''class Assistant(Agent):
    speech_output = None

    def realtime_audio_output_node(self, audio, model_settings):
        native=super().realtime_audio_output_node(audio, model_settings)
        if self.speech_output:
            return self.speech_output.route_audio(native,model_settings)
        return native

    def transcription_node(self, text, model_settings):
        if self.speech_output:
            text=self.speech_output.transcript(text,model_settings)
        return super().transcription_node(text,model_settings)
''')
replace('agent.py','    async def request_owner_providers():','''    voice_owner = None
    async def request_owner_providers():
        nonlocal voice_owner''')
replace('agent.py','                        return config','''                        voice_owner=participants[0].identity
                        return config''')
replace('agent.py','    assistant.phone_tools.screen_video=screen_video','''    if owner_providers.get('voice_library')==1 and voice_owner:
        from speech_output import Output
        output=Output(ctx.room,session,voice_owner,owner_providers.get('voice_profile','voice1'))
        assistant.speech_output=output
        assistant.voice_tools.output=output
        output.register()
        ctx.add_shutdown_callback(output.close)
    assistant.phone_tools.screen_video=screen_video''')
assert prompt()==before
replace('voice_tools.py','        self.room = room','        self.room = room\n        self.output = None')
replace('voice_tools.py','return [self.switch_bacy_voice]', 'return [self.switch_bacy_voice, self.set_bacy_delivery]')
replace('voice_tools.py','    @function_tool()\n    async def switch_bacy_voice', '''    @function_tool()
    async def set_bacy_delivery(self, context: RunContext, style: str) -> str:
        """Set audible dynamics for the next reply, without changing voice or spending extra credits.
        Use quiet for a whisper or suspense, gentle for reassurance, bright for delight or laughter,
        emphatic for a strong key point, and neutral when requested. Use once at most per reply.
        For an explicit speak-quietly, speak-louder or show-me request call this before speaking.
        You still perform the natural accent, whisper, laugh or sigh in the native audio itself.
        """
        if self.output is None:
            return "Perform the requested delivery directly in native audio."
        return self.output.set_delivery(style)

    @function_tool()
    async def switch_bacy_voice''')
p=src/'voice_tools.py'
s=p.read_text()
replace('voice_tools.py',s[s.index('        """Switch'):s.index('        options =')],'''        """Change the actual speaking voice, accent, explicit language mode or preview playlist.
        Use the owner's exact words for explicit language switches such as German street mode, speak actual German, switch back to English, or zurück zu Englisch. German street mode is real German; a German accent is still English. Call only for a clear accent change, not a character or tone request. If the owner names two accents without a clear choice, ask which and do not change the current accent. Plain accent requests use the original speaker, not the catalogue. For natural emotion, volume, whispers or laughs in the current speaker, use your own native audio without this tool.
        Call this for numbered catalogue voices, best-voice requests and spoken lists as well as changes. Pass the owner's exact words, including the number and all qualifiers. Use the returned catalogue numbers and names; never invent them. For original voice accent changes, perform the returned audio direction, rather than announcing it.
        Args:
            voice: For example "British", "English with a German accent", "Indian accent", "deeper voice",
                "older male", "switch to voice number three", "best British voice for narration",
                "list German voices", "list voices page two", "try another voice", "play all British voices", "stop previews", "original",
                a catalogue name, or a legacy choice voice1, voice2 or voice3.
        """
        if self.output is not None:
            try:
                return await self.output.command(voice)
            except Exception as exc:
                raise ToolError("Voice change unconfirmed. Check the voice library.") from exc
''')
catalog=src/'bacy_catalog.json'
d=json.loads(catalog.read_text())
if isinstance(d['functions'],dict):
    d['functions']['switch_bacy_voice']="Set original speaker pronunciation or explicit English or German dialogue; select, list, preview, or restore voices."
    catalog.write_text(json.dumps(d,ensure_ascii=False))
print("Verified unchanged instructions and installed optional voice renderer")
