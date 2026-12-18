        // A number is valid only on the exact view that produced it.
        private data class Target(val node: AccessibilityNodeInfo, val bounds: Rect, val title: String)
        private var marks: android.view.View? = null
        private var windowManager: android.view.WindowManager? = null
        private var numbered: List<String> = emptyList()
        private var expires = 0L
        private var currentMap = 0
        private var markedWindow = -1

        fun clearNumbers() {
            val old=marks
            marks=null
            if (old!=null) runCatching { windowManager?.removeViewImmediate(old) }
            windowManager=null
            numbered=emptyList()
            expires=0L
            markedWindow=-1
        }

        private fun key(root:AccessibilityNodeInfo,t:Target):String =
            "${root.windowId}|${root.packageName}|${t.node.hashCode()}|${t.node.viewIdResourceName}|${t.bounds}|${t.title}"

        private fun targets(root:AccessibilityNodeInfo):List<Target> {
            val viewport=rect(root)
            return visible(root).asSequence().filter { n ->
                (n.isClickable || n.isScrollable) && !n.isPassword && !n.isEditable &&
                    n.packageName==root.packageName && n.windowId==root.windowId
            }.mapNotNull { n ->
                val bounds=rect(n)
                if(!bounds.intersect(viewport) || bounds.width()<12 || bounds.height()<12) return@mapNotNull null
                val descriptions=mutableListOf<String>()
                var forbidden=false
                var budget=40
                fun inspect(v:AccessibilityNodeInfo?,depth:Int) {
                    if(v==null || forbidden || !v.isVisibleToUser) return
                    if(depth>8 || budget--<=0 || v.isPassword || v.isEditable) { forbidden=true; return }
                    if(depth>0 && v.isClickable) return
                    descriptions.addAll(labels(v))
                    for(i in 0 until v.childCount) {
                        if(forbidden) break
                        inspect(v.getChild(i),depth+1)
                    }
                }
                if (!n.isScrollable) inspect(n,0) else descriptions.addAll(labels(n))
                if(forbidden || descriptions.any { sensitive.containsMatchIn(clean(it)) }) return@mapNotNull null
                val title=descriptions.distinct().joinToString(" ").take(130)
                Target(n,bounds,title)
            }.sortedWith(compareBy<Target>({it.bounds.top},{it.bounds.left})).take(40).toList()
        }

        private fun showTargets(root:AccessibilityNodeInfo,service:BacyAccessibilityService,display:Boolean,point:Int=0):String {
            clearNumbers()
            val rows=targets(root)
            if(rows.isEmpty()) return "No accessible buttons on this screen. Check the app or scroll first."
            val viewport=rect(root)
            val mapId=++currentMap
            if (point !in 0..rows.size) return "That target is no longer on screen."
            val boxes=rows.map { Rect(it.bounds) }
            val panels=rows.map { it.node.isScrollable }
            if(display) {
                val manager=service.getSystemService(android.view.WindowManager::class.java)
                    ?:return "Overlay unavailable."
                val overlay=object : android.view.View(service) {
                    private val paint=android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG)
                    private val origin=IntArray(2)
                    override fun onDraw(canvas:android.graphics.Canvas) {
                        getLocationOnScreen(origin)
                        val density=resources.displayMetrics.density
                        val radius=11f*density
                        paint.textAlign=android.graphics.Paint.Align.CENTER
                        paint.textSize=12f*density
                        paint.isFakeBoldText=true
                        boxes.forEachIndexed { index,r ->
                            if(point!=0 && point!=index+1) return@forEachIndexed
                            if(point!=0) {
                                paint.color=android.graphics.Color.rgb(0,190,255)
                                paint.style=android.graphics.Paint.Style.STROKE
                                paint.strokeWidth=3f*density
                                canvas.drawRoundRect((r.left-origin[0]).toFloat(),(r.top-origin[1]).toFloat(),
                                    (r.right-origin[0]).toFloat(),(r.bottom-origin[1]).toFloat(),10f,10f,paint)
                                paint.style=android.graphics.Paint.Style.FILL
                            }
                            val x=(if(panels[index]) r.right-origin[0]-radius else
                                (r.left-origin[0]+radius).coerceAtMost(r.exactCenterX()-origin[0]))
                                .coerceIn(radius,width.coerceAtLeast((2*radius+1).toInt())-radius)
                            val y=(r.top-origin[1]+radius).coerceAtMost(r.exactCenterY()-origin[1])
                                .coerceIn(radius,height.coerceAtLeast((2*radius+1).toInt())-radius)
                            paint.color=android.graphics.Color.WHITE
                            canvas.drawCircle(x,y,radius,paint)
                            paint.color=android.graphics.Color.rgb(15,70,184)
                            canvas.drawCircle(x,y,radius-1.5f*density,paint)
                            paint.color=android.graphics.Color.WHITE
                            canvas.drawText((index+1).toString(),x,y-(paint.ascent()+paint.descent())/2,paint)
                        }
                    }
                }
                overlay.importantForAccessibility=android.view.View.IMPORTANT_FOR_ACCESSIBILITY_NO
                val flags=android.view.WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    android.view.WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                    android.view.WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
                val params=android.view.WindowManager.LayoutParams(-1,-1,
                    android.view.WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,flags,
                    android.graphics.PixelFormat.TRANSLUCENT)
                manager.addView(overlay,params)
                marks=overlay
                windowManager=manager
            }
            markedWindow=root.windowId
            numbered=rows.map { key(root,it) }
            expires=android.os.SystemClock.elapsedRealtime()+25000
            mainHandler.postDelayed({if(currentMap==mapId) clearNumbers()},25000)
            val data=org.json.JSONArray()
            rows.forEachIndexed { i,t ->
                data.put(org.json.JSONObject().put("number",i+1).put("label",t.title.take(60))
                    .put("kind",if(t.node.isScrollable) "panel" else "button")
                    .put("x",((t.bounds.exactCenterX()-viewport.left)*100/viewport.width()).toInt())
                    .put("y",((t.bounds.exactCenterY()-viewport.top)*100/viewport.height()).toInt()))
            }
            return org.json.JSONObject().put("view",mapId).put("numbers_visible",display)
                .put("app",root.packageName.toString()).put("seconds",25).put("targets",data).toString()
        }

        private fun resolveTarget(root:AccessibilityNodeInfo,number:Int,viewId:Int):Target? {
            if(numbered.isEmpty() || markedWindow!=root.windowId || android.os.SystemClock.elapsedRealtime()>=expires ||
               (viewId!=currentMap && !(viewId==0 && marks!=null))) return null
            val rows=targets(root)
            if (numbered!=rows.map { key(root,it) }) { clearNumbers(); return null }
            return rows.getOrNull(number-1)
        }

        private fun regionFor(node:AccessibilityNodeInfo,root:AccessibilityNodeInfo):Rect? {
            var region=node
            repeat(14) {
                if(region.windowId!=root.windowId || region.isPassword || !region.isVisibleToUser) return null
                if(region.isScrollable) return rect(region)
                region=region.parent ?:return null
            }
            return null
        }

        private fun pressNumber(root:AccessibilityNodeInfo,number:Int,viewId:Int):String {
            if(numbered.isEmpty() || android.os.SystemClock.elapsedRealtime()>=expires ||
                (viewId!=currentMap && !(viewId==0 && marks!=null)))
                return "No matching current view. Show numbers again before selecting."
            val rows=targets(root)
            if(markedWindow!=root.windowId || numbered!=rows.map { key(root,it) }) {
                clearNumbers()
                return "Screen changed. No tap sent. Check the new controls."
            }
            val selected=rows.getOrNull(number-1) ?:return "That number is unavailable. No tap sent."
            if (selected.node.isScrollable) return "That number marks a scrolling panel, not a button."
            if(selected.title.isBlank() && marks==null) return "Show numbers and let the owner choose this unlabelled icon."
            clearNumbers()
            val n=selected.node
            if(!n.refresh() || !n.isEnabled || !n.isClickable || !n.isVisibleToUser || n.isPassword ||
                n.isEditable || n.windowId!=allowedRoot()?.windowId || labels(n).any { sensitive.containsMatchIn(clean(it)) })
                return "Control changed. No tap sent."
            return if(n.performAction(AccessibilityNodeInfo.ACTION_CLICK)) "Android accepted the tap."
                else "Android declined the tap."
        }

        // Compare visible labels and positions locally, keeping only a short-lived fingerprint.
        private fun layoutStamp(root:AccessibilityNodeInfo):Int {
            var hash=root.windowId
            for(node in visible(root)) {
                hash=31*hash+rect(node).hashCode()
                hash=31*hash+node.className.toString().hashCode()
                if(!node.isEditable) hash=31*hash+labels(node).hashCode()
                hash=31*hash+node.isSelected.hashCode()+node.isChecked.hashCode()
            }
            return hash
        }
