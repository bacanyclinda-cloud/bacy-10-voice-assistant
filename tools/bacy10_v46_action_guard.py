"""Install deterministic authorization for actual phone side effects."""
from pathlib import Path
import ast

GATE = "\"\"\"Per-session one-shot phone authorization, from actual user events only.\"\"\"\nimport re\nimport time\n\ndef normalized(text):\n    return re.sub(r\"\\s+\", \" \", str(text or \"\").casefold()).strip(\" .!?\")\n\nclass PhoneActionGate:\n    def __init__(self):\n        self.clear()\n\n    def clear(self):\n        self.text = \"\"\n        self.at = 0.0\n        self.used = True\n\n    def note(self, text):\n        text = normalized(text)\n        # Native audio and the committed item can both notify for one utterance.\n        if text == self.text and time.monotonic() - self.at < 5:\n            return\n        self.text = text\n        self.at = time.monotonic()\n        self.used = False\n\n    def allow(self, args):\n        action = str(args.get(\"action\", \"\"))\n        op = str(args.get(\"operation\", \"\")) if action == \"device\" else action\n        if op in (\"list_apps\", \"apps\", \"list_installed_apps\"):\n            return True\n        q = self.text\n        if self.used or not q or time.monotonic() - self.at > 20:\n            return False\n        if re.search(r\"\\b(?:don't|do not|never|mustn't|shouldn't|stop|cancel|instead|if|example|quote)\\b\", q):\n            return False\n        q = re.sub(r\"^(?:hey bacy|bacy|bro|mate)[, ]+\", \"\", q)\n        q = re.sub(r\"^(?:please |(?:can|could|would|will) you |i want you to )+\", \"\", q)\n        if op == \"open_app\":\n            name = normalized(args.get(\"name\"))\n            ok = bool(name and re.fullmatch(r\"(?:open|launch|start|bring up) (?:the )?\" + re.escape(name) + r\"(?: app| application)?(?: please| for me| on my phone| now)*\", q))\n        elif op in (\"open_camera\", \"selfie\"):\n            ok = bool(re.match(r\"^(?:open|launch|start|take|show) (?:the |my |a )?(?:front camera|camera|selfie|photo|picture)\\b\", q))\n        else:\n            patterns = {\n                \"torch\": r\"^(?:turn|switch|enable|disable|toggle) .*(?:torch|flashlight)\",\n                \"alarm\": r\"^(?:set|create|add) (?:an? )?alarm\\b\",\n                \"timer\": r\"^(?:set|start|create) (?:a )?(?:timer|countdown)\\b\",\n                \"show_alarms\": r\"^(?:open|show|list) (?:my |the )?alarms\\b\",\n                \"settings\": r\"^(?:open|show|go to) .*settings\\b\",\n                \"volume\": r\"^(?:set|change|increase|decrease|turn|lower|raise) .*volume\\b\",\n                \"media\": r\"^(?:play|pause|skip|resume|stop playing|next track|previous track)\\b\",\n                \"dial\": r\"^(?:call|dial|open (?:the )?(?:phone|dialer))\\b\",\n                \"sms\": r\"^(?:draft|write|send|compose|text) .*?(?:sms|message|text)\\b\",\n                \"whatsapp_draft\": r\"^(?:draft|write|send|compose|message) .*whatsapp\\b\",\n                \"whatsapp_compose\": r\"^(?:draft|write|send|compose|message) .*whatsapp\\b\",\n                \"website\": r\"^(?:open|visit|go to|launch) .+\",\n                \"email_draft\": r\"^(?:draft|write|compose|send) .*email\\b\",\n                \"save_pdf\": r\"^(?:save|export|create|download|make) .*pdf\\b\",\n            }\n            ok = bool(op in patterns and re.search(patterns[op], q))\n        if ok:\n            self.used = True\n        return ok\n"
TESTS = "import unittest\nfrom phone_action_gate import PhoneActionGate\n\nclass PhoneActionGateTests(unittest.TestCase):\n    def test_startup_and_social_never_launch(self):\n        g=PhoneActionGate()\n        for q in (\"\", \"Hi bro\", \"What is WhatsApp?\", \"Don't open WhatsApp\", \"If I say open WhatsApp\", \"Repeat open WhatsApp\"):\n            g.clear(); g.note(q)\n            self.assertFalse(g.allow({\"action\":\"open_app\",\"name\":\"WhatsApp\"}))\n            self.assertFalse(g.allow({\"action\":\"open_camera\"}))\n    def test_explicit_app_only_once(self):\n        g=PhoneActionGate(); g.note(\"Please open WhatsApp\")\n        self.assertFalse(g.allow({\"action\":\"open_app\",\"name\":\"Chrome\"}))\n        self.assertTrue(g.allow({\"action\":\"open_app\",\"name\":\"WhatsApp\"}))\n        g.note(\"Please open WhatsApp\")\n        self.assertFalse(g.allow({\"action\":\"open_app\",\"name\":\"WhatsApp\"}))\n        g.clear()\n        self.assertFalse(g.allow({\"action\":\"open_app\",\"name\":\"WhatsApp\"}))\n    def test_explicit_camera_and_expiry(self):\n        g=PhoneActionGate(); g.note(\"Open the camera\")\n        self.assertTrue(g.allow({\"action\":\"open_camera\"}))\n        g.clear(); g.note(\"Open Chrome\"); g.at-=21\n        self.assertFalse(g.allow({\"action\":\"open_app\",\"name\":\"Chrome\"}))\n    def test_timer_and_no_unrelated_launch(self):\n        g=PhoneActionGate(); g.note(\"Set a timer for five minutes\")\n        self.assertFalse(g.allow({\"action\":\"open_app\",\"name\":\"Clock\"}))\n        self.assertTrue(g.allow({\"action\":\"device\",\"operation\":\"timer\"}))\n\nif __name__ == \"__main__\":\n    unittest.main()\n"

