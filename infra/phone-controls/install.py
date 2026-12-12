"""Install extended Android phone controls in the generated mobile tree."""
from pathlib import Path
import sys
mobile=Path(sys.argv[1])
main=mobile/"android/app/src/main"
native=main/"kotlin/com/livekit/example/VoiceAssistant"
def write(path,text):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(text,encoding="utf-8")
def replace(path,old,new):
    data=path.read_text()
    assert data.count(old)==1,(path,old)
    write(path,data.replace(old,new,1))
replace(mobile/"pubspec.yaml","version: 4.0.1+45","version: 4.1.0+46")
gradle=mobile/"android/app/build.gradle"
replace(gradle,'"za.co.bacy10.personalassistant.v4plus"','"za.co.bacy10.personalassistant.controls"')
with gradle.open("a") as f:
    f.write("""
dependencies {
    implementation 'androidx.camera:camera-camera2:1.4.2'
    implementation 'androidx.camera:camera-lifecycle:1.4.2'
    implementation 'androidx.camera:camera-view:1.4.2'
}
""")
manifest=main/"AndroidManifest.xml"
replace(manifest,'android:label="BACY-10 V4 Plus"','android:label="BACY 10 Controls"')
xml=manifest.read_text()
perms=["MODIFY_AUDIO_SETTINGS","ACCESS_NOTIFICATION_POLICY","WRITE_SETTINGS","SCHEDULE_EXACT_ALARM","RECEIVE_BOOT_COMPLETED","POST_NOTIFICATIONS","PACKAGE_USAGE_STATS","READ_CONTACTS","CALL_PHONE","SEND_SMS","CAMERA","health.READ_STEPS","health.READ_HEART_RATE"]
add="".join(f'<uses-permission android:name="android.permission.{p}" />\n' for p in perms if f'"android.permission.{p}"' not in xml)
replace(manifest,"<application",add+'<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="28" />\n<application')
replace(manifest,"</application>", """<activity android:name=".PortraitActivity" android:exported="false" android:theme="@android:style/Theme.Material.NoActionBar" />
<activity android:name=".HealthNotice" android:exported="false"/>
<activity-alias android:name=".ViewPermissionUsageActivity" android:exported="true" android:targetActivity=".HealthNotice" android:permission="android.permission.START_VIEW_PERMISSION_USAGE">
<intent-filter><action android:name="android.intent.action.VIEW_PERMISSION_USAGE"/><category android:name="android.intent.category.HEALTH_PERMISSIONS"/></intent-filter>
</activity-alias>
<service android:name=".BacyNotices" android:label="BACY 10 notification controls" android:permission="android.permission.BIND_NOTIFICATION_LISTENER_SERVICE" android:exported="false">
<intent-filter><action android:name="android.service.notification.NotificationListenerService"/></intent-filter>
</service>
<receiver android:name=".ClockSignal" android:exported="false"><intent-filter><action android:name="android.intent.action.BOOT_COMPLETED"/></intent-filter></receiver>
<receiver android:name=".BacyWidget" android:exported="false">
<intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE"/></intent-filter>
<meta-data android:name="android.appwidget.provider" android:resource="@xml/bacy_widget"/>
</receiver>
</application>""")
write(main/"res/xml/bacy_widget.xml", """<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android" android:minWidth="144dp" android:minHeight="60dp" android:updatePeriodMillis="0" android:resizeMode="horizontal|vertical" android:initialLayout="@layout/bacy_tile" android:widgetCategory="home_screen"/>""")
write(main/"res/layout/bacy_tile.xml", """<TextView xmlns:android="http://schemas.android.com/apk/res/android" android:id="@+id/bacy_label" android:layout_height="match_parent" android:layout_width="match_parent" android:background="#102038" android:textColor="#A3EBFF" android:gravity="center" android:textSize="17sp" android:padding="10dp" android:text="BACY 10"/>""")
needle='"list_apps" -> {'
replace(native/"MainActivity.kt",needle,'"extended" -> Controls(this,call).run()\n                                '+needle)
write(native/"Controls.kt",r'''package com.livekit.example.VoiceAssistantFlutter

import android.Manifest
import android.app.*
import android.appwidget.*
import android.content.*
import android.content.pm.PackageManager
import android.media.*
import android.media.session.MediaSessionManager
import android.net.Uri
import android.os.*
import android.provider.*
import android.service.notification.NotificationListenerService
import android.telecom.TelecomManager
import android.widget.*
import io.flutter.plugin.common.MethodCall
import java.util.Calendar
import org.json.JSONObject

private const val flag = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
private fun Context.launchApp() = packageManager.getLaunchIntentForPackage(packageName)!!
private fun Context.prefs() = getSharedPreferences("bacy_controls",Context.MODE_PRIVATE)

class Controls(private val a: Activity, private val cmd: MethodCall) {
    private val am = a.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val nm = a.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    private val cr = a.contentResolver
    private val op = cmd.argument<String>("control").orEmpty()
    private val n = cmd.argument<Int>("value") ?: -1
    private val text = cmd.argument<String>("label").orEmpty().trim().also { require(it.length<=500) { "Use at most 500 characters." } }
    private val target = cmd.argument<String>("target").orEmpty().trim().take(140)
    private val sdk = Build.VERSION.SDK_INT
    private fun open(intent: Intent, message:String): String {
        a.startActivity(intent)
        return message
    }
    private fun page(action:String) = open(Intent(action),"Opened Android settings. Complete the change there.")
    private fun permit(p:String):Boolean {
        if (sdk<23 || a.checkSelfPermission(p)==PackageManager.PERMISSION_GRANTED) return true
        a.requestPermissions(arrayOf(p),7154)
        return false
    }
    private fun confirm(title:String, body:String, action:()->Unit):String {
        AlertDialog.Builder(a).setTitle(title).setMessage(body).setNegativeButton("Cancel",null)
          .setPositiveButton("Continue"){_,_->try {action()} catch(e:Exception) {
              Toast.makeText(a,"Action failed: "+e.message,Toast.LENGTH_LONG).show()
          }}.show()
        return "Awaiting your confirmation on the phone."
    }
    fun run():String {
        val uri=Uri.parse("package:"+a.packageName)
        val streams=mapOf("media" to 3,"notification" to 5,"ring" to 2,"alarm" to 4)
        fun level(name:String,id:Int)="$name "+am.getStreamVolume(id)+"/"+am.getStreamMaxVolume(id)
        val bright=Settings.System.SCREEN_BRIGHTNESS
        val mode=Settings.System.SCREEN_BRIGHTNESS_MODE
        fun get(key:String)=Settings.System.getInt(cr,key,0)
        fun put(key:String,v:Int) { check(Settings.System.putInt(cr,key,v)) }
        return when(op) {
            "volume_levels" -> streams.entries.joinToString { level(it.key,it.value) }
            "ring_status" -> listOf("Silent","Vibrate","Ring").getOrNull(am.ringerMode)?:"Unknown"
            "volume_up","volume_down","mute","unmute","volume_percent","volume_level" -> {
                val stream=streams[target]
                if (stream==null && target.isNotBlank() && target!="overall") return "Choose media, notification, ring or alarm."
                if (op.startsWith("volume_p") || op=="volume_level") {
                    val id=stream?:return "Choose a volume stream."
                    val max=am.getStreamMaxVolume(id)
                    val value=if (op=="volume_percent" && n in 0..100) (max*n+50)/100
                              else if(op=="volume_level" && n in 0..max)n else return "Invalid level. Maximum $max, or specify 0 to 100 percent."
                    am.setStreamVolume(id,value,AudioManager.FLAG_SHOW_UI)
                    level(target,id)
                } else {
                    val dir=when(op){"mute"-> -100;"unmute"->100;"volume_up"->1;else-> -1}
                    if(stream==null) am.adjustVolume(dir,AudioManager.FLAG_SHOW_UI)
                    else am.adjustStreamVolume(stream,dir,AudioManager.FLAG_SHOW_UI)
                    "Requested $op on "+(target.ifBlank{"active stream"})+". "+streams.entries.joinToString {level(it.key,it.value)}
                }
            }
            "battery" -> {
                val b=a.registerReceiver(null,IntentFilter(Intent.ACTION_BATTERY_CHANGED))?:return "Battery data unavailable."
                val scale=b.getIntExtra("scale",100).coerceAtLeast(1)
                "Battery "+(100*b.getIntExtra("level",0)/scale)+"%, "+when(b.getIntExtra("status",1)){2->"charging";5->"full";else->"not charging"}
            }
            "brightness" -> "Brightness "+((get(bright)*100+127)/255)+"%, adaptive "+(get(mode)==1)
            "brightness_up","brightness_down","brightness_set","adaptive","rotate" -> {
                if (sdk>=23 && !Settings.System.canWrite(a)) return open(Intent(Settings.ACTION_MANAGE_WRITE_SETTINGS,uri),"Allow modify system settings and repeat.")
                when(op) {
                    "adaptive","rotate" -> {
                        require(n in 0..1)
                        val key=if(op=="adaptive")mode else Settings.System.ACCELEROMETER_ROTATION
                        put(key,n)
                        "$op is "+if(get(key)==1)"on" else "off"
                    }
                    else -> {
                        val v=when(op){"brightness_up"->get(bright)+26;"brightness_down"->get(bright)-26
                            else->{require(n in 0..100);(n*255+50)/100}}
                        put(mode,0)
                        put(bright,v.coerceIn(1,255))
                        "Manual brightness "+((get(bright)*100+127)/255)+"%"
                    }
                }
            }
            "dnd" -> {
                require(n in 0..1)
                if(sdk<23 || !nm.isNotificationPolicyAccessGranted) return page(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                nm.setInterruptionFilter(if(n==1)NotificationManager.INTERRUPTION_FILTER_PRIORITY else NotificationManager.INTERRUPTION_FILTER_ALL)
                "Requested Do Not Disturb "+if(n==1)"on. Other Android rules may apply." else "off. Other Android rules may remain active."
            }
            "settings" -> page(when(target){
                "storage"->Settings.ACTION_INTERNAL_STORAGE_SETTINGS
                "night"->"android.settings.NIGHT_DISPLAY_SETTINGS"
                "dark","display"->Settings.ACTION_DISPLAY_SETTINGS
                "data"->"android.settings.DATA_USAGE_SETTINGS"
                "wifi"->Settings.ACTION_WIFI_SETTINGS
                "bluetooth"->Settings.ACTION_BLUETOOTH_SETTINGS
                "airplane"->Settings.ACTION_AIRPLANE_MODE_SETTINGS
                "nfc"->Settings.ACTION_NFC_SETTINGS
                "battery"->Settings.ACTION_BATTERY_SAVER_SETTINGS
                "accessibility"->Settings.ACTION_ACCESSIBILITY_SETTINGS
                "location"->Settings.ACTION_LOCATION_SOURCE_SETTINGS
                "sound"->Settings.ACTION_SOUND_SETTINGS
                else->Settings.ACTION_SETTINGS
            })
            "mobile_data" -> dataUsage()
            "lock","screenshot","power_menu" -> {
                val service=BacyAccessibilityService.instance?:return page(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                val id=when(op){"lock"->8;"screenshot"->9;else->6}
                if(id>=8 && sdk<28)return "Requires Android 9."
                if(service.performGlobalAction(id)) "Android accepted $op. Choose power off or restart yourself if the power menu opened." else "Android declined $op."
            }
            "photo","selfie" -> {
                if (!permit(Manifest.permission.CAMERA))return "Grant camera permission then repeat."
                if(sdk<29 && !permit(Manifest.permission.WRITE_EXTERNAL_STORAGE))return "Allow gallery storage then repeat."
                open(Intent(a,PortraitActivity::class.java).putExtra("front",op=="selfie").putExtra("seconds",n.coerceIn(0,60)),"Opened the visible camera. Watch the countdown or cancel on screen.")
            }
            "video" -> open(Intent(MediaStore.ACTION_VIDEO_CAPTURE),"Video camera opened. Start and stop recording there.")
            "clock" -> ClockStore(a).act(target,text,n,cmd.argument<String>("days").orEmpty())
            "clock_snooze" -> open(Intent(AlarmClock.ACTION_SNOOZE_ALARM).putExtra(AlarmClock.EXTRA_ALARM_SNOOZE_DURATION,n.coerceAtLeast(1)),"Requested snooze from Clock.")
            "clock_dismiss" -> open(Intent(AlarmClock.ACTION_DISMISS_ALARM).putExtra(AlarmClock.EXTRA_ALARM_SEARCH_MODE,AlarmClock.ALARM_SEARCH_MODE_NEXT),"Requested dismissal from Clock.")
            "send_sms" -> {
                val number=target.replace(Regex("[ ()-]"),"")
                if(!number.matches(Regex("[+]?[0-9]{3,18}"))||text.isBlank()||text.length>=500)
                    return "Provide a valid number and a message under 500 characters."
                if(!permit(Manifest.permission.SEND_SMS))return "Grant SMS access if available, or use a Messages draft instead."
                confirm("Send SMS to $number?",text+"\\n\\nCarrier charges may apply."){
                    val sms=android.telephony.SmsManager.getDefault()
                    val parts=sms.divideMessage(text)
                    sms.sendMultipartTextMessage(number,null,parts,null,null)
                    Toast.makeText(a,"Submitted to carrier. Delivery unverified.",Toast.LENGTH_LONG).show()
                }
            }
            "call","speaker","video_call" -> call()
            "notifications","reply" -> notifications()
            "seek","replay" -> {
                val sm=a.getSystemService(Context.MEDIA_SESSION_SERVICE) as MediaSessionManager
                val c=try{sm.getActiveSessions(ComponentName(a,BacyNotices::class.java)).firstOrNull()}catch(e:SecurityException){return page(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)}
                    ?:return "No active media session."
                val s=c.playbackState?:return "No playback position."
                if (s.actions and android.media.session.PlaybackState.ACTION_SEEK_TO == 0L)return "This player does not support seeking."
                val offset=if(s.lastPositionUpdateTime>0 && s.state==3)((SystemClock.elapsedRealtime()-s.lastPositionUpdateTime)*s.playbackSpeed).toLong() else 0L
                c.transportControls.seekTo(if(op=="replay")0L else (s.position+offset+n*1000L).coerceAtLeast(0))
                "Sent position request to the active player."
            }
            "music" -> open(Intent(MediaStore.INTENT_ACTION_MEDIA_PLAY_FROM_SEARCH).putExtra(SearchManager.QUERY,text),"Requested playback from a compatible music app.")
            "identify" -> open(Intent("com.google.android.googlequicksearchbox.MUSIC_SEARCH"),"Opened music recognition.")
            "workout" -> open(Intent(when(target){
                "pause"->"vnd.google.fitness.PAUSE"
                "resume"->"vnd.google.fitness.RESUME"
                "stop"->"vnd.google.fitness.STOP_TRACKING"
                else->"vnd.google.fitness.TRACK"
            }).setType("vnd.google.fitness.activity/"+text.ifBlank{"other"}),"Requested workout control. Check your fitness app.")
            "routine","home" -> open(Intent(Intent.ACTION_ASSIST).putExtra(Intent.EXTRA_TEXT,text),"Requested the configured assistant. Confirm or repeat the command there.")
            "health" -> HealthData.read(a,target)
            "widget" -> {
                if(sdk<26)return "Widget pinning requires Android 8."
                BacyWidget.pin(a,text)
            }
            else -> "Unknown control."
        }
    }

    private fun dataUsage():String {
        if (sdk<23) return "Android 6 required."
        val ops=a.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        if(ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS,android.os.Process.myUid(),a.packageName)!=AppOpsManager.MODE_ALLOWED)
            return page(Settings.ACTION_USAGE_ACCESS_SETTINGS)
        Thread {
            val result=try {
                val api=a.getSystemService(android.app.usage.NetworkStatsManager::class.java)
                val now=System.currentTimeMillis()
                val start=Calendar.getInstance().apply{set(Calendar.DAY_OF_MONTH,1);set(Calendar.HOUR_OF_DAY,0);set(Calendar.MINUTE,0);set(Calendar.SECOND,0)}
                val counts=mutableMapOf<Int,Long>()
                val stats=api.querySummary(0,null,start.timeInMillis,now)
                try {
                    val bucket=android.app.usage.NetworkStats.Bucket()
                    while(stats.hasNextBucket()){
                        stats.getNextBucket(bucket)
                        counts[bucket.uid]=(counts[bucket.uid]?:0L)+bucket.rxBytes+bucket.txBytes
                    }
                } finally {stats.close()}
                counts.entries.sortedByDescending{it.value}.map{
                    val names=a.packageManager.getPackagesForUid(it.key)?.joinToString()?:"UID "+it.key
                    names+"  "+android.text.format.Formatter.formatFileSize(a,it.value)
                }.filter{it.contains(target,true)}.joinToString("\n").ifBlank{"No matching data"}
            } catch(e:Exception){"Android did not provide usage. Check Data Usage in Settings."}
            a.runOnUiThread{if(!a.isFinishing) AlertDialog.Builder(a).setTitle("Mobile data this month").setMessage(result).setPositiveButton("Close",null).show()}
        }.start()
        return "Requested this month's usage by app on your phone."
    }
    private fun call():String {
        var number=target
        if(!number.matches(Regex("[+0-9 ()-]{3,30}"))){
            if(target.isBlank())return "Specify a contact or number."
            if(!permit(Manifest.permission.READ_CONTACTS))return "Allow contacts then repeat."
            val numbers=mutableSetOf<String>()
            cr.query(ContactsContract.CommonDataKinds.Phone.CONTENT_URI,arrayOf("data1"),"display_name = ? COLLATE NOCASE",arrayOf(target),null)?.use{
                while(it.moveToNext())it.getString(0)?.let{v->numbers.add(v)}
            }
            if(numbers.size!=1)return "No unique match. Give the exact contact name or number."
            number=numbers.first()
        }
        number=number.replace(Regex("[ ()-]"),"")
        if(!number.matches(Regex("[+]?[0-9]{3,18}")))return "Invalid number."
        if(!permit(Manifest.permission.CALL_PHONE))return "Grant phone permission then repeat."
        return confirm("Place call?",target+"\n"+number+" · "+op){
            val extras=Bundle()
            extras.putBoolean(TelecomManager.EXTRA_START_CALL_WITH_SPEAKERPHONE,op=="speaker")
            if(op=="video_call")extras.putInt(TelecomManager.EXTRA_START_CALL_WITH_VIDEO_STATE,3)
            (a.getSystemService(Context.TELECOM_SERVICE) as TelecomManager).placeCall(Uri.fromParts("tel",number,null),extras)
        }
    }
    private fun notifications():String {
        val listener=BacyNotices.active?:return page(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
        if((a.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager).isKeyguardLocked)return "Unlock your phone to review notifications."
        val rows=listener.activeNotifications.filter{it.notification.visibility!=Notification.VISIBILITY_SECRET && it.notification.category!=Notification.CATEGORY_SERVICE}
        fun summary(row:android.service.notification.StatusBarNotification):String{
            val b=row.notification.extras
            return row.packageName+" · "+(b.getCharSequence(Notification.EXTRA_TITLE)?:"")+"\n"+(b.getCharSequence(Notification.EXTRA_TEXT)?:"")
        }
        val found=rows.filter{summary(it).contains(target,true)}.take(20)
        if(found.isEmpty())return "No matching visible notifications."
        if(op=="notifications"){
            val lines=found.map{summary(it).take(600)}
            AlertDialog.Builder(a).setTitle("Notifications · private on device")
                .setMessage(lines.joinToString("\n\n")).setNegativeButton("Close",null)
                .setPositiveButton("Read aloud"){_,_-> BacyNotices.speak(a,lines.joinToString(". ").take(3800))}.show()
            return "Notifications displayed locally. Tap Read aloud to hear them."
        }
        if(target.isBlank() || found.size!=1 || text.isBlank())return "Specify one notification and a reply."
        val action=found.first().notification.actions?.firstOrNull{it.remoteInputs?.any{r->r.allowFreeFormInput}==true}?:return "No inline reply available."
        val input=action.remoteInputs!!.first{it.allowFreeFormInput}
        return confirm("Reply?",summary(found.first())+"\n\nSend: "+text){
            val intent=Intent()
            RemoteInput.addResultsToIntent(arrayOf(input),intent,Bundle().apply{putCharSequence(input.resultKey,text)})
            action.actionIntent.send(a,0,intent)
        }
    }
}

class BacyNotices:NotificationListenerService(){
    companion object {
        var active:BacyNotices?=null
        private var voice:android.speech.tts.TextToSpeech?=null
        fun speak(c:Context,s:String){
            voice?.shutdown()
            voice=android.speech.tts.TextToSpeech(c.applicationContext){status->
                if(status==0)voice?.speak(s,0,null,"read")
            }
        }
    }
    override fun onListenerConnected(){active=this}
    override fun onListenerDisconnected(){active=null}
    override fun onDestroy(){active=null;voice?.shutdown();super.onDestroy()}
}
''')
write(native/"VoiceFeatures.kt",r'''package com.livekit.example.VoiceAssistantFlutter

import android.app.*
import android.appwidget.*
import android.content.*
import android.os.*
import android.widget.*
import android.view.*
import android.provider.MediaStore
import androidx.camera.core.*
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import android.health.connect.HealthConnectManager
import android.health.connect.TimeInstantRangeFilter
import android.health.connect.ReadRecordsRequestUsingFilters
import android.health.connect.ReadRecordsResponse
import android.health.connect.datatypes.HeartRateRecord
import android.health.connect.datatypes.StepsRecord
import android.health.connect.HealthConnectException

class PortraitActivity:androidx.activity.ComponentActivity(){
    private val handler=Handler(Looper.getMainLooper())
    private var provider:ProcessCameraProvider?=null
    override fun onCreate(state:Bundle?){
        super.onCreate(state)
        val preview=PreviewView(this)
        val label=TextView(this).apply{
            text="Preparing camera";textSize=26f;gravity=Gravity.CENTER
            setTextColor(-1);setBackgroundColor(0x99000000.toInt())
        }
        val cancel=Button(this).apply{text="Cancel";setOnClickListener{finish()}}
        val frame=FrameLayout(this)
        frame.addView(preview)
        frame.addView(label,FrameLayout.LayoutParams(-1,-2,Gravity.CENTER))
        frame.addView(cancel,FrameLayout.LayoutParams(-1,-2,Gravity.BOTTOM))
        setContentView(frame)
        val executor=ContextCompat.getMainExecutor(this)
        val camera=ProcessCameraProvider.getInstance(this)
        camera.addListener({
            if(!isFinishing && !isDestroyed) try{
                val p=camera.get()
                provider=p
                val lens=if(intent.getBooleanExtra("front",false))CameraSelector.DEFAULT_FRONT_CAMERA else CameraSelector.DEFAULT_BACK_CAMERA
                val view=Preview.Builder().build()
                view.setSurfaceProvider(preview.surfaceProvider)
                val capture=ImageCapture.Builder().build()
                p.bindToLifecycle(this,lens,view,capture)
                var seconds=intent.getIntExtra("seconds",3).coerceIn(0,60)
                fun tick(){
                    if(isFinishing || isDestroyed)return
                    if(seconds>0){label.text="Photo in "+seconds--;handler.postDelayed({tick()},1000);return}
                    label.text="Taking photo"
                    val values=ContentValues().apply {
                        put(MediaStore.Images.Media.DISPLAY_NAME,"BACY_"+System.currentTimeMillis()+".jpg")
                        put(MediaStore.Images.Media.MIME_TYPE,"image/jpeg")
                        if(Build.VERSION.SDK_INT>=29)put(MediaStore.Images.Media.RELATIVE_PATH,"Pictures/BACY10")
                    }
                    val output=ImageCapture.OutputFileOptions.Builder(contentResolver,MediaStore.Images.Media.EXTERNAL_CONTENT_URI,values).build()
                    capture.takePicture(output,executor,object:ImageCapture.OnImageSavedCallback{
                        override fun onImageSaved(result:ImageCapture.OutputFileResults){
                            Toast.makeText(this@PortraitActivity,"Photo saved",Toast.LENGTH_SHORT).show()
                            finish()
                        }
                        override fun onError(error:ImageCaptureException){label.text="Photo failed. Check camera and gallery permissions."}
                    })
                }
                handler.postDelayed({tick()},600)
            }catch(e:Exception){label.text="Camera unavailable."}
        },executor)
    }
    override fun onStop(){handler.removeCallbacksAndMessages(null);provider?.unbindAll();super.onStop();finish()}
}

class BacyWidget: AppWidgetProvider(){
    companion object{
        fun pin(c:Context,text:String):String{
            val wm=AppWidgetManager.getInstance(c)
            if(!wm.isRequestPinAppWidgetSupported)return "Use the launcher's widget picker."
            val cb=PendingIntent.getBroadcast(c,System.nanoTime().toInt(),Intent(c,BacyWidget::class.java)
                .setAction("bacy.pin").putExtra("caption",text.take(100)),PendingIntent.FLAG_ONE_SHOT or PendingIntent.FLAG_MUTABLE)
            return if(wm.requestPinAppWidget(ComponentName(c,BacyWidget::class.java),null,cb)) "Confirm the widget on your launcher." else "Launcher refused the widget."
        }
    }
    override fun onReceive(c:Context,i:Intent){
        if(i.action!="bacy.pin"){super.onReceive(c,i);return}
        val id=i.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID,-1)
        if(id>0){
            c.getSharedPreferences("captions",0).edit().putString(id.toString(),i.getStringExtra("caption")).apply()
            onUpdate(c,AppWidgetManager.getInstance(c),intArrayOf(id))
        }
    }
    override fun onUpdate(c:Context,m:AppWidgetManager,ids:IntArray){
        for(id in ids){
            val rv=RemoteViews(c.packageName,R.layout.bacy_tile)
            val caption=c.getSharedPreferences("captions",0).getString(id.toString(),"").orEmpty()
            rv.setTextViewText(R.id.bacy_label,caption.ifBlank{"Talk to BACY 10"})
            rv.setOnClickPendingIntent(R.id.bacy_label,PendingIntent.getActivity(c,0,c.packageManager.getLaunchIntentForPackage(c.packageName),PendingIntent.FLAG_IMMUTABLE))
            m.updateAppWidget(id,rv)
        }
    }
    override fun onDeleted(c:Context,ids:IntArray){for(id in ids)c.getSharedPreferences("captions",0).edit().remove(id.toString()).apply()}
}

object HealthData {
    fun read(a:Activity,kind:String):String {
        if(Build.VERSION.SDK_INT<34)return "Open your fitness app. Native health reads need Android 14 or newer."
        return HealthReader.read(a,kind)
    }
}
object HealthReader {
    fun read(a:Activity,kind:String):String {
        val steps=kind=="steps"
        val permission="android.permission.health."+(if(steps)"READ_STEPS" else "READ_HEART_RATE")
        if(a.checkSelfPermission(permission)!=0){
            a.requestPermissions(arrayOf(permission),7438)
            return "Allow the requested Health Connect permission and ask again."
        }
        val hc=a.getSystemService(HealthConnectManager::class.java)?:return "Health Connect unavailable."
        val start=java.time.LocalDate.now().atStartOfDay(java.time.ZoneId.systemDefault()).toInstant()
        val range=TimeInstantRangeFilter.Builder().setStartTime(start).setEndTime(java.time.Instant.now()).build()
        fun show(value:String){if(!a.isFinishing)AlertDialog.Builder(a).setTitle("Health Connect · today").setMessage(value).setPositiveButton("OK",null).show()}
        if(steps){
            val req=android.health.connect.AggregateRecordsRequest.Builder<Long>(range).addAggregationType(StepsRecord.STEPS_COUNT_TOTAL).build()
            hc.aggregate<Long>(req,a.mainExecutor,object:OutcomeReceiver<android.health.connect.AggregateRecordsResponse<Long>,HealthConnectException>{
                override fun onResult(r:android.health.connect.AggregateRecordsResponse<Long>){show(r.get(StepsRecord.STEPS_COUNT_TOTAL)?.let{"$it steps"}?:"No steps recorded.")}
                override fun onError(e:HealthConnectException){show("Check Health Connect access.")}
            })
        }else{
            val req=ReadRecordsRequestUsingFilters.Builder(HeartRateRecord::class.java).setTimeRangeFilter(range).setAscending(false).setPageSize(1).build()
            hc.readRecords(req,a.mainExecutor,object:OutcomeReceiver<ReadRecordsResponse<HeartRateRecord>,HealthConnectException>{
                override fun onResult(r:ReadRecordsResponse<HeartRateRecord>){
                    val sample=r.records.firstOrNull()?.samples?.maxByOrNull{it.time}
                    show(if(sample==null)"No heart rate recorded today." else "${sample.beatsPerMinute} bpm at "+sample.time.atZone(java.time.ZoneId.systemDefault()).toLocalTime())
                }
                override fun onError(e:HealthConnectException){show("Check Health Connect access.")}
            })
        }
        return "Checking today's Health Connect data locally on your phone."
    }
}
class HealthNotice:Activity(){
    override fun onCreate(state:Bundle?){
        super.onCreate(state)
        setContentView(TextView(this).apply{
            setPadding(44,100,44,44);textSize=18f
            text="BACY 10 and Health Connect\n\nSteps and heart rate are read only on request for today and displayed locally. No readings are sent through the health tool to the voice agent. Do not share your screen while viewing private data. Revoke access at any time in Health Connect."
        })
    }
}
''')
write(native/"BacyClock.kt",r'''package com.livekit.example.VoiceAssistantFlutter

import android.app.*
import android.content.*
import android.os.*
import android.provider.Settings
import android.net.Uri
import java.util.Calendar
import org.json.JSONObject

class ClockSignal:BroadcastReceiver(){
    override fun onReceive(c:Context,i:Intent){
        val store=ClockStore(c)
        when(i.action){
            "fire"->store.fire(i.getStringExtra("key")?:return,i.getLongExtra("due",-1))
            "dismiss"->store.dismiss(i.getStringExtra("key")?:return)
            else->store.restore()
        }
    }
}
class ClockStore(private val c:Context){
    private val prefs=c.getSharedPreferences("bacy_clock",0)
    private val manager=c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    private val nm=c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    private val now get()=System.currentTimeMillis()
    private val immutable=PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    private fun load(k:String)=prefs.getString(k,null)?.let{JSONObject(it)}
    private fun keys()=prefs.all.keys.filter{it.startsWith("alarm:")||it.startsWith("timer:")}
    private fun save(k:String,o:JSONObject){prefs.edit().putString(k,o.toString()).apply()}
    private fun signal(k:String,due:Long,action:String="fire"):PendingIntent{
        val i=Intent(c,ClockSignal::class.java).setAction(action).setData(Uri.fromParts("bacy",k,null)).putExtra("key",k).putExtra("due",due)
        return PendingIntent.getBroadcast(c,0,i,immutable)
    }
    private fun next(o:JSONObject):Long{
        val cal=Calendar.getInstance()
        cal.set(Calendar.HOUR_OF_DAY,o.getInt("minute")/60)
        cal.set(Calendar.MINUTE,o.getInt("minute")%60)
        cal.set(Calendar.SECOND,0);cal.set(Calendar.MILLISECOND,0)
        val days=o.optString("days")
        repeat(8){
            val day=(cal.get(Calendar.DAY_OF_WEEK)+5)%7+1
            if(cal.timeInMillis>now && (days.isBlank() || days.contains(day.toString()))) return cal.timeInMillis
            cal.add(Calendar.DAY_OF_MONTH,1)
        }
        error("Specify weekdays 1 through 7.")
    }
    private fun schedule(k:String,o:JSONObject,due:Long){
        val pi=signal(k,due)
        if(Build.VERSION.SDK_INT>=31 && !manager.canScheduleExactAlarms())error("Enable Alarms and reminders for BACY 10.")
        if(k.startsWith("alarm:")){
            val view=PendingIntent.getActivity(c,0,c.packageManager.getLaunchIntentForPackage(c.packageName),immutable)
            manager.setAlarmClock(AlarmManager.AlarmClockInfo(due,view),pi)
        }else if(Build.VERSION.SDK_INT>=23)manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,due,pi)
        else manager.setExact(AlarmManager.RTC_WAKEUP,due,pi)
        save(k,o.put("due",due).put("state","active"))
    }
    fun restore(){
        keys().forEach{k->runCatching{
            val o=load(k)!!
            if(o.optString("state")=="active"){
                val due=o.getLong("due")
                if(due>now)schedule(k,o,due)
                else if(o.optString("days").isNotEmpty())schedule(k,o,next(o))
                else save(k,o.put("state","expired"))
            }
        }}
    }
    fun fire(k:String,due:Long){
        val o=load(k)?:return
        if(o.optString("state")!="active"||o.optLong("due")!=due)return
        save(k,o.put("state","ringing"))
        if(o.optString("days").isNotBlank())runCatching{schedule(k,o,next(o))}
        val sound=android.media.RingtoneManager.getDefaultUri(android.media.RingtoneManager.TYPE_ALARM)
        val b=if(Build.VERSION.SDK_INT>=26){
            val channel=NotificationChannel("clock","Timers and alarms",NotificationManager.IMPORTANCE_HIGH)
            channel.setSound(sound,android.media.AudioAttributes.Builder().setUsage(android.media.AudioAttributes.USAGE_ALARM).build())
            nm.createNotificationChannel(channel)
            Notification.Builder(c,"clock").setTimeoutAfter(120000)
        }else Notification.Builder(c).setSound(sound)
        val dismiss=signal(k,due,"dismiss")
        val notification=b.setSmallIcon(android.R.drawable.ic_lock_idle_alarm).setContentTitle(k.substringAfter(':'))
          .setContentText("BACY 10 · Tap to dismiss").setCategory(Notification.CATEGORY_ALARM)
          .setAutoCancel(true).setContentIntent(dismiss).setDeleteIntent(dismiss).build()
        if(Build.VERSION.SDK_INT>=26)notification.flags=notification.flags or Notification.FLAG_INSISTENT
        nm.notify(k,7,notification)
    }
    fun dismiss(k:String){
        nm.cancel(k,7)
        val o=load(k)?:return
        if(o.optString("state")=="ringing")save(k,o.put("state","done"))
    }
    private fun describe(k:String):String{
        val o=load(k)?:return "Unknown"
        val s=o.optString("state")
        val time=if(s=="active" && k.startsWith("alarm:")) java.text.DateFormat.getDateTimeInstance().format(java.util.Date(o.getLong("due")))
            else if(s=="active")"${(o.getLong("due")-now).coerceAtLeast(0)/1000} seconds left"
            else if(s=="paused")"${o.optLong("rest")/1000} seconds left" else ""
        return "$k $s $time "+o.optString("days")
    }
    private fun remove(k:String){manager.cancel(signal(k,0));nm.cancel(k,7);prefs.edit().remove(k).apply()}
    fun act(action:String,label:String,n:Int,days:String):String{
        val kind=action.substringBefore('_')
        val verb=action.substringAfter('_')
        if(kind=="watch"){
            val start=prefs.getLong("start",0)
            var total=prefs.getLong("total",0)
            if(start>0) total+=(now-start).coerceAtLeast(0)
            when(verb){
                "start"->if(start==0L)prefs.edit().putLong("start",now).apply()
                "pause","stop"->prefs.edit().putLong("start",0).putLong("total",total).apply()
                "reset"->{prefs.edit().remove("start").remove("total").apply();total=0}
                "read"->Unit
                else->return "Unknown stopwatch action."
            }
            return "Stopwatch $verb: ${total/1000.0} seconds."
        }
        require(kind=="alarm"||kind=="timer")
        val items=keys().filter{it.startsWith("$kind:")}
        if(verb=="list")return "BACY $kind records: "+items.take(30).joinToString("; "){describe(it)}.ifBlank{"none"}
        if(verb=="clear"){
            AlertDialog.Builder(c).setTitle("Delete all BACY ${kind}s?").setNegativeButton("Cancel",null)
                .setPositiveButton("Delete"){_,_->items.forEach{remove(it)}}.show()
            return "Confirm removal on your phone."
        }
        val creating=verb in setOf("set","after")
        var name=label.substringBefore("|").take(70)
        if(name.isBlank() && creating)name="$kind "+(1..1000).first{"$kind:$it" !in items && "$kind:$kind $it" !in items}
        val k=items.singleOrNull{it.substringAfter(':').equals(name,true) || (name.isBlank()&&items.size==1)}
            ?:if(creating)"$kind:$name" else return "Specify the exact BACY $kind label."
        if(creating && k in items)return "Label exists. Choose another label or edit it."
        val o=load(k)?:JSONObject()
        if(verb in setOf("set","after","edit","enable","resume","add","snooze","rename")){
            val a=c as Activity
            if(Build.VERSION.SDK_INT>=33 && a.checkSelfPermission("android.permission.POST_NOTIFICATIONS")!=0){
                a.requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"),7531)
                return "Allow alarm notifications then repeat."
            }
            if(Build.VERSION.SDK_INT>=31 && !manager.canScheduleExactAlarms()){
                a.startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,Uri.parse("package:"+c.packageName)))
                return "Allow Alarms and reminders then repeat."
            }
        }
        when(verb){
            "delete"->{remove(k);return "Removed $k."}
            "disable"->{manager.cancel(signal(k,0));dismiss(k);save(k,o.put("state","disabled"))}
            "dismiss"->dismiss(k)
            "pause"->{
                require(o.optString("state")=="active")
                manager.cancel(signal(k,0))
                save(k,o.put("state","paused").put("rest",(o.getLong("due")-now).coerceAtLeast(1)))
            }
            "resume"->{require(o.optString("state")=="paused");schedule(k,o,now+o.getLong("rest"))}
            "add"->{
                require(n in 1..604800)
                if(o.optString("state")=="paused")save(k,o.put("rest",o.getLong("rest")+1000L*n))
                else {require(o.optString("state")=="active");schedule(k,o,o.getLong("due")+1000L*n)}
            }
            "rename"->{
                val newName=label.substringAfter('|',"").trim().take(70)
                require(newName.isNotBlank() && "$kind:$newName" !in items)
                val dest="$kind:$newName"
                if(o.optString("state")=="active")schedule(dest,o,o.getLong("due")) else save(dest,o)
                remove(k)
                return describe(dest)
            }
            "snooze"->{require(n in 1..86400);schedule(k,o,now+n*1000L);nm.cancel(k,7)}
            "enable"->schedule(k,o,next(o))
            "set","edit","after"->{
                if(kind=="timer" || verb=="after"){
                    require(n in 1..604800)
                    val due=now+n*1000L
                    val cal=Calendar.getInstance().apply{timeInMillis=due}
                    o.put("minute",cal.get(Calendar.HOUR_OF_DAY)*60+cal.get(Calendar.MINUTE))
                    schedule(k,o,due)
                } else {
                    require(n in 0..1439 && days.all{it in '1'..'7'||it==','||it==' '})
                    o.put("minute",n)
                    if(days.isNotBlank()||creating)o.put("days",days)
                    schedule(k,o,next(o))
                }
            }
            else->return "Unknown clock action."
        }
        return describe(k)
    }
}
''')
