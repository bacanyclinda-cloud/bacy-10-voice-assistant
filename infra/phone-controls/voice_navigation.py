"""Add direct voice scrolling and dictation to the paired Android app."""
import sys
from pathlib import Path

mobile=Path(sys.argv[1])
main=mobile/"android/app/src/main"
native=main/"kotlin/com/livekit/example/VoiceAssistant"

def replace(path,old,new):
    data=path.read_text()
    assert data.count(old)==1,(path,old)
    path.write_text(data.replace(old,new,1))

# CI signing keys are temporary. Preserve the installed 4.1 app and its data.
replace(mobile/"pubspec.yaml","version: 4.1.0+46","version: 4.2.0+47")
replace(mobile/"android/app/build.gradle",'"za.co.bacy10.personalassistant.controls"','"za.co.bacy10.personalassistant.voicecontrols"')
replace(main/"AndroidManifest.xml",'android:label="BACY 10 Controls"','android:label="BACY Voice Controls"')
replace(main/"res/values/strings.xml","BACY-10 screen control on your request",
        "BACY Voice Controls can read visible labels, tap, scroll and type dictated text in focused fields when you ask. Your spoken commands use cloud voice processing.")
marker='                                "screen_read" ->'
replace(native/"MainActivity.kt",marker,'''                                "voice_scroll" -> BacyAccessibilityService.scrollScreen(call.argument<String>("direction").orEmpty())
                                "voice_type" -> BacyAccessibilityService.dictate(call.argument<String>("text").orEmpty())
'''+marker)
marker='        fun global(button: String): String {'
replace(native/"BacyAccessibilityService.kt",marker,r'''
        private fun allowedRoot(): AccessibilityNodeInfo? {
            val service = instance ?: return null
            val lock = service.getSystemService(android.app.KeyguardManager::class.java)
            if (lock?.isKeyguardLocked != false) return null
            val root = service.rootInActiveWindow ?: return null
            val app = root.packageName?.toString() ?: return null
            if (isProtected(app) || isSensitiveScreen(root)) return null
            return root
        }

        private fun unavailable() = if (instance == null)
            "Enable BACY Voice Controls in Android Accessibility settings."
            else "This screen is locked, protected or unavailable."

        fun scrollScreen(direction: String): String {
            val root = allowedRoot() ?: return unavailable()
            val action = when (direction) {
                "up" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_UP.id
                "down" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_DOWN.id
                "left" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_LEFT.id
                "right" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_RIGHT.id
                else -> return "Specify up, down, left or right."
            }
            val fallback = when (direction) {
                "up" -> AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD
                "down" -> AccessibilityNodeInfo.ACTION_SCROLL_FORWARD
                else -> 0
            }
            var budget = 240
            val choices = mutableListOf<Pair<Int, AccessibilityNodeInfo>>()
            fun visit(node: AccessibilityNodeInfo?, depth: Int) {
                if (node == null || depth > 20 || budget-- <= 0 || node.isPassword) return
                if (node.isVisibleToUser && node.isEnabled && node.packageName == root.packageName) {
                    val actions = node.actionList.map { it.id }
                    if (action in actions) choices.add(action to node)
                    else if (fallback != 0 && fallback in actions && node.isScrollable &&
                        AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_LEFT.id !in actions &&
                        AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_RIGHT.id !in actions)
                        choices.add(fallback to node)
                }
                for (i in 0 until node.childCount) {
                    if (budget <= 0) break
                    visit(node.getChild(i), depth + 1)
                }
            }
            visit(root, 0)
            val focus = root.findFocus(AccessibilityNodeInfo.FOCUS_ACCESSIBILITY)
            val ordered = choices.sortedWith(compareBy({it.first != action}, {it.second != focus}))
            for ((id, node) in ordered) {
                if (node.refresh() && node.isVisibleToUser && node.performAction(id))
                    return "Android accepted one scroll $direction."
            }
            return "No further scroll $direction is available in this view."
        }

        fun dictate(words: String): String {
            if (words.isBlank() || words.length > 1000) return "Dictate between 1 and 1000 characters."
            val root = allowedRoot() ?: return unavailable()
            val field = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
                ?: return "Focus a text field first."
            if (!field.refresh() || !field.isFocused || !field.isEditable || !field.isEnabled ||
                !field.isVisibleToUser || field.isPassword || field.packageName != root.packageName ||
                field.actionList.none { it.id == AccessibilityNodeInfo.ACTION_SET_TEXT })
                return "Choose a visible, editable, non-password field."
            val previous = if (android.os.Build.VERSION.SDK_INT >= 26 && field.isShowingHintText)
                "" else field.text?.toString().orEmpty()
            val a = field.textSelectionStart
            val b = field.textSelectionEnd
            if (previous.isNotEmpty() && (a !in 0..previous.length || b !in 0..previous.length))
                return "Place the cursor where I should type."
            val start = if (previous.isEmpty()) 0 else minOf(a,b)
            val end = if (previous.isEmpty()) 0 else maxOf(a,b)
            val updated = previous.replaceRange(start, end, words)
            val args = android.os.Bundle().apply {
                putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, updated)
            }
            if (!field.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args))
                return "This app declined text entry."
            if (!field.refresh() || field.text?.toString() != updated)
                return "Android accepted the edit. Check the field before trying again."
            val cursor = start + words.length
            field.performAction(AccessibilityNodeInfo.ACTION_SET_SELECTION, android.os.Bundle().apply {
                putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_START_INT, cursor)
                putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_END_INT, cursor)
            })
            return "Text entered in the focused field. Nothing submitted."
        }

'''+marker)