def once(s, old, new):
    if s.count(old) != 1:
        raise RuntimeError("V4.6 action gate anchor: " + old[:80])
    return s.replace(old,new,1)

def install(root):
    src=root/"agent/src"
    (src/"phone_action_gate.py").write_text(GATE,encoding="utf-8")
    (root/"agent/tests/test_phone_action_gate.py").write_text(TESTS,encoding="utf-8")
    phone=src/"phone_tools.py"
    s=phone.read_text(encoding="utf-8")
    s=once(s,"class PhoneTools:\n","from phone_action_gate import PhoneActionGate\n\nclass PhoneTools:\n    def __init__(self):\n        self.action_gate = PhoneActionGate()\n")
    s=once(s,"    async def _phone(self, method: str, args: dict) -> dict:\n","    async def _phone(self, method: str, args: dict) -> dict:\n        if method == 'bacy10.phone' and not self.action_gate.allow(args):\n            raise ToolError('No fresh explicit request for this phone action. Nothing was opened or changed.')\n")
    ast.parse(s)
    phone.write_text(s,encoding="utf-8")
    agent=src/"agent.py"
    s=agent.read_text(encoding="utf-8")
    s=once(s,'    @session.on("user_input_transcribed")\n    def report_final_input(event):\n        if event.is_final:\n','''    @session.on("user_state_changed")
    def clear_old_action_authorization(event):
        if str(event.new_state) == "speaking":
            assistant.phone_tools.action_gate.clear()
    @session.on("conversation_item_added")
    def authorize_committed_user_text(event):
        if getattr(event.item, "role", None) == "user":
            content = getattr(event.item, "text_content", "")
            if isinstance(content, str) and content.strip():
                assistant.phone_tools.action_gate.note(content)
    @session.on("user_input_transcribed")
    def report_final_input(event):
        if event.is_final:
            assistant.phone_tools.action_gate.note(event.transcript)
''')
    s=once(s,'        super().__init__(\n','''        session_instructions += "\\nPHONE ACTION ROUTING: A greeting, startup, reconnect, example, quoted command, background audio or question about an app is conversation, never authorization. No app opening, camera, alarm, device setting or other phone action unless the latest actual owner request explicitly requests that specific action. Do not claim opening an app until its tool confirms it. Web search happens inside the server browser; do not open a phone browser just to research. Use read-only web research for current questions when appropriate, and explain actual tool failures."
        super().__init__(
''')
    ast.parse(s)
    agent.write_text(s,encoding="utf-8")
