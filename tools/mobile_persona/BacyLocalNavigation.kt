package com.livekit.example.VoiceAssistantFlutter

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityButtonController.AccessibilityButtonCallback
import android.app.Activity
import android.app.KeyguardManager
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognizerIntent
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Toast

/** Local, owner-triggered accessibility control. No continuous screen collection or network access. */
class BacyLocalNavigation : AccessibilityService() {
    companion object {
        @Volatile var current: BacyLocalNavigation? = null
            private set
    }
    private val handler=Handler(Looper.getMainLooper())
    private var buttonCallback: AccessibilityButtonCallback?=null
    override fun onServiceConnected() {
        super.onServiceConnected()
        current=this
        if(android.os.Build.VERSION.SDK_INT>=26){
            val cb=object:AccessibilityButtonCallback(){
                override fun onClicked(controller: android.accessibilityservice.AccessibilityButtonController){
                    val target=foregroundPackage()?:return
                    if(!unlocked())return
                    try{
                        startActivity(Intent(this@BacyLocalNavigation,BacyScreenVoiceActivity::class.java)
                            .putExtra("target",target).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    }catch(_:Exception){notifyUser("Could not open voice control.")}
                }
            }
            buttonCallback=cb
            accessibilityButtonController.registerAccessibilityButtonCallback(cb,handler)
        }
    }
    private fun unlocked():Boolean = !(getSystemService(KEYGUARD_SERVICE) as KeyguardManager).isDeviceLocked
    private fun foregroundPackage():String?=rootInActiveWindow?.packageName?.toString()
    private fun ordinaryScreen(pkg:String):Boolean =
        pkg.isNotBlank() && pkg != packageName && pkg !in setOf("com.android.systemui","com.android.settings","com.android.permissioncontroller","com.google.android.permissioncontroller","com.android.packageinstaller","com.google.android.packageinstaller","com.samsung.android.knox.containercore")
    private fun notifyUser(s:String){Toast.makeText(this,s,Toast.LENGTH_SHORT).show()}
    private fun collect(root:AccessibilityNodeInfo):List<AccessibilityNodeInfo>{
        val queue=java.util.ArrayDeque<AccessibilityNodeInfo>()
        queue.add(root)
        val out=ArrayList<AccessibilityNodeInfo>()
        while(queue.isNotEmpty()&&out.size<500){
            val n=queue.removeFirst()
            out.add(n)
            for(i in 0 until n.childCount.coerceAtMost(80)){
                if(queue.size+out.size>=500)break
                n.getChild(i)?.let{queue.add(it)}
            }
        }
        return out
    }
    private fun normalized(v:CharSequence?):String=v?.toString()?.trim()?.lowercase(java.util.Locale.ROOT).orEmpty()
    fun screenAction(operation:String,value:String,expectedPackage:String?=null):String{
        if(!unlocked())return "Unlock the phone first."
        val root=rootInActiveWindow?:return "No accessible foreground screen."
        val pkg=root.packageName?.toString().orEmpty()
        if(expectedPackage!=null && expectedPackage!=pkg)return "The requested screen changed."
        if(!ordinaryScreen(pkg))return "Open the app you want to control first."
        val nodes=collect(root).filter{it.isVisibleToUser}
        if(nodes.any{it.isPassword})return "This screen contains a protected password field."
        return when(operation){
            "screen_scroll"->{
                val action=when(value){
                    "down"->AccessibilityNodeInfo.ACTION_SCROLL_FORWARD
                    "up"->AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD
                    "left"->android.view.accessibility.AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_LEFT.id
                    "right"->android.view.accessibility.AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_RIGHT.id
                    else->return "Unknown scroll direction."
                }
                val candidates=nodes.filter{it.isScrollable && it.actionList.any{a->a.id==action}}
                if(candidates.firstOrNull{it.performAction(action)}!=null)"Scrolled $value."
                else "The visible app did not accept scrolling $value."
            }
            "screen_select"->{
                val label=normalized(value)
                if(label.isEmpty()||label.length>80)return "Specify a visible label."
                if(Regex("\\b(send|pay|purchase|buy|delete|remove|erase|transfer|confirm|allow|install|uninstall|subscribe|authorize|approve|reset|sign in|log in|submit|post)\\b").containsMatchIn(label))return "Use the visible app to confirm this consequential action."
                val matches=nodes.filter{normalized(it.text)==label||normalized(it.contentDescription)==label}
                if(matches.size!=1)return if(matches.isEmpty())"No exact visible match for $value." else "Several controls match $value; choose a more specific label."
                var n:AccessibilityNodeInfo?=matches.single()
                for(i in 0..4){
                    val candidate=n?:break
                    if(candidate.isClickable&&candidate.isEnabled&&candidate.performAction(AccessibilityNodeInfo.ACTION_CLICK))return "Selected $value."
                    n=candidate.parent
                }
                "The visible control did not accept selection."
            }
            "screen_type"->{
                if(value.isEmpty()||value.length>2000)return "Provide the text to type."
                val field=root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
                if(field==null||!field.isVisibleToUser||!field.isEditable||field.isPassword)return "Select a normal text field first."
                val args=Bundle().apply{putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,value)}
                if(field.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT,args))"Text entered. Review before sending."
                else "The visible field did not accept text."
            }
            else->"Unsupported screen action."
        }
    }
    fun afterVoice(command:String,target:String,attempt:Int=0){
        if(!unlocked())return
        if(foregroundPackage()!=target){
            if(attempt<12)handler.postDelayed({afterVoice(command,target,attempt+1)},250)
            else notifyUser("The original screen did not return.")
            return
        }
        val raw=command.trim()
        val q=raw.lowercase(java.util.Locale.ROOT).trimEnd('.','!','?')
        val scroll=Regex("^(?:scroll|swipe) (up|down|left|right)$").matchEntire(q)
        val select=Regex("^(?:tap|select|click) (?:the )?(.{1,80})$").matchEntire(q)
        val type=Regex("^(?:type|enter) (.{1,2000})$",RegexOption.IGNORE_CASE).matchEntire(raw)
        val result=when{
            scroll!=null->screenAction("screen_scroll",scroll.groupValues[1],target)
            select!=null->screenAction("screen_select",select.groupValues[1],target)
            type!=null->screenAction("screen_type",type.groupValues[1],target)
            q=="go back"||q=="back"->if(performGlobalAction(GLOBAL_ACTION_BACK))"Back." else "Back unavailable."
            q=="go home"||q=="open home"->if(performGlobalAction(GLOBAL_ACTION_HOME))"Home." else "Home unavailable."
            else->"Say scroll down, select a visible label, type text, or go back."
        }
        notifyUser(result)
    }
    override fun onAccessibilityEvent(event:AccessibilityEvent?){}
    override fun onInterrupt(){}
    override fun onDestroy(){
        if(android.os.Build.VERSION.SDK_INT>=26)buttonCallback?.let{accessibilityButtonController.unregisterAccessibilityButtonCallback(it)}
        handler.removeCallbacksAndMessages(null)
        if(current===this)current=null
        super.onDestroy()
    }
}
class BacyScreenVoiceActivity:Activity(){
    private var target:String=""
    override fun onCreate(state:Bundle?){
        super.onCreate(state)
        target=intent.getStringExtra("target").orEmpty()
        if(target.isEmpty()||BacyLocalNavigation.current==null){finish();return}
        if(state==null){
            try{startActivityForResult(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE,"en-ZA")
                .putExtra(RecognizerIntent.EXTRA_PROMPT,"Control the current screen"),8264)}
            catch(_:Exception){Toast.makeText(this,"Speech recognition unavailable.",Toast.LENGTH_SHORT).show();finish()}
        }
    }
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?){
        super.onActivityResult(requestCode,resultCode,data)
        val text=if(requestCode==8264&&resultCode==RESULT_OK)data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull() else null
        finish()
        if(!text.isNullOrBlank())Handler(Looper.getMainLooper()).postDelayed({BacyLocalNavigation.current?.afterVoice(text,target)},500)
    }
}
