"""BACY additional native device controls and exact owner-command routing."""
from pathlib import Path
from bacy10_live_control_repair import replace_once, save_python

NATIVE = r'''
                                "audio_status" -> {
                                    val a=getSystemService(android.content.Context.AUDIO_SERVICE) as android.media.AudioManager
                                    val streams=listOf("media" to android.media.AudioManager.STREAM_MUSIC,"notifications" to android.media.AudioManager.STREAM_NOTIFICATION,"ring" to android.media.AudioManager.STREAM_RING,"alarm" to android.media.AudioManager.STREAM_ALARM)
                                    val levels=streams.joinToString("; "){(label,id)->label+": "+(100*a.getStreamVolume(id)/a.getStreamMaxVolume(id).coerceAtLeast(1))+"%"}
                                    val devices=a.getDevices(android.media.AudioManager.GET_DEVICES_OUTPUTS).joinToString(", "){it.productName.toString().take(60)}
                                    levels+"; available audio output devices (not necessarily active): "+devices.take(500)
                                }
                                "audio_adjust" -> {
                                    val a=getSystemService(android.content.Context.AUDIO_SERVICE) as android.media.AudioManager
                                    val stream=when(call.argument<String>("stream")){
                                        "media"->android.media.AudioManager.STREAM_MUSIC
                                        "notifications"->android.media.AudioManager.STREAM_NOTIFICATION
                                        "ring"->android.media.AudioManager.STREAM_RING
                                        "alarm"->android.media.AudioManager.STREAM_ALARM
                                        else->-1
                                    }
                                    val value=call.argument<String>("value").orEmpty()
                                    val max=if(stream>=0)a.getStreamMaxVolume(stream) else 0
                                    val p=value.toIntOrNull()
                                    if(stream<0 || max<=0 || (value!="up" && value!="down" && (p==null || p !in 0..100))) "Specify a valid audio stream and level."
                                    else {
                                        val previous=a.getStreamVolume(stream)
                                        val requested=when(value){"up"->(previous+1).coerceAtMost(max);"down"->(previous-1).coerceAtLeast(0);else->kotlin.math.round(max*(p!!/100.0)).toInt()}
                                        a.setStreamVolume(stream,requested,android.media.AudioManager.FLAG_SHOW_UI)
                                        "Android reports "+call.argument<String>("stream")+" volume "+(100*a.getStreamVolume(stream)/max)+"%. Hardware volume steps may round the requested level."
                                    }
                                }
                                "display_status" -> {
                                    val brightness=android.provider.Settings.System.getInt(contentResolver,android.provider.Settings.System.SCREEN_BRIGHTNESS,-1)
                                    val mode=android.provider.Settings.System.getInt(contentResolver,android.provider.Settings.System.SCREEN_BRIGHTNESS_MODE,-1)
                                    val timeout=android.provider.Settings.System.getInt(contentResolver,android.provider.Settings.System.SCREEN_OFF_TIMEOUT,-1)
                                    "Brightness setting: "+(if(brightness<0)"unavailable" else (brightness.coerceIn(0,255)*100/255).toString()+"%")+"; adaptive brightness: "+(mode==1)+"; screen timeout: "+(if(timeout<0)"unavailable" else (timeout/1000).toString()+" seconds")
                                }
                                "display_adjust" -> {
                                    val kind=call.argument<String>("kind").orEmpty()
                                    val value=call.argument<String>("value").orEmpty().toIntOrNull()
                                    if(value==null || (kind=="brightness" && value !in 0..100) || (kind=="timeout" && value !in 15..1800) || kind !in setOf("brightness","timeout")) "Choose brightness 0-100% or timeout 15-1800 seconds."
                                    else if(!android.provider.Settings.System.canWrite(this)){
                                        startActivity(Intent(android.provider.Settings.ACTION_MANAGE_WRITE_SETTINGS,android.net.Uri.parse("package:"+packageName)))
                                        "Android requires Modify system settings permission. Review it and repeat your command."
                                    } else if(kind=="brightness"){
                                        if(android.provider.Settings.System.getInt(contentResolver,android.provider.Settings.System.SCREEN_BRIGHTNESS_MODE,0)==1){
                                            startActivity(Intent(android.provider.Settings.ACTION_DISPLAY_SETTINGS))
                                            "Adaptive brightness is active. Review display settings before setting a fixed level."
                                        }else{
                                            val ok=android.provider.Settings.System.putInt(contentResolver,android.provider.Settings.System.SCREEN_BRIGHTNESS,(255*value/100).coerceAtLeast(1))
                                            val actual=android.provider.Settings.System.getInt(contentResolver,android.provider.Settings.System.SCREEN_BRIGHTNESS,-1)
                                            if(ok && actual>=0) "Android reports brightness setting "+(100*actual/255)+"%." else "Android did not confirm the requested brightness."
                                        }
                                    }else{
                                        val ok=android.provider.Settings.System.putInt(contentResolver,android.provider.Settings.System.SCREEN_OFF_TIMEOUT,value*1000)
                                        val actual=android.provider.Settings.System.getInt(contentResolver,android.provider.Settings.System.SCREEN_OFF_TIMEOUT,-1)
                                        if(ok && actual>=0)"Android reports screen timeout "+actual/1000+" seconds." else "Android did not confirm the timeout."
                                    }
                                }
                                "connectivity_status" -> {
                                    val c=getSystemService(android.content.Context.CONNECTIVITY_SERVICE) as android.net.ConnectivityManager
                                    val caps=c.getNetworkCapabilities(c.activeNetwork)
                                    val connection=when{
                                        caps==null->"no active network reported"
                                        caps.hasTransport(android.net.NetworkCapabilities.TRANSPORT_WIFI)->"Wi-Fi"
                                        caps.hasTransport(android.net.NetworkCapabilities.TRANSPORT_CELLULAR)->"mobile data"
                                        caps.hasTransport(android.net.NetworkCapabilities.TRANSPORT_ETHERNET)->"Ethernet"
                                        else->"other network"
                                    }
                                    val airplane=android.provider.Settings.Global.getInt(contentResolver,android.provider.Settings.Global.AIRPLANE_MODE_ON,0)==1
                                    val wifi=applicationContext.getSystemService(android.content.Context.WIFI_SERVICE) as android.net.wifi.WifiManager
                                    "Connection: "+connection+"; Wi-Fi enabled: "+wifi.isWifiEnabled+"; airplane mode: "+airplane
                                }
                                "dnd_status" -> {
                                    val n=getSystemService(android.content.Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
                                    val state=when(n.currentInterruptionFilter){1->"off";2->"priority only";3->"total silence";4->"alarms only";else->"unknown"}
                                    "Android reports Do Not Disturb: "+state
                                }
                                "dnd_settings" -> {
                                    startActivity(Intent("android.settings.ZEN_MODE_SETTINGS"))
                                    "Opened Do Not Disturb settings. Review and change the switch there."
                                }
                                "clock_timers" -> {
                                    val intent=Intent("android.intent.action.SHOW_TIMERS")
                                    if(intent.resolveActivity(packageManager)==null) "The installed clock does not expose its timers screen."
                                    else {startActivity(intent);"Opened the clock timers screen."}
                                }
                                "screenshot_local" -> {
                                    val service=BacyLocalNavigation.current
                                    service?.takeOwnerScreenshot() ?: "Enable BACY accessibility and open the screen you want to capture."
                                }
                                "list_photos" -> {
                                    if(!bacyAllFilesAllowed() && bacyFolder()==null) "File access not granted."
                                    else {
                                        val files=if(bacyAllFilesAllowed())bacySharedFiles("", "image/") else bacyFiles("").filter{it.mime.startsWith("image/")}
                                        if(files.isEmpty())"No images in this bounded scan." else "Accessible images (up to 30): "+files.joinToString(", "){it.name}
                                    }
                                }
                                "open_photo" -> {
                                    val query=call.argument<String>("value").orEmpty().trim()
                                    val files=if(query.isBlank())emptyList() else bacyFiles(query).filter{it.name.equals(query,true)&&it.mime.startsWith("image/")}
                                    if(files.size!=1)"Choose one exact accessible image filename."
                                    else{
                                        val f=files.single()
                                        val uri=if(f.uri.scheme=="file")androidx.core.content.FileProvider.getUriForFile(this,packageName+".bacy.sharedfiles",java.io.File(f.uri.path!!)) else f.uri
                                        startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri,f.mime).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                                        "Opened "+f.name+" in an Android image viewer."
                                    }
                                }
                                "extra_settings" -> {
                                    val page=when(call.argument<String>("value")){
                                        "storage"->"android.settings.INTERNAL_STORAGE_SETTINGS"
                                        "data usage"->"android.settings.DATA_USAGE_SETTINGS"
                                        "keyboard"->"android.settings.INPUT_METHOD_SETTINGS"
                                        "date and time"->"android.settings.DATE_SETTINGS"
                                        "notifications"->"android.settings.NOTIFICATION_SETTINGS"
                                        "hotspot"->"android.settings.TETHER_SETTINGS"
                                        "color correction"->"android.settings.ACCESSIBILITY_SETTINGS"
                                        else->""
                                    }
                                    if(page.isEmpty())"Unknown settings page."
                                    else{
                                        val intent=Intent(page)
                                        if(intent.resolveActivity(packageManager)==null) "This Android device does not expose that settings shortcut."
                                        else{startActivity(intent);"Opened the requested Android settings page."}
                                    }
                                }
'''

