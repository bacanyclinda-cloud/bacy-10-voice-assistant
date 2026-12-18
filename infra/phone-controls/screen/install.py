"""Apply screen assistance after the gesture patch. Retain the earlier installed APK."""
from pathlib import Path
import sys
mobile=Path(sys.argv[1])
here=Path(__file__).parent
main=mobile/"android/app/src/main"
native=main/"kotlin/com/livekit/example/VoiceAssistant"
def change(path,old,new):
    s=path.read_text()
    assert s.count(old)==1,(path,old)
    path.write_text(s.replace(old,new))

change(mobile/"pubspec.yaml","4.3.0+48","4.4.0+49")
change(mobile/"android/app/build.gradle",'"za.co.bacy10.personalassistant.voice43"','"za.co.bacy10.personalassistant.voice44"')
change(main/"AndroidManifest.xml",'android:label="BACY Voice 4.3"','android:label="BACY Voice 4.4"')
change(main/"res/values/strings.xml","tap, scroll, swipe","show numbered controls, tap, scroll, swipe")
change(native/"MainActivity.kt",'if (action == "voice_scroll" || action == "voice_swipe" || action == "screen_tap")',
    'if (action in setOf("voice_scroll","voice_swipe","screen_tap","target_show","target_scan","target_hide","target_tap","target_point","target_scroll","target_swipe"))')
p=native/"BacyAccessibilityService.kt"
change(p,"        private var active = false",(here/"targets.kt").read_text()+"\n        private var active = false")
change(p,"        instance = null","        clearNumbers()\n        instance = null")
change(p,"        if (event?.eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED) {",'''        if (markedWindow>=0 && event!=null &&
            ((event.eventType==AccessibilityEvent.TYPE_VIEW_SCROLLED && event.windowId==markedWindow) ||
             (event.eventType==AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED && event.windowId!=markedWindow))) clearNumbers()
        if (event?.eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED) {''')
change(p,'                val service = instance ?: return done(unavailable())','''                if (op=="target_hide") { clearNumbers(); return done("Numbers hidden.") }
                val service = instance ?: return done(unavailable())''')
change(p,'                if (op == "screen_tap") return done(tap(root,label,occurrence))','''                if (op=="target_show" || op=="target_scan")
                    return done(showTargets(root,service,op=="target_show"))
                if(op=="target_point") {
                    if(resolveTarget(root,occurrence,label.toIntOrNull() ?: 0)==null)
                        return done("Screen changed or numbers expired. Check targets again.")
                    return done(showTargets(root,service,true,occurrence))
                }
                val stamp=layoutStamp(root)
                if (op=="screen_tap" || op=="target_tap") {
                    if (op=="screen_tap") clearNumbers()
                    val response=if(op=="target_tap") pressNumber(root,occurrence,label.toIntOrNull() ?: 0)
                        else tap(root,label,occurrence)
                    if (!response.startsWith("Android accepted")) return done(response)
                    mainHandler.postDelayed({
                        val changed=runCatching { allowedRoot()?.let { layoutStamp(it)!=stamp } }.getOrNull()
                        done(if(changed==true) "$response Visible screen changed."
                            else "$response Outcome unverified. Do not repeat.")
                    },450)
                    return
                }
                val area=if(op=="target_scroll" || op=="target_swipe") {
                    val item=resolveTarget(root,occurrence,label.toIntOrNull() ?: 0)
                        ?: return done("Screen changed or numbers expired. No gesture sent.")
                    regionFor(item.node,root) ?: return done("No scrollable panel at that target. Pick a panel number.")
                } else null
                clearNumbers()''')
