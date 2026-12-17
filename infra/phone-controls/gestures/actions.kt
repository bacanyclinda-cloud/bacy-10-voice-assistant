        // All state lives on the service main thread. Keep only event counters, never screen history.
        private var active = false
        private var lastScrollWindow = -1
        private var scrollEvents = 0L
        private val mainHandler by lazy { Handler(Looper.getMainLooper()) }
        private val sensitive = Regex("""\b(pay|buy|send|delete|purchase|confirm|transfer|reset|submit|approve|authorize|accept|checkout|place order|install|uninstall|remove|revoke|allow|grant|discard|erase|agree|subscribe|call|dial)\b""")
        private fun clean(value: String) = value.lowercase(java.util.Locale.ROOT)
            .replace(Regex("""[^\p{L}\p{N}]+"""), " ").trim()

        private fun labels(n: AccessibilityNodeInfo): List<String> {
            if (n.isPassword) return emptyList()
            val out = mutableListOf(n.text?.toString().orEmpty(), n.contentDescription?.toString().orEmpty())
            if (Build.VERSION.SDK_INT >= 26) out.add(n.hintText?.toString().orEmpty())
            return out.filter { it.isNotBlank() }.distinct()
        }

        private fun rect(node: AccessibilityNodeInfo) = Rect().apply { node.getBoundsInScreen(this) }
        private fun visible(root: AccessibilityNodeInfo): List<AccessibilityNodeInfo> {
            val rows = mutableListOf<AccessibilityNodeInfo>()
            var budget = 450
            fun visit(n: AccessibilityNodeInfo?, depth: Int) {
                if (n == null || depth > 26 || budget-- <= 0 || n.isPassword) return
                if (n.isVisibleToUser && n.isEnabled && n.packageName == root.packageName && !rect(n).isEmpty)
                    rows.add(n)
                for (i in 0 until n.childCount) {
                    if (budget <= 0) break
                    visit(n.getChild(i), depth + 1)
                }
            }
            visit(root, 0)
            return rows
        }

        private fun clickTarget(n: AccessibilityNodeInfo): AccessibilityNodeInfo? {
            var current = n
            repeat(6) {
                if (current.isPassword || !current.isEnabled || !current.isVisibleToUser ||
                    current.packageName != n.packageName) return null
                if (current.isClickable || current.actionList.any { it.id == AccessibilityNodeInfo.ACTION_CLICK })
                    return current
                current = current.parent ?: return null
            }
            return null
        }

        private fun matchScore(n: AccessibilityNodeInfo, term: String): Int {
            var score = 0
            for (raw in labels(n)) {
                val label = clean(raw)
                if (label == term) return 3
                if (term.length >= 3 && label.length < 130 && " $label ".contains(" $term "))
                    score = maxOf(score, if (label.startsWith("$term ")) 2 else 1)
            }
            return score
        }

        private fun tap(root: AccessibilityNodeInfo, label: String, occurrence: Int): String {
            val term = clean(label)
            if (term.isEmpty() || term.length > 100 || occurrence !in 0..99)
                return "Which visible label should I tap?"
            if (sensitive.containsMatchIn(term)) return "Tap that sensitive action yourself."
            val matches = visible(root).mapNotNull { n ->
                val score = matchScore(n,term)
                if (score == 0) return@mapNotNull null
                val target = clickTarget(n) ?: return@mapNotNull null
                Triple(score,n,target)
            }.sortedByDescending { it.first }.distinctBy { it.third }
            val best = matches.firstOrNull()?.first ?: return "No clickable match. Check visible labels."
            val options = matches.filter { it.first == best }.sortedWith(
                compareBy({rect(it.third).top},{rect(it.third).left}))
            if (options.size > 1 && occurrence == 0)
                return "There are ${options.size} matches. Ask which one, counting from the top."
            val (_,n,target) = options.getOrNull(maxOf(0,occurrence-1)) ?: return "That match is not visible."
            if (!n.refresh() || !target.refresh() || !n.isVisibleToUser || !target.isVisibleToUser ||
                !target.isEnabled || matchScore(n,term) != best || clickTarget(n) != target ||
                allowedRoot()?.windowId != root.windowId)
                return "The screen changed. Check the label again."
            if ((labels(n)+labels(target)).any { sensitive.containsMatchIn(clean(it)) })
                return "Tap that sensitive action yourself."
            return if (target.performAction(AccessibilityNodeInfo.ACTION_CLICK)) "Android accepted the tap."
                else "Android declined this tap. Check the visible control."
        }

        private val opposites = mapOf("up" to "down","down" to "up","left" to "right","right" to "left")
        private val actions = mapOf("up" to AccessibilityAction.ACTION_SCROLL_UP.id,
            "down" to AccessibilityAction.ACTION_SCROLL_DOWN.id,
            "left" to AccessibilityAction.ACTION_SCROLL_LEFT.id,
            "right" to AccessibilityAction.ACTION_SCROLL_RIGHT.id)

        fun performVoiceAction(op: String, direction: String, label: String, occurrence: Int,
                               callback: (String) -> Unit) {
            if (active) { callback("Another gesture is in progress. Wait for completion."); return }
            active = true
            var finished = false
            fun done(message: String) {
                if (finished) return
                finished = true
                active = false
                callback(message)
            }
            try {
                val service = instance ?: return done(unavailable())
                val root = allowedRoot() ?: return done(unavailable())
                if (op == "screen_tap") return done(tap(root,label,occurrence))
                if (op !in listOf("voice_scroll","voice_swipe") || direction !in opposites)
                    return done("Which direction, up, down, left or right?")
                val swipe = op == "voice_swipe"
                val finger = if (swipe) direction else opposites.getValue(direction)
                val page = opposites.getValue(finger)
                val requested = actions.getValue(page)
                val vertical = finger == "up" || finger == "down"
                val generic = if (page == "down") AccessibilityNodeInfo.ACTION_SCROLL_FORWARD
                    else AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD
                val focus = root.findFocus(AccessibilityNodeInfo.FOCUS_ACCESSIBILITY)
                val candidates = visible(root).mapNotNull { node ->
                    val ids = node.actionList.map { it.id }
                    val horizontal = actions.getValue("left") in ids || actions.getValue("right") in ids
                    val verticalNode = actions.getValue("up") in ids || actions.getValue("down") in ids
                    val score = when {
                        requested in ids -> 3
                        vertical && !horizontal && node.isScrollable && generic in ids -> 2
                        (vertical && verticalNode) || (!vertical && horizontal) -> 1
                        else -> return@mapNotNull null
                    }
                    Triple(node,score,rect(node))
                }.sortedWith(compareByDescending<Triple<AccessibilityNodeInfo,Int,Rect>> { it.second }
                    .thenByDescending { it.first == focus }.thenByDescending { it.third.width()*it.third.height() })
                val chosen = candidates.firstOrNull()
                val before = scrollEvents
                fun acknowledged(kind: String) {
                    mainHandler.postDelayed({
                        done(if (scrollEvents > before && lastScrollWindow == root.windowId)
                            "$kind. Android reported scrolling."
                        else "$kind. No scroll event confirmed movement. Do not automatically repeat.")
                    },420)
                }
                if (!swipe && chosen != null && chosen.second >= 2 && chosen.first.refresh() &&
                    chosen.first.isVisibleToUser && chosen.first.performAction(if (chosen.second == 3) requested else generic)) {
                    acknowledged("Scroll $direction accepted")
                    return
                }
                if (Build.VERSION.SDK_INT < 24) return done("Touch gestures require Android 7 or newer.")
                val box = rect(root)
                val display = service.resources.displayMetrics
                if (!box.intersect(0,0,display.widthPixels,display.heightPixels)) return done("No active view.")
                if (chosen != null && !box.intersect(chosen.third)) return done("The view moved.")
                if (box.width()<60 || box.height()<60 || allowedRoot()?.windowId != root.windowId)
                    return done("The view changed or is too small.")
                val x = box.exactCenterX()
                val y = box.exactCenterY()
                val dx = when (finger) { "right" -> 0.26f; "left" -> -0.26f; else -> 0f } * box.width()
                val dy = when (finger) { "down" -> 0.26f; "up" -> -0.26f; else -> 0f } * box.height()
                val path = Path().apply { moveTo(x-dx,y-dy); lineTo(x+dx,y+dy) }
                val gesture = GestureDescription.Builder()
                    .addStroke(GestureDescription.StrokeDescription(path,0,360)).build()
                val accepted = service.dispatchGesture(gesture,object : AccessibilityService.GestureResultCallback() {
                    override fun onCompleted(gestureDescription: GestureDescription) {
                        acknowledged(if (swipe) "Swipe $finger delivered" else "Scroll $direction gesture delivered")
                    }
                    override fun onCancelled(gestureDescription: GestureDescription) { done("Android cancelled the gesture.") }
                }, mainHandler)
                if (!accepted) done("This screen did not accept the gesture.")
                else mainHandler.postDelayed({ done("Gesture outcome unknown. Check the screen before repeating.") },2600)
            } catch (_: Exception) { done("The active screen changed or is unavailable.") }
        }
