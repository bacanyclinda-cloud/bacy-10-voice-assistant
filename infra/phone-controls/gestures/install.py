"""Apply after the 4.2 generator. Preserve existing app data with a separate test package."""
import sys
from pathlib import Path
here=Path(__file__).parent
mobile=Path(sys.argv[1])
main=mobile/"android/app/src/main"
native=main/"kotlin/com/livekit/example/VoiceAssistant"

def change(path,old,new):
    data=path.read_text()
    assert data.count(old)==1,(path,old)
    path.write_text(data.replace(old,new))

change(mobile/"pubspec.yaml","4.2.0+47","4.3.0+48")
change(mobile/"android/app/build.gradle",'"za.co.bacy10.personalassistant.voicecontrols"','"za.co.bacy10.personalassistant.voice43"')
change(main/"AndroidManifest.xml",'android:label="BACY Voice Controls"','android:label="BACY Voice 4.3"')
change(main/"res/values/strings.xml","tap, scroll and type","tap, scroll, swipe and type")
change(main/"res/xml/bacy10_accessibility.xml",'android:canRetrieveWindowContent="true"',
       'android:canRetrieveWindowContent="true" android:canPerformGestures="true"')
activity=native/"MainActivity.kt"
marker='                            val message: String = when (action) {'
change(activity,marker,'''                            if (action == "voice_scroll" || action == "voice_swipe" || action == "screen_tap") {
                                BacyAccessibilityService.performVoiceAction(
                                    action, call.argument<String>("direction").orEmpty(),
                                    call.argument<String>("label").orEmpty(),
                                    call.argument<Int>("occurrence") ?: 0
                                ) { response -> result.success(response) }
                                return@setMethodCallHandler
                            }
'''+marker)
change(activity,'                                "voice_scroll" -> BacyAccessibilityService.scrollScreen(call.argument<String>("direction").orEmpty())\n','')
change(activity,'''                                "screen_tap" -> BacyAccessibilityService.clickVisible(
                                    call.argument<String>("label")?.trim().orEmpty())
''','')
service=native/"BacyAccessibilityService.kt"
s=service.read_text()
s=s[:s.index("        fun clickVisible(")]+s[s.index("        private fun allowedRoot("):]
s=s[:s.index("        fun scrollScreen(")]+(here/"actions.kt").read_text()+"\n"+s[s.index("        fun dictate("):]
s=s.replace('import android.accessibilityservice.AccessibilityService','''import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.graphics.Path
import android.graphics.Rect
import android.os.Handler
import android.os.Looper
import android.os.Build
import android.view.accessibility.AccessibilityNodeInfo.AccessibilityAction''')
s=s.replace('val root = service.rootInActiveWindow ?: return "No active screen is available to inspect."','val root = allowedRoot() ?: return unavailable()')
s=s.replace('if (node.isPassword) return\n                val text','if (node.isPassword || !node.isVisibleToUser) return\n                val text')
s=s.replace('val label = if (text.isNotBlank()) text else hint','val label = (if (text.isNotBlank()) text else hint).ifBlank { labels(node).firstOrNull().orEmpty() }')
s=s.replace('override fun onAccessibilityEvent(event: AccessibilityEvent?) {}','''override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event?.eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED) {
            lastScrollWindow = event.windowId
            scrollEvents++
        }
    }''')
service.write_text(s)
change(main/"res/xml/bacy10_accessibility.xml","typeWindowStateChanged|typeWindowContentChanged","typeWindowStateChanged|typeWindowContentChanged|typeViewScrolled")
