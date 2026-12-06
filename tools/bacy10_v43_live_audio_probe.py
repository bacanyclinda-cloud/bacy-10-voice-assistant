"""Bounded synthetic English speech test against the configured real Gemini Live API.
Never transmits the owner's recordings, stored memories or credentials in logs.
One short speech turn. No tools, no production room, no billing changes.
"""
import ast
import asyncio
import os
import re
import sys
import time
import wave
import textwrap
from pathlib import Path
from google import genai
from google.genai import types

def actual_prompt(path):
    tree=ast.parse(path.read_text(encoding="utf-8"))
    cls=next(n for n in tree.body if isinstance(n,ast.ClassDef) and n.name=="Assistant")
    init=next(n for n in cls.body if isinstance(n,ast.FunctionDef) and n.name=="__init__")
    a=next(n for n in ast.walk(init) if isinstance(n,ast.Assign) and any(isinstance(t,ast.Name) and t.id=="session_instructions" for t in n.targets))
    assert isinstance(a.value,ast.BinOp) and isinstance(a.value.op,ast.Add)
    call=a.value.left
    assert isinstance(call,ast.Call) and isinstance(call.func,ast.Attribute) and call.func.attr=="dedent"
    return textwrap.dedent(ast.literal_eval(call.args[0]))

def accumulate(old,new):
    if not new:
        return old
    if new.startswith(old):
        return new
    if old.endswith(new):
        return old
    return old+new

async def probe():
    prompt=actual_prompt(Path("src/agent.py"))
    assert "Stable BACY-10 identity" in prompt
    with wave.open(sys.argv[1],"rb") as w:
        assert w.getnchannels()==1 and w.getsampwidth()==2
        rate=w.getframerate()
        pcm=w.readframes(w.getnframes())
    assert len(pcm)/2/rate<8
    client=genai.Client(api_key=os.environ["GOOGLE_API_KEY"],http_options=types.HttpOptions(api_version="v1beta"))
    hints=types.AudioTranscriptionConfig(language_codes=["en-GB","en-ZA"])
    config=types.LiveConnectConfig(
        response_modalities=["AUDIO"], system_instruction=prompt,
        speech_config=types.SpeechConfig(voice_config=types.VoiceConfig(prebuilt_voice_config=types.PrebuiltVoiceConfig(voice_name="Enceladus"))),
        input_audio_transcription=hints,
        output_audio_transcription=types.AudioTranscriptionConfig(),
        realtime_input_config=types.RealtimeInputConfig(automatic_activity_detection=types.AutomaticActivityDetection(disabled=True)),
        temperature=0.9,
    )
    incoming=outgoing=""
    first_audio=None
    nbytes=0
    completed=False
    async with client.aio.live.connect(model="gemini-3.8-live",config=config) as session:
        await session.send_realtime_input(activity_start=types.ActivityStart())
        for off in range(0,len(pcm),int(rate*2*.1)):
            await session.send_realtime_input(audio=types.Blob(data=pcm[off:off+int(rate*2*.1)],mime_type=f"audio/pcm;rate={rate}"))
            await asyncio.sleep(.1)
        t=time.monotonic()
        await session.send_realtime_input(activity_end=types.ActivityEnd())
        async for message in session.receive():
            c=message.server_content
            if not c:
                continue
            if c.input_transcription:
                incoming=accumulate(incoming,c.input_transcription.text or "")
            if c.output_transcription:
                outgoing=accumulate(outgoing,c.output_transcription.text or "")
            if c.model_turn:
                for p in c.model_turn.parts or []:
                    if p.inline_data and p.inline_data.data:
                        if first_audio is None:
                            first_audio=time.monotonic()-t
                        nbytes+=len(p.inline_data.data)
            if c.turn_complete:
                completed=True
                break
    # Log only generated transcripts of the fixed synthetic question.
    print("SYNTHETIC INPUT:",incoming[:500])
    print("SYNTHETIC REPLY:",outgoing[:1200])
    print("AUDIO_BYTES:",nbytes,"FIRST_AUDIO_SECONDS:",round(first_audio,2) if first_audio is not None else None,"COMPLETE:",completed)
    assert completed and nbytes>0 and len(outgoing.split())>=5,"Incomplete spoken turn"
    assert "god" in incoming.lower() and ("believe" in incoming.lower() or "belief" in incoming.lower()),"Synthetic English input was not transcribed accurately"
    # Detect the exact repetitive disclaimer class the owner reported.
    bad=r"\b(?:as an ai|i (?:do not|don't|cannot|can't) have (?:personal )?(?:beliefs|feelings)|my purpose is to provide information)\b"
    assert not re.search(bad,outgoing,re.I),"Generic disclaimer regression"
    assert "god" in outgoing.lower() or "faith" in outgoing.lower() or "belief" in outgoing.lower(),"Reply missed the question"
    assert re.search(r"^\s*(?:yes|no)\b",outgoing,re.I),"Expected a direct character position, not a neutral answer"
    print("One synthetic English audio turn and direct personality response passed; physical phone and natural accent still require testing.")

if __name__=="__main__":
    try:
        asyncio.run(asyncio.wait_for(probe(),timeout=55))
    except Exception as exc:
        # Provider exceptions can contain connection URLs; avoid dumping them.
        print("Live audio probe failed:",type(exc).__name__)
        sys.exit(1)
