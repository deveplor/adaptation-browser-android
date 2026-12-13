package app.adaptation.browser

import android.app.Application
import android.app.DownloadManager
import android.content.*
import android.net.Uri
import android.os.*
import android.view.WindowManager
import android.webkit.WebView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

class BrowserApp : Application() {
    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(base)
        if (Application.getProcessName().endsWith(":private")) {
            WebView.setDataDirectorySuffix("private_" + UUID.randomUUID().toString())
            // Only the private process owns these WebView partitions.
            listOf(dataDir, cacheDir).forEach { root ->
                root.listFiles()?.filter { it.name.startsWith("app_webview_private_") ||
                    it.name.startsWith("WebView_private_") }?.forEach { it.deleteRecursively() }
            }
        }
    }
}

class PrivateActivity : MainActivity() {
    override fun onCreate(state: Bundle?) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        window.decorView.importantForAutofill = android.view.View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS
        super.onCreate(state)
    }
    override fun onDestroy() {
        super.onDestroy()
        if (isFinishing) android.os.Process.killProcess(android.os.Process.myPid())
    }
}

open class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var backupText: String? = null
    private val secret get() = this is PrivateActivity
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger,"adaptation/device").setMethodCallHandler { call, result ->
            val arg = call.arguments as? String ?: ""
            try {
                when (call.method) {
                    "private" -> result.success(secret)
                    "openPrivate" -> {
                        startActivity(Intent(this,PrivateActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(null)
                    }
                    "exit" -> { result.success(null); finishAndRemoveTask() }
                    "read" -> result.success(if(secret) null else getSharedPreferences("browser",0).getString("state",null))
                    "save" -> {
                        if(!secret) getSharedPreferences("browser",0).edit().putString("state",arg).apply()
                        result.success(null)
                    }
                    "version" -> result.success(packageManager.getPackageInfo(packageName,0).versionName)
                    "share" -> {
                        startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).apply {
                            type="text/plain";putExtra(Intent.EXTRA_TEXT,arg)
                        },"Share with"))
                        result.success(null)
                    }
                    "file" -> {
                        check(pending==null)
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).setType("*/*").addCategory(Intent.CATEGORY_OPENABLE),83)
                        pending=result
                    }
                    "saveCopy" -> {
                        check(secret && pending==null)
                        startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).setType("application/octet-stream")
                            .putExtra(Intent.EXTRA_TITLE,"download.bin"),88)
                        backupText=arg
                        pending=result
                    }
                    "backup", "restore" -> {
                        check(!secret && pending==null)
                        val save = call.method=="backup"
                        val picker=Intent(if(save) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE).setType("application/json")
                        if(save)picker.putExtra(Intent.EXTRA_TITLE,"Adaptation-links.json")
                        startActivityForResult(picker,if(save)86 else 87)
                        backupText=if(save)arg else null
                        pending=result
                    }
                    "voice" -> {
                        check(pending==null)
                        val intent=Intent(android.speech.RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                            .putExtra(android.speech.RecognizerIntent.EXTRA_LANGUAGE_MODEL,android.speech.RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                        startActivityForResult(intent,85)
                        pending=result
                    }
                    "picture" -> {
                        check(pending==null)
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE),82)
                        pending=result
                    }
                    "permission" -> {
                        check(pending==null)
                        require(arg=="CAMERA" || arg=="RECORD_AUDIO")
                        pending=result
                        requestPermissions(arrayOf("android.permission."+arg),81)
                    }
                    "download" -> {
                        val uri=Uri.parse(arg)
                        require(uri.scheme=="https" && !uri.host.isNullOrEmpty())
                        val name=(uri.lastPathSegment ?: "download").replace(Regex("[^a-zA-Z0-9._-]"),"_").takeLast(100)
                        val req=DownloadManager.Request(uri).setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                            .setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS,System.currentTimeMillis().toString()+"-"+name)
                        result.success(getSystemService(DownloadManager::class.java).enqueue(req))
                    }
                    "downloads" -> {startActivity(Intent(DownloadManager.ACTION_VIEW_DOWNLOADS));result.success(null)}
                    "folder" -> result.success(cacheDir.absolutePath)
                    "export" -> {
                        check(pending==null)
                        startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).setType("application/vnd.android.package-archive")
                            .putExtra(Intent.EXTRA_TITLE,"Adaptation.apk"),84)
                        pending=result
                    }
                    else -> result.notImplemented()
                }
            } catch(e:Exception){result.error("device",e.message,null)}
        }
    }
    override fun onRequestPermissionsResult(code:Int, permissions:Array<out String>, grants:IntArray){
        super.onRequestPermissionsResult(code,permissions,grants)
        if(code==81){pending?.success(grants.firstOrNull()==0);pending=null}
    }
    override fun onActivityResult(code:Int,status:Int,data:Intent?){
        super.onActivityResult(code,status,data)
        if(code !in 82..88)return
        val reply=pending ?: return
        pending=null
        if(code==85){
            reply.success(if(status==RESULT_OK) data?.getStringArrayListExtra(android.speech.RecognizerIntent.EXTRA_RESULTS)?.firstOrNull() else null)
            return
        }
        val payload=backupText
        backupText=null
        val uri=data?.data
        if(status!=RESULT_OK || uri==null){reply.success(null);return}
        if(code==83){
            val send=Intent(Intent.ACTION_SEND).apply {
                type=contentResolver.getType(uri) ?: "application/octet-stream"
                putExtra(Intent.EXTRA_STREAM,uri);addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(send,"Share file"));reply.success(null);return
        }
        Thread {
            try {
                val file=File(cacheDir,"verified.apk")
                if(code==88){
                    val bytes=android.util.Base64.decode(requireNotNull(payload),android.util.Base64.DEFAULT)
                    requireNotNull(contentResolver.openOutputStream(uri,"wt")).use {it.write(bytes)}
                    runOnUiThread {reply.success(true)}
                }else if(code==86){
                    requireNotNull(contentResolver.openOutputStream(uri,"wt")).use { it.write(requireNotNull(payload).toByteArray()) }
                    runOnUiThread {reply.success(true)}
                }else if(code==87){
                    val text=requireNotNull(contentResolver.openInputStream(uri)).bufferedReader().use { stream ->
                        val buf=CharArray(8192)
                        val result=StringBuilder()
                        while(true){
                            val amount=stream.read(buf)
                            if(amount<0)break
                            require(result.length+amount<=8000000)
                            result.append(buf,0,amount)
                        }
                        result.toString()
                    }
                    runOnUiThread {reply.success(text)}
                }else if(code==84){
                    val info=packageManager.getPackageArchiveInfo(file.absolutePath,android.content.pm.PackageManager.GET_SIGNING_CERTIFICATES)
                    val own=packageManager.getPackageInfo(packageName,android.content.pm.PackageManager.GET_SIGNING_CERTIFICATES)
                    require(info!=null && info.packageName==packageName && info.longVersionCode>own.longVersionCode)
                    val installed=requireNotNull(own.signingInfo).apkContentsSigners.toSet()
                    require(installed.isNotEmpty() && requireNotNull(info.signingInfo).apkContentsSigners.toSet()==installed)
                    requireNotNull(contentResolver.openOutputStream(uri)).use { out -> file.inputStream().use { it.copyTo(out) } }
                    runOnUiThread {reply.success(true)}
                }else{
                    val src=android.graphics.ImageDecoder.createSource(contentResolver,uri)
                    val bitmap=android.graphics.ImageDecoder.decodeBitmap(src){decoder,info,_ ->
                        val scale=maxOf(info.size.width,info.size.height)/1280.0
                        if(scale>1)decoder.setTargetSize(maxOf(1,(info.size.width/scale).toInt()),maxOf(1,(info.size.height/scale).toInt()))
                        decoder.allocator=android.graphics.ImageDecoder.ALLOCATOR_SOFTWARE
                    }
                    val out=File(filesDir,"wallpaper.jpg")
                    out.outputStream().use {bitmap.compress(android.graphics.Bitmap.CompressFormat.JPEG,90,it)}
                    val pixel=android.graphics.Bitmap.createScaledBitmap(bitmap,1,1,true).getPixel(0,0)
                    runOnUiThread {reply.success(listOf(out.absolutePath,pixel))}
                }
            }catch(e:Exception){runOnUiThread {reply.error("file",e.message,null)}}
        }.start()
    }
}
