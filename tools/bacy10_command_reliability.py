"""Fix observed live command failures while retaining one-shot authorization."""
from pathlib import Path
from bacy10_live_control_repair import replace_once, save_python

def install_agent(root):
    gate=root/"agent/src/phone_action_gate.py"
    s=gate.read_text()
    s=replace_once(s,"        self.clear()\n\n    def clear(self):","        self.pending_alarm_at = 0.0\n        self.clear()\n\n    def clear(self):")
    s=replace_once(s,'        text = normalized(text)\n        # Native audio',r'''        text = normalized(text)
        text = re.sub(r"^(?:(?:open okay[ ,]+(?=set (?:up )?(?:an? )?alarm\b))|(?:okay|ok|right|i said|alright)[, ]+)+", "", text)
        # Only an exact alarm request may authorize an immediately following
        # explicit time answer. Any unrelated committed utterance cancels it.
        alarm_start = bool(re.fullmatch(r"(?:set(?: up)?|create|add) (?:an? )?alarm(?: please| for me)?", text))
        time_answer = re.fullmatch(r"(?:for |at )?([0-9]{1,2})(?::([0-9]{2}))?(?:\s*(am|pm))?", text)
        if alarm_start:
            self.pending_alarm_at = time.monotonic()
        elif time_answer and self.pending_alarm_at and time.monotonic()-self.pending_alarm_at < 25:
            text = "set an alarm for " + text.removeprefix("for ").removeprefix("at ")
        else:
            self.pending_alarm_at = 0.0
        # Native audio''')
    # Keep the established deduplication and cancellation checks.
    s=replace_once(s,'        if op == "open_app":',r'''        if op == "alarm":
            # Reject inferred times. The prior incomplete request only sets a
            # pending clarification; it is never itself sufficient to act.
            match=re.fullmatch(r"(?:set(?: up)?|create|add) (?:an? )?alarm (?:for |at )?([0-9]{1,2})(?::([0-9]{2}))?(?:\s*(am|pm))?(?: please| for me| now)?",q)
            if match:
                hour=int(match[1]); minute=int(match[2] or "0")
                if match[3]:
                    if not 1<=hour<=12: return False
                    hour=hour%12+(12 if match[3]=="pm" else 0)
                ok=0<=hour<=23 and 0<=minute<=59 and args.get("hour")==hour and args.get("minute")==minute
            else:
                ok=False
            if ok:
                self.pending_alarm_at=0.0
        elif op == "torch":
            q=re.sub(r"\b(?:tourch|turch|flash light)\b","torch",q)
            turn=re.fullmatch(r"(?:turn|switch) (on|off) (?:my |the )?(?:torch|flashlight)(?: please| for me| now)?",q)
            if not turn:
                turn=re.fullmatch(r"(?:turn|switch) (?:my |the )?(?:torch|flashlight) (on|off)(?: please| for me| now)?",q)
            if not turn:
                turn=re.fullmatch(r"(?:my |the )?(?:torch|flashlight) (on|off)(?: please| now)?",q)
            if not turn:
                turn=re.fullmatch(r"(?:put|switch|turn) (?:my |the )?(?:torch|flashlight) (on|off)(?: please| now)?",q)
            ok=bool(turn and type(args.get("enabled")) is bool and args["enabled"]==(turn[1]=="on"))
        elif op == "open_app":''')
    # Correct the former test that allowed inventing an alarm time.
    t=root/"agent/tests/test_live_control_repair.py"
    ts=t.read_text()
    ts=replace_once(ts,'("Set up an alarm", {"operation":"alarm","hour":7,"minute":0})','("Set up an alarm for 7:00", {"operation":"alarm","hour":7,"minute":0})')
    save_python(t,ts)
    save_python(gate,s)
    phone=root/"agent/src/phone_tools.py"
    s=phone.read_text()
    s=replace_once(s,'No fresh explicit request for this phone action. Nothing was opened or changed.','The command was not authorized by a matching recent user request. For an alarm, ask for an explicit time; for other commands ask the owner to repeat the exact request. Nothing was changed.')
    save_python(phone,s)
    agent=root/"agent/src/agent.py"
    s=agent.read_text()
    s=replace_once(s,"        super().__init__(\n","        session_instructions += "+repr("\nBACY command reliability: An incomplete alarm request must be followed by a specific time. Ask what time, then use the actual time answer, never invent it. Acknowledge Android permission failures accurately; if the camera permission is missing for the torch, ask the owner to grant it for this BACY installation. A previous denial is not a permanent restriction: attempt a fresh tool call on a fresh request. For 'okay open memory' use open_my_memory_panel. Flashlight control is a supported ordinary Android operation, not a prohibited system modification. Use set_phone_torch for explicit on/off requests including torch, flashlight, tourch and flash light. Never invent a security restriction. Explain the actual tool result; if the command parser did not match, say that rather than blaming Android. Do not claim a permission is missing unless an actual tool response reports it. If the transcript is clearly garbled or a language fragment without a coherent request, do not answer a fabricated question or switch language automatically.")+"\n        super().__init__(\n")
    save_python(agent,s)
    save_python(root/"agent/tests/test_command_reliability.py",'''import unittest
from phone_action_gate import PhoneActionGate
class CommandReliabilityTest(unittest.TestCase):
    def test_screenshot_phrases(self):
        g=PhoneActionGate()
        alarm={"action":"device","operation":"alarm","hour":7,"minute":0}
        g.note("Open Okay, set up an alarm.")
        self.assertFalse(g.allow(alarm))
        g.clear()
        g.note("for 7:00")
        self.assertFalse(g.allow(dict(alarm,hour=8)))
        self.assertTrue(g.allow(alarm))
        self.assertFalse(g.allow(alarm))
        for q,enabled in [("Turn off my torch.",False),("Okay, switch off the torch.",False),("I said turn off the torch.",False),("Turn my flashlight on",True),("Turn on tourch",True),("Torch off",False)]:
            g.clear();g.note(q)
            a={"action":"device","operation":"torch","enabled":enabled}
            self.assertFalse(g.allow(dict(a,enabled=not enabled)))
            self.assertTrue(g.allow(a),q)
        g.clear();g.note("Okay, open memory.")
        self.assertTrue(g.allow({"action":"device","operation":"open_memory_panel"}))
    def test_no_alarm_without_context(self):
        a={"action":"device","operation":"alarm","hour":7,"minute":0}
        g=PhoneActionGate()
        g.note("for 7:00");self.assertFalse(g.allow(a))
        g.note("set an alarm");g.note("what is the weather");g.note("for 7:00")
        self.assertFalse(g.allow(a))
        g.note("set an alarm");g.pending_alarm_at-=26;g.note("for 7:00")
        self.assertFalse(g.allow(a))
        g.note("do not turn off the torch")
        self.assertFalse(g.allow({"action":"device","operation":"torch","enabled":False}))
''')

