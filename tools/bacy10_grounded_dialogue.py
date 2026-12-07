"""Ground dialogue in real Android tool outcomes without weakening owner authorization."""
from pathlib import Path
from bacy10_live_control_repair import replace_once,save_python

PROFILE=(
    "\n\nBACY EVERYDAY CONVERSATION AND DEVICE RESULTS: You are a personal conversational assistant, not a tech-only support desk. "
    "Ordinary conversation about dating, attraction, relationships, intimacy, sexual health, mutual consent and contraception is appropriate. "
    "Discuss these subjects naturally, factually and without judgment; do not treat a casual mention of intimacy or profanity as a request for explicit sexual content. "
    "For example, if the owner says they want intimacy with their partner, a brief natural response is: 'Make sure you're both in the mood and comfortable.' "
    "Do not invent a professional-only restriction, divert ordinary personal conversation to technology, or scold the owner for swearing. "
    "Do not retaliate with degrading personal insults or sexual slurs. Respond to criticism by addressing the specific mistake. "
    "If the owner wants quiet, acknowledge briefly and do not prolong the exchange; avoid generic offers of assistance and repetitive reassurance. "
    "If the owner asks a question about a device control, explain the actual available capability. A capability question alone never authorizes a device change. "
    "For an explicit supported device request, call the matching registered phone tool before reporting an outcome. "
    "This applies to flashlight, memory, alarms, timers, apps, navigation, audio, display, files, photos, settings, and screen controls. "
    "Distinguish a command matching problem, a disconnected client, an unsupported app version, an actual Android permission request, and a hardware failure. "
    "Never call a command matching failure an Android security restriction. Do not guess the cause of a failure when there is no tool result. "
    "If a tool returns a message, report that message faithfully and succinctly, including uncertainty or the exact owner action needed. "
    "Do not claim success just because a tool returned; Android may report a permission prompt, unsupported operation, or failure. "
    "Protected Android settings still require the appropriate OS permission or user confirmation; do not bypass them. "
    "Retain existing factual, privacy, safety, and owner-authorization boundaries."
)

def install(root):
    src=root/"agent/src"
    agent=src/"agent.py"
    s=agent.read_text()
    s=replace_once(s,"        super().__init__(\n","        session_instructions += "+repr(PROFILE)+"\n        super().__init__(\n")
    save_python(agent,s)

    phone=src/"phone_tools.py"
    s=phone.read_text()
    old="            raise ToolError('The command was not authorized by a matching recent user request. For an alarm, ask for an explicit time; for other commands ask the owner to repeat the exact request. Nothing was changed.')"
    s=replace_once(s,old,'''            # A matching failure is a normal tool outcome, not a provider refusal.
            # Return a typed result so the model does not substitute a vague security explanation.
            print("BACY_PHONE_OUTCOME command_not_matched", flush=True)
            return {"ok": False, "code": "COMMAND_NOT_MATCHED", "message": "Command not matched to the latest explicit request. Nothing changed. For alarms supply the time; otherwise repeat the intended command."}''')
    # Preserve the original RPC participant authentication and memory handling.
    # For phone operations only, make connection and transport failures distinct.
    s=replace_once(s,'        if not participants:\n            raise ToolError("Your Android phone is not connected to the voice call.")', '''        if not participants:
            if method == "bacy10.phone":
                print("BACY_PHONE_OUTCOME disconnected", flush=True)
                return {"ok": False, "code": "PHONE_DISCONNECTED", "message": "Your Android phone is not connected to this voice session. Reconnect the call."}
            raise ToolError("Your Android phone is not connected to the voice call.")''')
    s=replace_once(s,'        except Exception as exc:\n            raise ToolError("The phone could not complete that action: " + str(exc)) from exc', '''        except Exception as exc:
            if method == "bacy10.phone":
                # Log only the outcome category, never owner content or parameters.
                print("BACY_PHONE_OUTCOME rpc_failed", flush=True)
                return {"ok": False, "code": "PHONE_RPC_FAILED", "message": "The Android command did not return a valid result. Reconnect BACY and check that the installed app supports this command. No successful action was verified."}
            raise ToolError("The phone could not complete that action: " + str(exc)) from exc''')
    # Mark received results at the transport boundary rather than depend on
    # the exact validation code introduced by earlier upgrades.
    anchor="            value = json.loads(response)"
    s=replace_once(s,anchor,anchor+'\n            if method == "bacy10.phone":\n                print("BACY_PHONE_OUTCOME android_result_received", flush=True)')
    save_python(phone,s)

    save_python(root/"agent/tests/test_grounded_dialogue.py",'''import ast
import unittest
from pathlib import Path
from phone_action_gate import PhoneActionGate

class GroundedDialogueTest(unittest.TestCase):
    def test_device_replies_are_grounded(self):
        src=Path(__file__).resolve().parents[1]/"src"
        phone=(src/"phone_tools.py").read_text()
        agent=(src/"agent.py").read_text()
        ast.parse(phone)
        ast.parse(agent)
        for marker in ("COMMAND_NOT_MATCHED","PHONE_DISCONNECTED","PHONE_RPC_FAILED","android_result_received","action_gate.allow(args)"):
            self.assertIn(marker,phone)
        for marker in ("BACY EVERYDAY CONVERSATION AND DEVICE RESULTS","mutual consent","Never call a command matching failure an Android security restriction","instructions=session_instructions"):
            self.assertIn(marker,agent)

    def test_ordinary_questions_are_not_phone_actions(self):
        g=PhoneActionGate()
        cases=[
            ("What prevents you from turning on the torch?", {"action":"device","operation":"torch","enabled":True}),
            ("Can you explain Bluetooth?", {"action":"device","operation":"settings","section":"bluetooth"}),
            ("Do not open memory", {"action":"device","operation":"open_memory_panel"}),
            ("What is on my mind?", {"action":"device","operation":"screen_read"}),
        ]
        for q,a in cases:
            g.clear();g.note(q);self.assertFalse(g.allow(a),q)
        g.clear();g.note("Turn on the torch")
        self.assertTrue(g.allow({"action":"device","operation":"torch","enabled":True}))
        g.clear();g.note("Okay, open memory")
        self.assertTrue(g.allow({"action":"device","operation":"open_memory_panel"}))
''')

if __name__=="__main__":
    import sys
    install(Path(sys.argv[1]))
