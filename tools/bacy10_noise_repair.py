"""Conservative speech detection tuning on the original Gemini Live voice path."""
import ast
from pathlib import Path

def once(s,a,b):
    if s.count(a)!=1:
        raise RuntimeError("Noise repair anchor missing or ambiguous: "+a[:100])
    return s.replace(a,b,1)

def apply(root):
    path=root/"agent/src/agent.py"
    s=path.read_text()
    # More evidence of actual speech before opening a turn; retain the
    # existing buffered pre-roll, microphone echo cancellation and Gemini guard.
    s=once(s,"min_speech_duration=0.25, min_silence_duration=0.85, prefix_padding_duration=0.5, activation_threshold=0.4",
             "min_speech_duration=0.45, min_silence_duration=1.0, prefix_padding_duration=0.65, activation_threshold=0.65")
    s=once(s,'"min_duration": 0.9, "resume_false_interruption": True',
             '"min_duration": 1.25, "resume_false_interruption": True')
    s=once(s,'endpointing={"min_delay": 0.6, "max_delay": 3.0}',
             'endpointing={"min_delay": 0.8, "max_delay": 3.0}')
    s=once(s,"        super().__init__(\n","        session_instructions += "+repr(
        "\nBACY NOISY ENVIRONMENT PROFILE: Default to natural South African English. "
        "Do not switch language merely because of a fragment, ambient speech, a noise or a garbled transcription. "
        "Only switch when the owner clearly speaks or requests a different language. "
        "When the audio is ambiguous or unrelated to the active conversation, do not invent an utterance, topic or action. "
        "Continue the current answer when possible; if there is a credible but unclear direct question, ask a brief clarification in English. "
        "A genuine clear interruption such as stop or wait takes priority. Never execute a device action based on background conversation, inferred words or a partial transcript. "
        "The audio runtime controls actual interruption timing; do not claim you can perfectly separate the owner's voice from background speech."
    )+"\n        super().__init__(\n")
    ast.parse(s)
    path.write_text(s)
    test=root/"agent/tests/test_noise_repair_config.py"
    test.write_text('''import unittest
from pathlib import Path
class NoiseConfigTest(unittest.TestCase):
    def test_tuning_keeps_existing_voice_and_guards(self):
        s=(Path(__file__).resolve().parents[1]/"src/agent.py").read_text()
        for needle in ("activation_threshold=0.65","min_speech_duration=0.45",
                       '"min_duration": 1.25','"resume_false_interruption": True',
                       "BACY NOISY ENVIRONMENT PROFILE","verified_speech_started",
                       "preroll","action_gate","restore_cloud_memory"):
            self.assertIn(needle,s)
''')

if __name__=="__main__":
    import sys
    apply(Path(sys.argv[1]))