def apply(root):
    # Keep one persistent memory callback, so the orb cannot replace the
    # shell's working navigation route during a live conversation.
    mobile=root/"mobile"
    ctrl=mobile/"lib/controllers/app_ctrl.dart"
    s=ctrl.read_text()
    s=replace_once(s,"              final open = bacyOpenMemoryPanel;","              final open = bacyOpenMemoryPanel;")
    # Prefer the callback already used by the local Memory button.
    s="import '../support/bacy_phone_command.dart';\n"+s
    s=replace_once(s,"              final open = bacyOpenMemoryPanel;","              final open = BacyPhoneCommand.openMemoryPanel ?? bacyOpenMemoryPanel;")
    ctrl.write_text(s)
    native=next(mobile.glob("android/app/src/main/kotlin/**/MainActivity.kt"))
    s=native.read_text()
    start=s.index('                                "torch" -> {')
    stop=s.index('                                "alarm" -> {',start)
    if 'camera.setTorchMode(flash, on)' not in s[start:stop]:
        raise RuntimeError("Unexpected torch implementation")
    s=s[:start]+r'''                                "torch" -> {
                                    val on=call.argument<Boolean>("enabled") ?: throw IllegalArgumentException("Specify flashlight on or off.")
                                    try {
                                        val camera=getSystemService(android.content.Context.CAMERA_SERVICE) as android.hardware.camera2.CameraManager
                                        val flash=camera.cameraIdList.firstOrNull {
                                            camera.getCameraCharacteristics(it).get(android.hardware.camera2.CameraCharacteristics.FLASH_INFO_AVAILABLE)==true
                                        }
                                        if(flash==null) "No available flashlight on this phone."
                                        else {
                                            camera.setTorchMode(flash,on)
                                            if(on) "Android accepted flashlight on." else "Android accepted flashlight off."
                                        }
                                    } catch(e: SecurityException) {
                                        if(checkSelfPermission(android.Manifest.permission.CAMERA)!=android.content.pm.PackageManager.PERMISSION_GRANTED) {
                                            val prefs=getSharedPreferences("bacy_torch_permission", MODE_PRIVATE)
                                            if(!prefs.getBoolean("asked",false)||shouldShowRequestPermissionRationale(android.Manifest.permission.CAMERA)){
                                                prefs.edit().putBoolean("asked",true).apply()
                                                requestPermissions(arrayOf(android.Manifest.permission.CAMERA),3123)
                                                "Android requires camera permission on this device. Approve its prompt, then repeat your torch command."
                                            }else{
                                                startActivity(Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,android.net.Uri.parse("package:"+packageName)))
                                                "Android denied flashlight access. Review Permissions > Camera for this BACY installation and retry."
                                            }
                                        }else "Android refused flashlight access despite granted camera permission. Check the device camera privacy setting."
                                    } catch(e: android.hardware.camera2.CameraAccessException) {
                                        when(e.reason) {
                                            android.hardware.camera2.CameraAccessException.CAMERA_IN_USE, android.hardware.camera2.CameraAccessException.MAX_CAMERAS_IN_USE -> "Flashlight unavailable because camera resources are busy. Close camera/video input and retry."
                                            android.hardware.camera2.CameraAccessException.CAMERA_DISABLED -> "Android disabled camera hardware access. Check device policy or privacy settings."
                                            else -> "Android could not access flashlight hardware. Camera service reason: "+e.reason
                                        }
                                    }
                                }
'''+s[stop:]
    native.write_text(s)
    manifest=mobile/"android/app/src/main/AndroidManifest.xml"
    s=manifest.read_text()
    if 'android:name="android.permission.CAMERA"' not in s:
        s=replace_once(s,"</manifest>",'    <uses-permission android:name="android.permission.CAMERA" />\n</manifest>')
    manifest.write_text(s)
    shell=mobile/"lib/support/bacy_engine_shell.dart"
    s=shell.read_text()
    s=replace_once(s,"    if(!mounted||memoryOpen)return false;","    if(!mounted)return false;\n    if(memoryOpen)return true;")
    shell.write_text(s)

if __name__=="__main__":
    import sys
    root=Path(sys.argv[1])
    if len(sys.argv)>2 and sys.argv[2]=="agent":install_agent(root)
    else:apply(root)
