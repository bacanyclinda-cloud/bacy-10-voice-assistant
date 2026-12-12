"""Add extended control RPCs without replacing the existing V4 phone tools."""
from pathlib import Path
import sys

root = Path(sys.argv[1])
src = root / "src"
tools = src / "phone_tools.py"
methods = r'''
    @function_tool()
    async def android_control(self, context: RunContext, control: str, target: str = "", value: int = -1, label: str = "", days: str = "") -> str:
        """Use the owner's BACY 10 Controls Android app. One action per call. Return actual result.

        Args:
            control: Exact operation name. Use battery, ring_status, volume_levels, volume_up, volume_down, mute, unmute, volume_percent, volume_level, brightness, brightness_set, brightness_up, brightness_down, adaptive, rotate, dnd, settings, mobile_data, lock, screenshot, power_menu, photo, selfie, video, clock, clock_snooze, clock_dismiss, call, speaker, video_call, send_sms, notifications, reply, seek, replay, music, identify, routine, home, workout, health or widget.
            target: Volume stream media/ring/notification/alarm or blank for active stream. For settings choose storage/night/dark/display/data/wifi/bluetooth/airplane/nfc/battery/accessibility/location/sound. For calls use a number or exact name. For send_sms use the exact recipient number. For notifications use a unique sender or app fragment. For mobile_data optionally use a package fragment. For workout use start/pause/resume/stop. Health uses steps or heart. Clock target is alarm_set, alarm_after, alarm_list, alarm_edit, alarm_rename, alarm_enable, alarm_disable, alarm_snooze, alarm_dismiss, alarm_delete, alarm_clear, timer_set, timer_list, timer_pause, timer_resume, timer_add, timer_delete, timer_clear, watch_start, watch_read, watch_pause, watch_stop or watch_reset.
            value: Integer percent, native volume level, 1 on or 0 off for adaptive/rotate/dnd, camera countdown seconds, signed seek seconds, clock_snooze minutes, or clock argument. For alarm_set and alarm_edit send minutes since local midnight (07:30 is 450). For timer_set, timer_add, alarm_snooze and alarm_after use duration in seconds.
            label: Unique BACY alarm/timer name (old|new for rename), widget caption, workout activity e.g. running, notification reply, SMS content under 500 characters, music query, routine or home request.
            days: Recurring alarm weekdays as comma-separated digits Monday 1 through Sunday 7.
        """
        result = await self._phone("bacy10.phone", {
            "action":"device", "operation":"extended", "control":control.strip().lower(),
            "target":target, "value":value, "label":label, "days":days
        })
        message = str(result.get("message") or "No result from phone.")
        if "not supported on this device" in message or "Unsupported phone action" in message:
            return "Extended control unavailable in this app. Use the original phone tools if suitable or open BACY 10 Controls."
        return message
'''
guide = """# Using Android Controls
- Use android_control for extended phone requests. Prefer it for actual calls, timed photographs, BACY-managed alarms and timers, playback search, health and volume changes. For workouts, camera, lock, power, communications and home devices require an explicit owner request. For a combined request, perform each supported action in order. Wait for each result, report any incomplete ones and pause for required permission or confirmation. Do not report success merely because an app opened.
- Distinguish BACY clock entries from the system Clock. Prefer BACY clock for new alarms and timers, assign different labels, list before editing. For external alarms use show_phone_alarms, clock_snooze or clock_dismiss and ask for system review. For external timers open Clock. Stop a BACY timer via timer_delete. Never remove unrelated entries. Report manual confirmation accurately.
- For Wi-Fi, Bluetooth, airplane mode, battery saver, NFC, dark mode and Night Light open the matching settings and name the remaining switch. If night settings are absent open Display. For power off or reboot use power_menu. The owner completes those system actions. Keep the existing flashlight, app, URL, messaging draft, screen and media transport tools. For an explicit SMS send request use send_sms once with the exact number and message. The owner confirms on screen. If unavailable use a draft. No automatic retries or delivery claims. For RCS or chat the owner sends drafts. For new calls use call, speaker or video_call and the local confirmation prompt. Only use notification content on the device.
- Summarise, translate or answer questions from permitted visible screen text or a screen share requested by the owner. For a requested cross-app task inspect the current screen anew between steps. Use exact visible labels, avoid guessing or repeating failed taps, and leave private or irreversible confirmation steps to the owner. For workouts use the supported fitness intent, then the requested app if unavailable. For home and routines use the connected assistant or open the named app. Let the owner verify physical device changes. Never claim a change without a result.
"""
anchor = '            self.set_phone_torch,'
old = tools.read_text()
assert old.count(anchor) == 1
new = old.replace(anchor, anchor+'\n            self.android_control,') + '\n' + methods
compile(new, str(tools), 'exec')
tools.write_text(new)
for file in (src / "agent.py",src / "prompts.py"):
    old=file.read_text()
    marker="# Owner-first boundaries"
    assert old.count(marker)==1
    indent=old.split(marker)[0].splitlines()[-1]
    if indent.strip(): indent=""
    new=old.replace(marker,guide.replace("\n","\n"+indent)+marker)
    compile(new,str(file),"exec")
    file.write_text(new)

(root / "tests/test_controls.py").write_text("""
import ast,asyncio
from pathlib import Path
from types import SimpleNamespace

def test_extended_rpc():
    tree=ast.parse(Path('src/phone_tools.py').read_text())
    fn,=[n for n in ast.walk(tree) if isinstance(n,ast.AsyncFunctionDef) and n.name=='android_control']
    fn.decorator_list=[]
    scope={'RunContext':object}
    exec(compile(ast.Module(body=[fn],type_ignores=[]),'rpc','exec'),scope)
    async def rpc(method,data):
        assert method=='bacy10.phone'
        assert data==dict(action='device',operation='extended',control='clock',target='alarm_set',value=450,label='Work',days='1,3')
        return {'message':'scheduled'}
    assert asyncio.run(scope['android_control'](SimpleNamespace(_phone=rpc),None,'clock','alarm_set',450,'Work','1,3'))=='scheduled'
""")
