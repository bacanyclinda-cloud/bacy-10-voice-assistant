package com.livekit.example.VoiceAssistant

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.os.Bundle
import android.webkit.PermissionRequest
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.os.Handler
import android.os.Looper
import android.app.AlertDialog
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import org.json.JSONTokener

/** Isolated web-based Nuance conversation surface; bounded foreground navigation actions with explicit native approval; no private file access. */
class BacyNuanceActivity : Activity() {
    companion object {
        var ownerBridge: MethodChannel? = null
    }
    private lateinit var web: WebView
    private val handler = Handler(Looper.getMainLooper())
    private var active = false
    private var reviewing = false
    private var dialog: AlertDialog? = null
    private val allowedTools = setOf("open_android_app","android_control","recall_bacy_memory","remember_bacy_fact")
    private fun trustedPage(): Boolean = ::web.isInitialized && web.url?.let { trusted(android.net.Uri.parse(it)) } == true
    private fun sendResult(id: String, output: Any?) {
        if (!trustedPage() || isDestroyed || isFinishing) return
        val data = if (output is Map<*, *>) JSONObject(output).toString()
            else JSONObject(mapOf("ok" to false,"message" to "BACY returned no valid result.")).toString()
        web.evaluateJavascript("window.bacyFinishTool?.("+JSONObject.quote(id)+","+data+")", null)
    }
    private fun decline(id: String, message: String) {
        sendResult(id,mapOf("ok" to false,"message" to message))
    }
    private fun review(raw: String) {
        if (!active || reviewing || !trustedPage() || raw.length>4000) return
        val payload = try { JSONObject(JSONTokener(raw).nextValue() as String) } catch (_: Exception) { return }
        val id=payload.optString("id")
        val name=payload.optString("name")
        val args=payload.optJSONObject("args")
        if (!id.matches(Regex("[A-Za-z0-9_.:-]{1,160}")) || name !in allowedTools || args==null) return
        if (args.toString().length>1600) { decline(id,"Arguments too long."); return }
        val map=mutableMapOf<String,Any?>()
        for (key in args.keys()) {
            val v=args.opt(key)
            if (v is String || v is Number || v is Boolean) map[key]=v
            else { decline(id,"Invalid arguments.");return }
        }
        val channel=ownerBridge
        if(channel==null){decline(id,"BACY device bridge is unavailable.");return}
        reviewing=true
        val label=when(name) {
            "recall_bacy_memory" -> "Share one saved memory with Nuance"
            "remember_bacy_fact" -> "Save a fact in BACY memory"
            "open_android_app" -> "Open an Android app"
            else -> "Run Android control"
        }
        dialog=AlertDialog.Builder(this).setTitle(label)
            .setMessage("Nuance requested:\n"+args.toString(2)+"\n\nApprove only if you requested this action.")
            .setNegativeButton("Deny") { _,_->decline(id,"Owner declined.");reviewing=false}
            .setPositiveButton("Approve") { _,_->
                if(!active || !trustedPage()){decline(id,"App is not active.");reviewing=false}
                else web.evaluateJavascript("window.bacyToolPending?.("+JSONObject.quote(id)+") === true"){ pending ->
                    if(pending!="true" || !active || !trustedPage()){
                        decline(id,"The request expired.");reviewing=false
                    }else channel.invokeMethod("ownerApprovedTool",mapOf("name" to name,"args" to map),object:MethodChannel.Result {
                        override fun success(result:Any?){sendResult(id,result);reviewing=false}
                        override fun error(code:String,message:String?,details:Any?){decline(id,"BACY tool failed.");reviewing=false}
                        override fun notImplemented(){decline(id,"BACY bridge unavailable.");reviewing=false}
                    })
                }
            }.setOnCancelListener { decline(id,"Owner cancelled.");reviewing=false }.create()
        dialog?.show()
    }
    private val poll=object:Runnable {
        override fun run(){
            if(!active || isDestroyed || isFinishing)return
            if(trustedPage() && !reviewing)web.evaluateJavascript("window.__bacyAndroid=true; window.bacyTakeTool?.() ?? null"){ raw ->
                if(raw!="null" && raw!=null)review(raw)
            }
            handler.postDelayed(this,600)
        }
    }
    override fun onResume(){super.onResume();active=true;handler.removeCallbacks(poll);handler.post(poll)}
    override fun onPause(){active=false;handler.removeCallbacks(poll);dialog?.cancel();dialog=null;super.onPause()}
    private val host = "bacy10-nuance-owner.loopsecure-bacanyclinda.workers.dev"
    private var pending: PermissionRequest? = null
    private fun trusted(uri: android.net.Uri): Boolean =
        uri.scheme == "https" && uri.host == host && (uri.port == -1 || uri.port == 443)
    private fun androidPermissions(r: PermissionRequest): List<String> =
        r.resources.mapNotNull { when(it) {
            PermissionRequest.RESOURCE_AUDIO_CAPTURE -> Manifest.permission.RECORD_AUDIO
            PermissionRequest.RESOURCE_VIDEO_CAPTURE -> Manifest.permission.CAMERA
            else -> null
        }}.distinct()
    private var actionPending = false
    private fun deliver(id: String, ok: Boolean, message: String) {
        if (isFinishing || isDestroyed || !trusted(android.net.Uri.parse(web.url ?: ""))) return
        val result = org.json.JSONObject().put("ok",ok).put("message",message)
        web.evaluateJavascript("window.bacyNativeResult?.(" + org.json.JSONObject.quote(id) + "," + result.toString() + ")",null)
    }
    private fun phoneAction(uri: android.net.Uri) {
        val id = uri.getQueryParameter("id") ?: return
        if (!id.matches(Regex("[a-zA-Z0-9_-]{1,96}"))) return
        val operation = uri.getQueryParameter("op") ?: ""
        val value = (uri.getQueryParameter("value") ?: "").trim()
        if (actionPending || value.length > 100 || value.any { it.isISOControl() }) {
            deliver(id,false,"Invalid action or another action is awaiting approval.");return
        }
        val intent = when(operation) {
            "open_app" -> {
                val query = android.content.Intent(android.content.Intent.ACTION_MAIN)
                    .addCategory(android.content.Intent.CATEGORY_LAUNCHER)
                val matches = packageManager.queryIntentActivities(query,0)
                    .filter { it.loadLabel(packageManager).toString().trim().equals(value,true) }
                if (matches.size != 1) null else android.content.Intent(android.content.Intent.ACTION_MAIN)
                    .addCategory(android.content.Intent.CATEGORY_LAUNCHER)
                    .setClassName(matches[0].activityInfo.packageName,matches[0].activityInfo.name)
            }
            "settings" -> {
                val target=when(value.lowercase(java.util.Locale.ROOT)) {
                    "wifi","wi-fi" -> android.provider.Settings.ACTION_WIFI_SETTINGS
                    "bluetooth" -> android.provider.Settings.ACTION_BLUETOOTH_SETTINGS
                    "display" -> android.provider.Settings.ACTION_DISPLAY_SETTINGS
                    "sound" -> android.provider.Settings.ACTION_SOUND_SETTINGS
                    "apps" -> android.provider.Settings.ACTION_APPLICATION_SETTINGS
                    "" -> android.provider.Settings.ACTION_SETTINGS
                    else -> null
                }
                target?.let { android.content.Intent(it) }
            }
            "camera" -> android.content.Intent(android.provider.MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA)
            "alarms" -> android.content.Intent(android.provider.AlarmClock.ACTION_SHOW_ALARMS)
            else -> null
        }
        if (intent == null) { deliver(id,false,"That exact app or setting is not available.");return }
        val label = when(operation) {"open_app" -> value; "settings" -> "Android settings "+value; "camera" -> "Camera"; else -> "Clock alarms"}
        actionPending = true
        val deadline = android.os.SystemClock.elapsedRealtime() + 20000L
        val dialog = android.app.AlertDialog.Builder(this).setTitle("BACY phone action")
            .setMessage("Open "+label+"?")
            .setPositiveButton("Open") { _, _ ->
                actionPending=false
                if (android.os.SystemClock.elapsedRealtime() > deadline || isFinishing || isDestroyed) { deliver(id,false,"Approval expired."); return@setPositiveButton }
                try { startActivity(intent);deliver(id,true,"Android accepted the request to open "+label+".") }
                catch (_: Exception) { deliver(id,false,"Android could not open it.") }
            }
            .setNegativeButton("Cancel") { _, _ -> actionPending=false;deliver(id,false,"Cancelled by owner.") }
            .setOnCancelListener { actionPending=false;deliver(id,false,"Cancelled by owner.") }.show()
        web.postDelayed({ if (dialog.isShowing) dialog.cancel() },20000L)
    }
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        web = WebView(this)
        web.settings.javaScriptEnabled = true
        web.settings.domStorageEnabled = true
        web.settings.userAgentString = web.settings.userAgentString + " BACY10Native/5"
        web.settings.allowFileAccess = false
        web.settings.allowContentAccess = false
        web.settings.mixedContentMode = android.webkit.WebSettings.MIXED_CONTENT_NEVER_ALLOW
        web.settings.mediaPlaybackRequiresUserGesture = false
        web.webViewClient = object: WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                if (!request.isForMainFrame) return !trusted(request.url)
                val uri = request.url
                if (trusted(uri) && uri.path == "/android-action") {
                    if (trusted(android.net.Uri.parse(view.url ?: ""))) phoneAction(uri)
                    return true
                }
                return !trusted(uri)
            }
        }
        web.webChromeClient = object: WebChromeClient() {
            override fun onPermissionRequest(request: PermissionRequest) {
                runOnUiThread {
                    val allowed = androidPermissions(request)
                    if (!trusted(request.origin) || pending != null || allowed.isEmpty() ||
                        request.resources.any { it != PermissionRequest.RESOURCE_AUDIO_CAPTURE && it != PermissionRequest.RESOURCE_VIDEO_CAPTURE }) {
                        request.deny()
                    } else {
                        val missing = allowed.filter { checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED }
                        if (missing.isEmpty()) request.grant(request.resources)
                        else {
                            pending = request
                            requestPermissions(missing.toTypedArray(), 781)
                        }
                    }
                }
            }
            override fun onPermissionRequestCanceled(request: PermissionRequest) {
                if (pending === request) pending = null
            }
        }
        val layout=android.widget.LinearLayout(this).apply { orientation=android.widget.LinearLayout.VERTICAL }
        val back=android.widget.Button(this).apply { text="Close Nuance"; setOnClickListener { finish() } }
        layout.addView(back)
        layout.addView(web, android.widget.LinearLayout.LayoutParams(-1,0,1f))
        setContentView(layout)
        web.loadUrl("https://"+host+"/")
    }
    override fun onRequestPermissionsResult(code:Int, permissions:Array<out String>, results:IntArray) {
        super.onRequestPermissionsResult(code,permissions,results)
        if (code==781) {
            val r=pending ?: return
            pending=null
            if (trusted(r.origin) && androidPermissions(r).all { checkSelfPermission(it)==PackageManager.PERMISSION_GRANTED })
                r.grant(r.resources)
            else r.deny()
        }
    }
    override fun onDestroy() {
        handler.removeCallbacks(poll);dialog?.cancel();dialog=null
        pending?.deny();pending=null
        if (::web.isInitialized) {
            web.stopLoading()
            web.loadUrl("about:blank")
            (web.parent as? android.view.ViewGroup)?.removeView(web)
            web.destroy()
        }
        super.onDestroy()
    }
}
