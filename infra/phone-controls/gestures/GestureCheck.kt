package com.livekit.example.VoiceAssistantFlutter

import android.app.Activity
import android.os.Bundle
import android.util.Log
import android.widget.*
import android.view.*
import android.graphics.Color

/** Emulator fixture only. This activity is never included in the user APK. */
class GestureCheck : Activity() {
    private val pane by lazy { ScrollView(this) }
    private val strip by lazy { HorizontalScrollView(this) }
    private val raw by lazy { View(this) }
    private var tapped = ""
    private var motion = ""
    private var checks = 0
    private val steps = ArrayDeque<() -> Unit>()
    override fun onCreate(b:Bundle?) {
        super.onCreate(b)
        val root=LinearLayout(this).apply { orientation=LinearLayout.VERTICAL }
        fun button(label:String,code:String) {
            val view=Button(this)
            view.text=label
            view.isAllCaps=false
            view.setOnClickListener { tapped=code }
            root.addView(view, -1, 110)
        }
        button("Find places","find")
        button("Next","first")
        button("Next","second")
        button("Send message","sensitive")
        val content=LinearLayout(this).apply { orientation=LinearLayout.VERTICAL }
        repeat(28) { i ->
            content.addView(TextView(this).apply { text="Article $i"; textSize=24f },-1,170)
        }
        pane.addView(content)
        root.addView(pane,LinearLayout.LayoutParams(-1,0,1f))
        val horizontal=LinearLayout(this)
        repeat(10) { i -> horizontal.addView(TextView(this).apply { text="Album $i";textSize=22f },500,220) }
        strip.addView(horizontal)
        root.addView(strip,-1,240)
        setContentView(root)
        fun action(kind:String, d:String="", label:String="", nth:Int=0, check:(String)->Boolean) {
            steps.add {
                BacyAccessibilityService.performVoiceAction(kind,d,label,nth) { reply ->
                    root.postDelayed({
                        if (!check(reply)) {
                            Log.e("GestureQA","FAIL $kind $d $label $nth response=$reply position=${pane.scrollY} ${strip.scrollX} tap=$tapped motion=$motion")
                        } else {
                            checks++
                            Log.i("GestureQA","PASS $kind $d $label $nth $reply")
                            next()
                        }
                    }, 380)
                }
            }
        }
        action("screen_tap",label="find PLACES!") { tapped=="find" }
        action("screen_tap",label="next") { it.contains("matches") && tapped=="find" }
        action("screen_tap",label="Next",nth=2) { tapped=="second" }
        action("screen_tap",label="send") { tapped=="second" && it.contains("sensitive") }
        action("screen_tap",label="missing") { tapped=="second" && it.contains("No clickable") }
        var y=0
        var x=0
        action("voice_scroll","down") { y=pane.scrollY; y>0 }
        action("voice_scroll","up") { pane.scrollY<y }
        action("voice_scroll","right") { x=strip.scrollX; x>0 }
        action("voice_scroll","left") { strip.scrollX<x }
        action("voice_swipe","up") { y=pane.scrollY; y>0 }
        action("voice_swipe","down") { pane.scrollY<y }
        action("voice_swipe","left") { x=strip.scrollX; x>0 }
        action("voice_swipe","right") { strip.scrollX<x }
        action("voice_swipe","") { it.contains("direction") }
        steps.add {
            root.removeAllViews()
            raw.setBackgroundColor(Color.LTGRAY)
            raw.contentDescription="Gesture surface"
            var from=0f
            raw.setOnTouchListener { _,e ->
                if(e.action==MotionEvent.ACTION_DOWN) from=e.y
                if(e.action==MotionEvent.ACTION_UP) motion=if(e.y<from) "up" else "down"
                true
            }
            root.addView(raw,-1,-1)
            root.postDelayed({next()},900)
        }
        action("voice_scroll","down") { motion=="up" }
        action("voice_scroll","up") { motion=="down" }
        root.postDelayed({next()},3000)
    }
    private fun next() {
        if(steps.isEmpty()) Log.i("GestureQA","COMPLETE $checks") else steps.removeFirst().invoke()
    }
}