def apply(root):
    mobile=root/"mobile"
    native=next(mobile.glob("android/app/src/main/kotlin/**/MainActivity.kt"))
    s=native.read_text()
    s=replace_once(s,'                                "device_status" -> {',NATIVE+'\n                                "device_status" -> {')
    native.write_text(s)
    nav=native.parent/"BacyLocalNavigation.kt"
    s=nav.read_text()
    s=replace_once(s,'    fun describeVisibleScreen(): String {',r'''    fun takeOwnerScreenshot(): String {
        if(safeRoot()==null) return "Open an eligible unlocked app screen first."
        if(android.os.Build.VERSION.SDK_INT<28) return "System screenshots require Android 9 or newer."
        return if(performGlobalAction(GLOBAL_ACTION_TAKE_SCREENSHOT)) "Android accepted the screenshot request. Check the device screenshot notification; no image was uploaded."
        else "Android refused the screenshot request."
    }
    fun describeVisibleScreen(): String {''')
    s=replace_once(s,'            q=="show numbers"->showNumbers()', '            q=="take a screenshot"||q=="take screenshot"->takeOwnerScreenshot()\n            q=="show numbers"->showNumbers()')
    nav.write_text(s)
    manifest=mobile/"android/app/src/main/AndroidManifest.xml"
    s=manifest.read_text()
    for permission in ["android.permission.MODIFY_AUDIO_SETTINGS","android.permission.WRITE_SETTINGS","android.permission.ACCESS_NETWORK_STATE","android.permission.ACCESS_WIFI_STATE"]:
        if 'android:name="'+permission+'"' not in s:
            s=replace_once(s,"</manifest>",'    <uses-permission android:name="'+permission+'" />\n</manifest>')
    manifest.write_text(s)
    dart=mobile/"lib/support/bacy_phone_command.dart"
    s=dart.read_text()
    s=replace_once(s,"    final scroll=RegExp(",r'''    if(RegExp(r'^(?:check|show) (?:my |the )?(?:headphones|audio|audio devices|audio status|notification volume|ring volume|alarm volume)$').hasMatch(q))return device('audio_status');
    if(q=='check brightness'||q=='check screen timeout'||q=='check display')return device('display_status');
    if(q=='check connection'||q=='check connectivity'||q=='check wi-fi')return device('connectivity_status');
    if(q=='check dnd')return device('dnd_status');
    if(q=='open dnd'||q=='open dnd settings')return device('dnd_settings');
    if(q=='show timers'||q=='open timers')return device('clock_timers');
    if(q=='take a screenshot'||q=='take screenshot')return device('screenshot_local');
    if(RegExp(r'^(?:show|list|find) (?:my )?(?:photos|images|pictures)$').hasMatch(q))return device('list_photos');
    final image=RegExp(r'^(?:open|view) (?:the )?(?:photo|image|picture) (.{1,180})$',caseSensitive:false).firstMatch(raw);
    if(image!=null)return device('open_photo',{'value':image[1]!});
    final audio=RegExp(r'^set (?:my |the )?(media|notification|notifications|ring|alarm) volume (?:to )?([0-9]{1,3})(?:%| percent)?$').firstMatch(q);
    if(audio!=null)return device('audio_adjust',{'stream':audio[1]=='notification'?'notifications':audio[1]!, 'value':audio[2]!});
    final changeAudio=RegExp(r'^(?:turn|set) (?:my |the )?(media|notification|notifications|ring|alarm) volume (up|down)$').firstMatch(q);
    if(changeAudio!=null)return device('audio_adjust',{'stream':changeAudio[1]=='notification'?'notifications':changeAudio[1]!, 'value':changeAudio[2]!});
    final brightness=RegExp(r'^set (?:screen )?brightness (?:to )?([0-9]{1,3})(?:%| percent)?$').firstMatch(q);
    if(brightness!=null)return device('display_adjust',{'kind':'brightness','value':brightness[1]!});
    final timeout=RegExp(r'^set screen timeout (?:to )?([0-9]{1,4}) seconds?$').firstMatch(q);
    if(timeout!=null)return device('display_adjust',{'kind':'timeout','value':timeout[1]!});
    final extra=RegExp(r'^open (storage|data usage|keyboard|date and time|notifications|hotspot|color correction) settings$').firstMatch(q);
    if(extra!=null)return device('extra_settings',{'value':extra[1]!});
    final scroll=RegExp(''')
    dart.write_text(s)

