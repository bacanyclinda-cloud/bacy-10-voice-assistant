"""Check the generated candidate's Gemini Live voice without deploying it."""
import ast
import asyncio
import os
from pathlib import Path

from google import genai
from google.genai import types

from bacy10_digital_human import STYLE


def candidate_config(agent_source):
    tree = ast.parse(agent_source)
    realtime = next(
        node for node in ast.walk(tree)
        if isinstance(node, ast.Call)
        and ast.unparse(node.func) == "google.beta.realtime.RealtimeModel"
    )
    values = {keyword.arg: keyword.value for keyword in realtime.keywords}
    return (
        ast.literal_eval(values["model"]),
        ast.literal_eval(values["api_version"]),
        ast.literal_eval(values["voice"].body),
        ast.literal_eval(values["language"]),
    )


async def main():
    model, api_version, voice, locale = candidate_config(
        Path("src/agent.py").read_text(encoding="utf-8"))
    if not os.environ.get("GOOGLE_API_KEY"):
        raise SystemExit("Existing Gemini credential is unavailable to this job.")

    client = genai.Client(api_key=os.environ["GOOGLE_API_KEY"],
                          http_options=types.HttpOptions(api_version=api_version))
    config = types.LiveConnectConfig(
        response_modalities=[types.Modality.AUDIO],
        system_instruction=STYLE,
        speech_config=types.SpeechConfig(
            language_code=locale,
            voice_config=types.VoiceConfig(
                prebuilt_voice_config=types.PrebuiltVoiceConfig(voice_name=voice),
            ),
        ),
    )
    audio_bytes = 0
    complete = False
    async with client.aio.live.connect(model=model, config=config) as session:
        await session.send_realtime_input(
            text="Say this one short line aloud: Maybe we can move the blue box before lunch.")
        async for event in session.receive():
            content = event.server_content
            if not content:
                continue
            for part in content.model_turn.parts if content.model_turn else ():
                blob = part.inline_data
                if blob and blob.data and (blob.mime_type or "").startswith("audio/"):
                    audio_bytes += len(blob.data)
            if content.turn_complete:
                complete = True
                break
    if not complete or audio_bytes <= 1000:
        raise RuntimeError("The candidate voice did not produce a complete audio turn.")
    print(f"Completed audio turn with {model}, {voice}, {locale}. Audio bytes: {audio_bytes}.")


if __name__ == "__main__":
    try:
        asyncio.run(asyncio.wait_for(main(), timeout=45))
    except Exception as error:
        print(f"Gemini candidate probe failed: {type(error).__name__}.")
        raise SystemExit(1) from None
