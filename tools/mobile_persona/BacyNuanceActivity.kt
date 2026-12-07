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

/** Isolated web-based Nuance conversation surface; no native JS bridge or private file access. */
class BacyNuanceActivity : Activity() {
    private lateinit var web: WebView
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
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        web = WebView(this)
        web.settings.javaScriptEnabled = true
        web.settings.domStorageEnabled = true
        web.settings.allowFileAccess = false
        web.settings.allowContentAccess = false
        web.settings.mixedContentMode = android.webkit.WebSettings.MIXED_CONTENT_NEVER_ALLOW
        web.settings.mediaPlaybackRequiresUserGesture = false
        web.webViewClient = object: WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
                request.isForMainFrame && !trusted(request.url)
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
