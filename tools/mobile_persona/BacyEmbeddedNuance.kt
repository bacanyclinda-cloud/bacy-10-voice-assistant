package com.livekit.example.VoiceAssistantFlutter

import android.Manifest
import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import android.webkit.*
import android.net.Uri
import android.view.View
import android.widget.*
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONObject
import org.json.JSONTokener

class BacyEmbeddedFactory(private val activity: Activity): PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        BacyEmbeddedNuance(activity)
}
class BacyEmbeddedNuance(private val activity: Activity): PlatformView {
    companion object {
        private const val HOST = "bacy10-nuance-owner.loopsecure-bacanyclinda.workers.dev"
        private var current: BacyEmbeddedNuance? = null
        fun permissionResult(code: Int) {
            if (code == 8271) current?.finishPermission()
        }
    }
    private val web = WebView(activity)
    private val layout = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL }
    private val handler = Handler(Looper.getMainLooper())
    private var disposed = false
    private var reviewing = false
    private var pending: PermissionRequest? = null
    private var dialog: AlertDialog? = null
    private fun trusted(uri: Uri): Boolean = uri.scheme == "https" && uri.host == HOST && (uri.port == -1 || uri.port == 443)
    private fun ready() = !disposed && web.url?.let { trusted(Uri.parse(it)) } == true
    private fun permissions(r: PermissionRequest): List<String> = r.resources.mapNotNull {
        when (it) {
            PermissionRequest.RESOURCE_AUDIO_CAPTURE -> Manifest.permission.RECORD_AUDIO
            PermissionRequest.RESOURCE_VIDEO_CAPTURE -> Manifest.permission.CAMERA
            else -> null
        }
    }.distinct()
    private fun finishPermission() {
        val request = pending ?: return
        pending = null
        if (ready() && trusted(request.origin) && permissions(request).all { activity.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }) request.grant(request.resources)
        else request.deny()
    }
    private fun result(id:String, value:Any?) {
        if(!ready()) return
        val json = if(value is Map<*,*>) JSONObject(value).toString()
            else JSONObject(mapOf("ok" to false,"message" to "No valid Android result.")).toString()
        web.evaluateJavascript("window.bacyFinishTool?.("+JSONObject.quote(id)+","+json+")",null)
    }
    private fun reject(id:String,message:String) = result(id,mapOf("ok" to false,"message" to message))
    private fun review(raw:String) {
        if(!ready() || reviewing || raw.length>4000 || !activity.hasWindowFocus()) return
        val payload=try { JSONObject(JSONTokener(raw).nextValue() as String) } catch(_:Exception){return}
        val id=payload.optString("id")
        val name=payload.optString("name")
        val args=payload.optJSONObject("args")?:return
        if(!id.matches(Regex("[A-Za-z0-9_.:-]{1,160}")) || name !in setOf("open_android_app","android_control","recall_bacy_memory","remember_bacy_fact"))return
        if(args.toString().length>1600){reject(id,"Arguments too long.");return}
        val map=mutableMapOf<String,Any?>()
        for(key in args.keys()){
            val v=args.opt(key)
            if(v is String || v is Number || v is Boolean) map[key]=v else {reject(id,"Invalid arguments.");return}
        }
        val bridge=BacyNuanceActivity.ownerBridge?:run{reject(id,"Android bridge unavailable.");return}
        reviewing=true
        dialog=AlertDialog.Builder(activity).setTitle("BACY: approve requested action")
            .setMessage(name+"\n"+args.toString(2)+"\nApprove only the action you requested.")
            .setNegativeButton("Deny"){_,_->reject(id,"Owner declined.");reviewing=false}
            .setPositiveButton("Approve"){_,_->
                if(!ready()){reviewing=false;return@setPositiveButton}
                web.evaluateJavascript("window.bacyToolPending?.("+JSONObject.quote(id)+") === true"){v->
                    if(v!="true"||!ready()){reject(id,"Request expired.");reviewing=false}
                    else bridge.invokeMethod("ownerApprovedTool",mapOf("name" to name,"args" to map),object:MethodChannel.Result{
                        override fun success(value:Any?){result(id,value);reviewing=false}
                        override fun error(code:String,message:String?,details:Any?){reject(id,"Android tool failed.");reviewing=false}
                        override fun notImplemented(){reject(id,"Android tool unavailable.");reviewing=false}
                    })
                }
            }.setOnCancelListener{reject(id,"Owner cancelled.");reviewing=false}.create()
        dialog?.show()
    }
    private val poll=object:Runnable{
        override fun run(){
            if(disposed)return
            if(ready()&&!reviewing&&activity.hasWindowFocus()) web.evaluateJavascript("window.__bacyAndroid=true;window.bacyTakeTool?.() ?? null"){raw->if(raw!=null&&raw!="null")review(raw)}
            handler.postDelayed(this,600)
        }
    }
    init{
        current=this
        web.settings.javaScriptEnabled=true
        web.settings.domStorageEnabled=true
        web.settings.allowFileAccess=false
        web.settings.allowContentAccess=false
        web.settings.mixedContentMode=WebSettings.MIXED_CONTENT_NEVER_ALLOW
        web.settings.mediaPlaybackRequiresUserGesture=false
        web.settings.userAgentString+=" BACY10Native/5"
        web.webViewClient=object:WebViewClient(){
            override fun shouldOverrideUrlLoading(view:WebView,request:WebResourceRequest):Boolean =
                !trusted(request.url)||request.url.path=="/android-action"
        }
        web.webChromeClient=object:WebChromeClient(){
            override fun onPermissionRequest(request:PermissionRequest){
                activity.runOnUiThread{
                    val allowed=permissions(request)
                    if(!ready()||!trusted(request.origin)||pending!=null||allowed.isEmpty()||
                       request.resources.any{it!=PermissionRequest.RESOURCE_AUDIO_CAPTURE&&it!=PermissionRequest.RESOURCE_VIDEO_CAPTURE}){request.deny()}
                    else{
                        val missing=allowed.filter{activity.checkSelfPermission(it)!=PackageManager.PERMISSION_GRANTED}
                        if(missing.isEmpty())request.grant(request.resources)
                        else{pending=request;activity.requestPermissions(missing.toTypedArray(),8271)}
                    }
                }
            }
            override fun onPermissionRequestCanceled(request:PermissionRequest){if(pending===request)pending=null}
        }
        val copy=Button(activity).apply{
            text="Copy session notes"
            setOnClickListener{
                if(ready())web.evaluateJavascript("document.getElementById('notes')?.value || ''"){raw->
                    val notes=try{JSONTokener(raw).nextValue() as String}catch(_:Exception){""}
                    if(notes.isBlank())Toast.makeText(activity,"No recorded notes. Enable session notes first.",Toast.LENGTH_SHORT).show()
                    else AlertDialog.Builder(activity).setTitle("Copy recorded session notes?")
                        .setMessage("Notes may contain private conversation text. Review before sharing.")
                        .setNegativeButton("Cancel",null)
                        .setPositiveButton("Copy"){_,_->
                            val clipboard=activity.getSystemService(Context.CLIPBOARD_SERVICE) as android.content.ClipboardManager
                            clipboard.setPrimaryClip(android.content.ClipData.newPlainText("BACY session notes",notes.take(50000)))
                        }.show()
                }
            }
        }
        layout.addView(copy)
        layout.addView(web,LinearLayout.LayoutParams(-1,0,1f))
        web.loadUrl("https://"+HOST+"/")
        handler.post(poll)
    }
    override fun getView():View=layout
    override fun dispose(){
        disposed=true
        handler.removeCallbacks(poll)
        dialog?.cancel()
        pending?.deny()
        pending=null
        if(current===this)current=null
        web.stopLoading()
        web.loadUrl("about:blank")
        layout.removeView(web)
        web.destroy()
    }
}
