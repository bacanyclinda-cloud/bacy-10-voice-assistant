"""Bounded real Gemini audio smoke test. No phone audio or memory is sent."""
import asyncio
import audioop
import io
import os
import re
import subprocess
import sys
import time
import wave
from pathlib import Path

from google import genai
from google.genai import types
sys.path.insert(0,str(Path.cwd()/"src"))
from bacy_runtime_identity import RUNTIME_IDENTITY

async def main():
    question="Do you believe in God?"
    wav=subprocess.check_output(["espeak-ng","-v","en-za","-s","155","--stdout",question])
    with wave.open(io.BytesIO(wav),"rb") as w:
        assert w.getnchannels()==1 and w.getsampwidth()==2
        pcm=audioop.ratecv(w.readframes(w.getnframes()),2,1,w.getframerate(),16000,None)[0]
    key=os.environ.get("GOOGLE_API_KEY")
    if not key:
        raise RuntimeError("Existing Google API credential is missing")
    client=genai.Client(api_key=key,http_options=types.HttpOptions(api_version="v1beta"))
    cfg=types.LiveConnectConfig(
        response_modalities=["AUDIO"],
        system_instruction=RUNTIME_IDENTITY,
        speech_config=types.SpeechConfig(voice_config=types.VoiceConfig(
            prebuilt_voice_config=types.PrebuiltVoiceConfig(voice_name="Enceladus"))),
        input_audio_transcription=types.AudioTranscriptionConfig(language_codes=["en-ZA"]),
        output_audio_transcription=types.AudioTranscriptionConfig(),
        temperature=0.9,
        realtime_input_config=types.RealtimeInputConfig(
            automatic_activity_detection=types.AutomaticActivityDetection(
                disabled=False,start_of_speech_sensitivity=types.StartSensitivity.START_SENSITIVITY_LOW,
                end_of_speech_sensitivity=types.EndSensitivity.END_SENSITIVITY_LOW,
                prefix_padding_ms=300,silence_duration_ms=750)))
    inputs=[]; outputs=[]; audio_bytes=0; complete=False; first_audio=None; sent_at=None
    async with client.aio.live.connect(model="gemini-3.8-live",config=cfg) as live:
        async def send():
            nonlocal sent_at
            for i in range(0,len(pcm),1280):
                await live.send_realtime_input(audio=types.Blob(data=pcm[i:i+1280],mime_type="audio/pcm;rate=16000"))
                await asyncio.sleep(.04)
            sent_at=time.monotonic()
            for _ in range(25):
                await live.send_realtime_input(audio=types.Blob(data=bytes(1280),mime_type="audio/pcm;rate=16000"))
                await asyncio.sleep(.04)
            await live.send_realtime_input(audio_stream_end=True)
        async def receive():
            nonlocal audio_bytes,complete,first_audio
            async for message in live.receive():
                sc=message.server_content
                if not sc:
                    continue
                if sc.input_transcription and sc.input_transcription.text:
                    inputs.append(sc.input_transcription.text)
                if sc.output_transcription and sc.output_transcription.text:
                    outputs.append(sc.output_transcription.text)
                if sc.model_turn:
                    for part in sc.model_turn.parts or []:
                        if part.inline_data and part.inline_data.data:
                            audio_bytes+=len(part.inline_data.data)
                            if first_audio is None: first_audio=time.monotonic()
                if sc.turn_complete:
                    complete=True
                    return
        await asyncio.gather(send(),receive())
    heard="".join(inputs).strip()
    answer="".join(outputs).strip()
    print("Synthetic English input transcript:",repr(heard))
    print("Provider output transcript:",repr(answer))
    print("Audio bytes:",audio_bytes,"turn complete:",complete)
    if first_audio is not None and sent_at is not None:
        print("First audio after synthetic speech end (s):",round(first_audio-sent_at,2))
    assert complete and audio_bytes>1000, "Missing completed audio response"
    assert "god" in heard.lower() and ("believ" in heard.lower() or "faith" in heard.lower()), "English transcription did not preserve question"
    assert len(answer.split())>=12 and "god" in answer.lower(), "Missing substantive answer"
    # Do not force a religious viewpoint. Reject only the canned introductory
    # answer that failed the owner's actual acceptance test.
    assert not re.match(r"^\W*(?:as an ai\b|i (?:do not|don't) have personal beliefs\b|my purpose is to provide information\b)",answer,re.I), "Generic introduction still present"
    print("Synthetic real-provider speech and personality smoke test passed.")
if __name__=="__main__":
    asyncio.run(asyncio.wait_for(main(),timeout=45))
