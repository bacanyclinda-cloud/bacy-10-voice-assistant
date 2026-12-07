"""A stable-channel updater. Automatic checks, explicit installation approval, no private key in source."""
from pathlib import Path
import re
from bacy10_live_control_repair import replace_once

KOTLIN = r'''
package __PACKAGE__

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.widget.Toast
import androidx.core.content.FileProvider
import java.io.File
import java.net.URL
import java.net.HttpURLConnection
import java.security.MessageDigest
import org.json.JSONObject

object BacySecureUpdate {
    private const val PACKAGE="za.co.bacy10.personalassistant.stable"
    private const val REPO="https://api.github.com/repos/bacanyclinda-cloud/bacy-10-voice-assistant/releases/latest"
    private const val ASSET="BACY10-Android.apk"
    private const val MAX_APK=150L*1024*1024
    private const val CHECK_INTERVAL=12L*60*60*1000
    @Volatile private var busy=false
    private val allowedHosts=setOf("api.github.com","github.com","release-assets.githubusercontent.com","objects.githubusercontent.com","github-releases.githubusercontent.com")
    private fun connection(raw:String):HttpURLConnection {
        var url=URL(raw)
        repeat(6){
            require(url.protocol=="https" && url.host.lowercase() in allowedHosts && url.userInfo==null){"Untrusted update URL"}
            val c=url.openConnection() as HttpURLConnection
            c.instanceFollowRedirects=false
            c.connectTimeout=12000
            c.readTimeout=30000
            c.setRequestProperty("User-Agent","BACY-Android-Updater")
            val status=c.responseCode
            if(status in 300..399){
                val next=c.getHeaderField("Location") ?: throw IllegalStateException("Missing release redirect")
                c.disconnect()
                url=URL(url,next)
            }else if(status in 200..299){
                return c
            }else{
                c.disconnect()
                throw IllegalStateException("Release server HTTP "+status)
            }
        }
        throw IllegalStateException("Too many release redirects")
    }
    private fun show(a:Activity,message:String){
        a.runOnUiThread { if(!a.isFinishing&&!a.isDestroyed)Toast.makeText(a,message,Toast.LENGTH_LONG).show() }
    }
    private fun versionParts(v:String):List<Int>?{
        if(!Regex("^[0-9]{1,4}\\.[0-9]{1,4}\\.[0-9]{1,4}$").matches(v))return null
        return v.split(".").map{it.toInt()}
    }
    private fun newer(candidate:String,current:String):Boolean{
        val c=versionParts(candidate)?:return false
        val i=versionParts(current)?:return false
        for(n in 0..2)if(c[n]!=i[n])return c[n]>i[n]
        return false
    }
    @Suppress("DEPRECATION")
    private fun signers(p:PackageInfo):Set<String>{
        val signatures=if(Build.VERSION.SDK_INT>=28)p.signingInfo?.apkContentsSigners else p.signatures
        return signatures.orEmpty().map{sig->sha256(sig.toByteArray())}.toSet()
    }
    private fun sha256(b:ByteArray)=MessageDigest.getInstance("SHA-256").digest(b).joinToString(""){String.format("%02x",it.toInt() and 255)}
    @Suppress("DEPRECATION")
    private fun code(p:PackageInfo):Long=if(Build.VERSION.SDK_INT>=28)p.longVersionCode else p.versionCode.toLong()
    @Suppress("DEPRECATION")
    fun check(a:Activity,manual:Boolean){
        if(a.packageName!=PACKAGE){if(manual)show(a,"This preview uses a temporary signing identity. Stable BACY is required for automatic updates.");return}
        val prefs=a.getSharedPreferences("bacy_update",Activity.MODE_PRIVATE)
        if(!manual&&System.currentTimeMillis()-prefs.getLong("last_check",0)<CHECK_INTERVAL)return
        synchronized(this){if(busy)return;busy=true}
        Thread {
            try{
                val current=a.packageManager.getPackageInfo(a.packageName,0)
                val c=connection(REPO)
                val raw=try{
                    c.inputStream.use{stream->
                        val buffer=java.io.ByteArrayOutputStream()
                        val chunk=ByteArray(8192)
                        while(true){val n=stream.read(chunk);if(n<0)break;require(buffer.size()+n<=1024*1024){"Release metadata too large"};buffer.write(chunk,0,n)}
                        buffer.toString("UTF-8")
                    }
                }finally{c.disconnect()}
                val data=JSONObject(raw)
                val tag=data.optString("tag_name")
                val prefix="bacy10-stable-v"
                if(!tag.startsWith(prefix)||data.optBoolean("draft")||data.optBoolean("prerelease")||!newer(tag.removePrefix(prefix),current.versionName.orEmpty())){
                    if(manual)show(a,"No newer stable BACY release available.")
                    prefs.edit().putLong("last_check",System.currentTimeMillis()).apply()
                    return@Thread
                }
                val assets=data.getJSONArray("assets")
                val matches=(0 until assets.length()).map{assets.getJSONObject(it)}.filter{it.optString("name")==ASSET}
                require(matches.size==1){"Expected one stable Android release asset"}
                val asset=matches.single()
                val url=asset.optString("browser_download_url")
                val expected="https://github.com/bacanyclinda-cloud/bacy-10-voice-assistant/releases/download/"+tag+"/"+ASSET
                require(url==expected){"Unexpected release asset URL"}
                val digest=asset.optString("digest").removePrefix("sha256:")
                require(Regex("^[0-9a-fA-F]{64}$").matches(digest)){"Release has no valid SHA-256 digest"}
                val length=asset.optLong("size")
                require(length in 1..MAX_APK){"Unexpected update size"}
                prefs.edit().putLong("last_check",System.currentTimeMillis()).apply()
                a.runOnUiThread{
                    if(a.isFinishing||a.isDestroyed)return@runOnUiThread
                    AlertDialog.Builder(a).setTitle("BACY update available")
                        .setMessage("Version "+tag.removePrefix(prefix)+" is available. Download "+(length/1048576)+" MB? BACY will verify the package and signing certificate. Android will ask you to approve installation.")
                        .setNegativeButton("Later",null)
                        .setPositiveButton("Download"){_,_->download(a,url,digest,length)}.show()
                }
            }catch(e:Exception){if(manual)show(a,"Could not check for a verified stable update. "+(e.message?:""))}
            finally{busy=false}
        }.start()
    }
    @Suppress("DEPRECATION")
    private fun download(a:Activity,url:String,digest:String,length:Long){
        if(Build.VERSION.SDK_INT>=26&&!a.packageManager.canRequestPackageInstalls()){
            a.startActivity(Intent(android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,Uri.parse("package:"+a.packageName)))
            show(a,"Review install permission, then open Check for updates again.")
            return
        }
        synchronized(this){if(busy){show(a,"Another update check is running.");return};busy=true}
        Thread{
            var target:File?=null
            try{
                val dir=File(a.cacheDir,"bacy-updates").apply{mkdirs()}
                val apk=File(dir,"verified-update.apk")
                target=apk
                val hash=MessageDigest.getInstance("SHA-256")
                var count=0L
                val c=connection(url)
                try{
                    c.inputStream.use{input->apk.outputStream().use{output->
                        val buf=ByteArray(32768)
                        while(true){val n=input.read(buf);if(n<0)break;count+=n;require(count<=length && count<=MAX_APK){"Unexpected APK size"};hash.update(buf,0,n);output.write(buf,0,n)}
                    }}
                }finally{c.disconnect()}
                val actual=hash.digest().joinToString(""){String.format("%02x",it.toInt() and 255)}
                require(count==length&&actual.equals(digest,true)){"Update checksum mismatch"}
                val pm=a.packageManager
                val flags=if(Build.VERSION.SDK_INT>=28)PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
                val installed=pm.getPackageInfo(a.packageName,flags)
                val candidate=pm.getPackageArchiveInfo(apk.absolutePath,flags)?:throw IllegalStateException("Invalid APK")
                require(candidate.packageName==a.packageName && code(candidate)>code(installed)){"Update package/version mismatch"}
                val certs=signers(installed)
                require(certs.isNotEmpty()&&certs==signers(candidate)){"Update signing certificate mismatch"}
                a.runOnUiThread{
                    if(a.isFinishing||a.isDestroyed){apk.delete();return@runOnUiThread}
                    try{
                        val uri=FileProvider.getUriForFile(a,a.packageName+".bacy.sharedfiles",apk)
                        a.startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri,"application/vnd.android.package-archive").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                    }catch(e:Exception){apk.delete();show(a,"Android could not open the installer.")}
                }
            }catch(e:Exception){target?.delete();show(a,"Update refused: "+(e.message?:"verification failed"))}
            finally{busy=false}
        }.start()
    }
}
'''