def install_agent(root):
    src=root/"agent/src"
    gate=src/"phone_action_gate.py"
    s=gate.read_text()
    s=replace_once(s,'        q = self.text','        q = self.text\n        if op in ("dnd_status","dnd_settings"):\n            q = q.replace("do not disturb", "dnd")')
    s=replace_once(s,'        elif op == "screen_read":',r'''        elif op == "audio_status":
            ok=bool(re.fullmatch(r"(?:check|show|tell me) (?:my |the )?(?:headphones|audio|audio devices|audio status|(?:media|notification|notifications|ring|alarm) volume)",q))
        elif op == "audio_adjust":
            stream=str(args.get("stream",""))
            value=str(args.get("value",""))
            names={"media":"media","notifications":"notifications?","ring":"ring","alarm":"alarm"}
            name=names.get(stream)
            ok=bool(name and ((value.isascii() and value.isdigit() and 0<=int(value)<=100 and re.fullmatch(r"set (?:my |the )?"+name+r" volume (?:to )?"+re.escape(value)+r"(?:%| percent)?",q)) or (value in ("up","down") and re.fullmatch(r"(?:turn|set) (?:my |the )?"+name+r" volume "+value,q))))
        elif op == "display_status":
            ok=bool(re.fullmatch(r"(?:check|show|tell me) (?:my |the )?(?:brightness|screen timeout|display)",q))
        elif op == "display_adjust":
            kind=str(args.get("kind",""))
            value=str(args.get("value",""))
            ok=bool(value.isascii() and value.isdigit() and ((kind=="brightness" and 0<=int(value)<=100 and re.fullmatch(r"set (?:screen )?brightness (?:to )?"+re.escape(value)+r"(?:%| percent)?",q)) or (kind=="timeout" and 15<=int(value)<=1800 and re.fullmatch(r"set screen timeout (?:to )?"+re.escape(value)+r" seconds?",q))))
        elif op == "connectivity_status":
            ok=bool(re.fullmatch(r"(?:check|show|tell me) (?:my |the )?(?:connection|connectivity|wi-fi|wifi|airplane mode)",q))
        elif op == "dnd_status":
            ok=bool(re.fullmatch(r"(?:check|show|tell me) (?:my |the )?dnd",q))
        elif op == "dnd_settings":
            ok=bool(re.fullmatch(r"(?:open|turn on|turn off|enable|disable) dnd(?: settings)?",q))
        elif op == "clock_timers":
            ok=q in ("show timers","open timers","show my timers","check timers")
        elif op == "screenshot_local":
            ok=q in ("take screenshot","take a screenshot","capture my screen")
        elif op == "list_photos":
            ok=bool(re.fullmatch(r"(?:photos[ ,]+)?(?:show|list|find|check|view|browse) (?:me )?(?:my |the )?(?:photos(?: images)?|images|pictures)(?: in (?:my |the )?files)?",q))
        elif op == "open_photo":
            value=normalized(args.get("value"))
            ok=bool(value and re.fullmatch(r"(?:open|view) (?:the )?(?:photo|image|picture) "+re.escape(value),q))
        elif op == "extra_settings":
            value=str(args.get("value",""))
            ok=bool(value in ("storage","data usage","keyboard","date and time","notifications","hotspot","color correction") and re.fullmatch(r"(?:open|show|go to) (?:the )?"+re.escape(value)+r" settings",q))
        elif op == "screen_read":''')
    save_python(gate,s)
    phone=src/"phone_tools.py"
    s=phone.read_text()
    s=replace_once(s,"            self.check_device_status,","            self.check_device_status,\n            self.advanced_phone_control,")
    s+='''
    @function_tool()
    async def advanced_phone_control(self, context: RunContext, operation: str, value: str = "", stream: str = "", kind: str = "") -> str:
        """V5.0.8+ Android only. Explicit commands: audio_status (available headphones and volume), audio_adjust (stream=media/notifications/ring/alarm,value=0-100/up/down), display_status, display_adjust (kind=brightness,value=0-100 or kind=timeout,seconds 15-1800), connectivity_status, dnd_status, dnd_settings, clock_timers, screenshot_local (no upload), list_photos, open_photo (exact filename in value), extra_settings (value=storage/data usage/keyboard/date and time/notifications/hotspot/color correction). Protected switches stay on Android settings screens."""
        operations={"audio_status","audio_adjust","display_status","display_adjust","connectivity_status","dnd_status","dnd_settings","clock_timers","screenshot_local","list_photos","open_photo","extra_settings"}
        if operation not in operations:
            return "Unsupported advanced Android action."
        return str((await self._phone("bacy10.phone",{"action":"device","operation":operation,"value":value,"stream":stream,"kind":kind})).get("message"))
'''
    save_python(phone,s)
    agent=src/"agent.py"
    s=agent.read_text()
    s=replace_once(s,"        super().__init__(\n","        session_instructions += "+repr("\nOn compatible V5.0.8+ Android builds, use advanced_phone_control for explicit headphone/output diagnostics, independent audio volume, brightness and screen timeout, network state, DND status/settings, timers, local screenshot, photo inventory and extra settings. For protected controls state the limitation. A photo filename is not image analysis. Never upload screenshots automatically.")+"\n        super().__init__(\n")
    save_python(agent,s)
    save_python(root/"agent/tests/test_advanced_device_upgrade.py",'''import unittest
from phone_action_gate import PhoneActionGate
class AdvancedDeviceTest(unittest.TestCase):
    def test_exact_device_intent(self):
        g=PhoneActionGate()
        cases=[
            ("Check my headphones",{"operation":"audio_status"}),
            ("Set notification volume to 50%",{"operation":"audio_adjust","stream":"notifications","value":"50"}),
            ("Turn alarm volume down",{"operation":"audio_adjust","stream":"alarm","value":"down"}),
            ("Set brightness to 40 percent",{"operation":"display_adjust","kind":"brightness","value":"40"}),
            ("Set screen timeout to 120 seconds",{"operation":"display_adjust","kind":"timeout","value":"120"}),
            ("Check connectivity",{"operation":"connectivity_status"}),
            ("Check dnd",{"operation":"dnd_status"}),
            ("Check do not disturb",{"operation":"dnd_status"}),
            ("Turn on do not disturb",{"operation":"dnd_settings"}),
            ("Turn on dnd",{"operation":"dnd_settings"}),
            ("Show timers",{"operation":"clock_timers"}),
            ("Take a screenshot",{"operation":"screenshot_local"}),
            ("Show my photos",{"operation":"list_photos"}),
            ("Open photo image.png",{"operation":"open_photo","value":"image.png"}),
            ("Open data usage settings",{"operation":"extra_settings","value":"data usage"}),
        ]
        for q,args in cases:
            g.clear();g.note(q)
            self.assertTrue(g.allow(dict(args,action="device")),q)
            self.assertFalse(g.allow(dict(args,action="device")),q)
        g.clear();g.note("Set brightness to 40 percent")
        self.assertFalse(g.allow({"action":"device","operation":"display_adjust","kind":"brightness","value":"90"}))
        g.clear();g.note("Do not turn on dnd")
        self.assertFalse(g.allow({"action":"device","operation":"dnd_settings"}))
''')

if __name__=="__main__":
    import sys
    root=Path(sys.argv[1])
    if len(sys.argv)>2 and sys.argv[2]=="agent":install_agent(root)
    else:apply(root)