a=p.read_text()
change(p,a[a.index('                fun acknowledged(kind: String) {'):a.index('                if (!swipe && chosen')],'''                fun acknowledged(kind: String) {
                    fun checkView(finalCheck:Boolean) {
                        if(finished) return
                        val changed=runCatching { allowedRoot()?.let { layoutStamp(it)!=stamp } }.getOrNull()
                        when {
                            scrollEvents>before && lastScrollWindow==root.windowId -> done("$kind. Android reported scrolling.")
                            changed==true -> done("$kind. Visible layout changed.")
                            !finalCheck -> mainHandler.postDelayed({checkView(true)},420)
                            else -> done("$kind. Movement unverified. Check the current view, do not repeat.")
                        }
                    }
                    mainHandler.postDelayed({checkView(false)},360)
                }
''')

change(p,'op !in listOf("voice_scroll","voice_swipe")','op !in listOf("voice_scroll","voice_swipe","target_scroll","target_swipe")')
change(p,'val swipe = op == "voice_swipe"','val swipe = op == "voice_swipe" || op=="target_swipe"')
change(p,'                    val ids = node.actionList.map { it.id }','''                    if(area!=null && rect(node)!=area) return@mapNotNull null
                    val ids = node.actionList.map { it.id }''')
change(p,'                val chosen = candidates.firstOrNull()','''                val chosen = candidates.firstOrNull()
                if (area!=null && chosen==null) return done("That panel does not expose this scroll direction. No gesture sent.")''')
change(p,'                if (chosen != null && !box.intersect(chosen.third))','''                if (area!=null && !box.intersect(area)) return done("The panel moved.")
                if (chosen != null && !box.intersect(chosen.third))''')
change(p,'            if (active) { callback(','''            if (op=="target_hide") { clearNumbers(); callback("Numbers hidden."); return }
            if (active) { callback(''')
change(native/"MainActivity.kt",'"target_scroll","target_swipe"','"target_scroll","target_swipe","voice_edit"')
change(p,'        private var active = false',(here/"edit.kt").read_text()+"\n        private var active = false")
change(p,'                if (op=="target_show" || op=="target_scan")','''                if (op=="voice_edit") { clearNumbers(); return done(editField(direction,label)) }
                if (op=="target_show" || op=="target_scan")''')
change(p,'(n.isClickable || n.isScrollable) && !n.isPassword && !n.isEditable &&','(n.isClickable || n.isScrollable || n.isEditable) && !n.isPassword &&')
change(p,'                if (!n.isScrollable) inspect(n,0) else descriptions.addAll(labels(n))','''                if(n.isEditable) {
                    descriptions.add(n.contentDescription?.toString().orEmpty())
                    if(Build.VERSION.SDK_INT>=26) descriptions.add(n.hintText?.toString().orEmpty())
                    if(descriptions.all {it.isBlank()}) descriptions.add("Text field")
                } else if (!n.isScrollable) inspect(n,0) else descriptions.addAll(labels(n))''')
change(p,'if(t.node.isScrollable) "panel" else "button"','if(t.node.isEditable) "field" else if(t.node.isScrollable) "panel" else "button"')
change(p,'if (selected.node.isScrollable) return','if (selected.node.isScrollable && !selected.node.isEditable) return')
change(p,'            if(!n.refresh() || !n.isEnabled || !n.isClickable || !n.isVisibleToUser || n.isPassword ||\n                n.isEditable || n.windowId!=allowedRoot()?.windowId || labels(n).any { sensitive.containsMatchIn(clean(it)) })','''            if(!n.refresh() || !n.isEnabled || !n.isVisibleToUser || n.isPassword ||
                n.windowId!=allowedRoot()?.windowId || (!n.isEditable && (!n.isClickable || labels(n).any { sensitive.containsMatchIn(clean(it)) })))''')
change(p,'            return if(n.performAction(AccessibilityNodeInfo.ACTION_CLICK))','''            if(n.isEditable && (n.isFocused || n.performAction(AccessibilityNodeInfo.ACTION_FOCUS)))
                return "Android focused the selected field."
            return if(n.performAction(AccessibilityNodeInfo.ACTION_CLICK))''')