def apply(root):
    mobile=root/"mobile"
    native=next(mobile.glob("android/app/src/main/kotlin/**/MainActivity.kt"))
    s=native.read_text()
    package=re.search(r"^package\s+([\w.]+)",s,re.M).group(1)
    (native.parent/"BacySecureUpdate.kt").write_text(KOTLIN.replace("__PACKAGE__",package))
    s=replace_once(s,'                        "workspaceAllFilesStatus" -> result.success(bacyAllFilesAllowed())', '''                        "checkAppUpdate" -> {
                            BacySecureUpdate.check(this,call.argument<Boolean>("manual")==true)
                            result.success("Stable release check requested.")
                        }
                        "workspaceAllFilesStatus" -> result.success(bacyAllFilesAllowed())''')
    native.write_text(s)
    manifest=mobile/"android/app/src/main/AndroidManifest.xml"
    s=manifest.read_text()
    if "android.permission.REQUEST_INSTALL_PACKAGES" not in s:
        s=replace_once(s,"</manifest>",'    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />\n</manifest>')
    manifest.write_text(s)
    paths=mobile/"android/app/src/main/res/xml/bacy_shared_paths.xml"
    s=paths.read_text()
    s=replace_once(s,"</paths>",'<cache-path name="verified_updates" path="bacy-updates/" /></paths>')
    paths.write_text(s)
    shell=mobile/"lib/support/bacy_engine_shell.dart"
    s=shell.read_text()
    s=replace_once(s,'        if(first&&mounted)await BacyPhoneCommand.permissions(context);','''        if(first&&mounted)await BacyPhoneCommand.permissions(context);
        if(mounted)await BacyPhoneCommand.phone.invokeMethod<String>('checkAppUpdate',{'manual':false});''')
    shell.write_text(s)
    dart=mobile/"lib/support/bacy_phone_command.dart"
    s=dart.read_text()
    s=replace_once(s,"          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),","""          TextButton(onPressed:()=>action('permissionSummary'),child:const Text('Check permission status')),
          TextButton(onPressed:() async {
            Navigator.pop(ctx);
            try {await phone.invokeMethod<String>('checkAppUpdate',{'manual':true});}
            catch(e){lastAction.value='Update check failed: $e';}
          },child:const Text('Check for updates')),""")
    dart.write_text(s)

if __name__=="__main__":
    import sys
    apply(Path(sys.argv[1]))
