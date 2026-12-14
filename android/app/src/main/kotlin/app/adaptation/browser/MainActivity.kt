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
        val process=Application.getProcessName().substringAfter(':',"")
        if(process in listOf("space1","space2","space3","space4")) WebView.setDataDirectorySuffix(process)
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

class Space1: MainActivity()
class Space2: MainActivity()
class Space3: MainActivity()
class Space4: MainActivity()

open class MainActivity : FlutterActivity() {
    private val spaces by lazy { listOf(MainActivity::class.java,Space1::class.java,Space2::class.java,Space3::class.java,Space4::class.java) }
    private val slot get()=spaces.indexOfFirst { it.name==javaClass.name }
    private val storeName get()=if(slot==0)"browser" else "browser_$slot"
    private fun catalog(): org.json.JSONArray {
        val file=android.util.AtomicFile(File(filesDir,"profiles.json"))
        return try { org.json.JSONArray(String(file.readFully(),Charsets.UTF_8)) }
        catch (_:java.io.FileNotFoundException) {org.json.JSONArray().put("Personal")}
    }
    private fun writeNames(names:org.json.JSONArray) {
        val file=android.util.AtomicFile(File(filesDir,"profiles.json"))
        val out=file.startWrite()
        try { out.write(names.toString().toByteArray()); file.finishWrite(out) }
        catch(e:Exception){file.failWrite(out);throw e}
    }
    private var pending: MethodChannel.Result? = null
    private var backupText: String? = null
    private val secret get() = this is PrivateActivity
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger,"adaptation/device").setMethodCallHandler { call, result ->
            val arg = call.arguments as? String ?: ""
            try {
                when (call.method) {
                    "hardware" -> {
                        val mem=android.app.ActivityManager.MemoryInfo()
                        val service=getSystemService(android.app.ActivityManager::class.java)
                        service.getMemoryInfo(mem)
                        result.success(listOf(mem.availMem/1048576L,Runtime.getRuntime().availableProcessors(),if(service.isLowRamDevice)1 else 0))
                    }
                    "profiles", "newProfile", "renameProfile", "switchProfile" -> {
                        check(!secret && slot>=0)
                        val names=catalog()
                        if(call.method=="switchProfile"){
                            val target=arg.toInt()
                            require(target in spaces.indices && target<names.length() && target!=slot)
                            check(getSharedPreferences(storeName,0).edit().putBoolean("flushed",true).commit())
                            startActivity(Intent(this,spaces[target]))
                            result.success(true)
                            finish()
                        }else{
                            if(call.method!="profiles"){
                                val name=arg.trim()
                                require(name.length in 1..36 && (0 until names.length()).none{names.getString(it).equals(name,true)})
                                if(call.method=="newProfile"){require(names.length()<spaces.size);names.put(name)}
                                else names.put(slot,name)
                                writeNames(names)
                            }
                            result.success(listOf(slot,(0 until names.length()).map{names.getString(it)}))
                        }
                    }
                    "importData" -> {
                        check(!secret && pending==null)
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"),87)
                        pending=result
                    }
                    "private" -> result.success(secret)
                    "openPrivate" -> {
                        startActivity(Intent(this,PrivateActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(null)
                    }
                    "exit" -> { result.success(null); finishAndRemoveTask() }
                    "read" -> result.success(if(secret) null else getSharedPreferences(storeName,0).getString("state",null))
                    "save" -> {
                        if(!secret) getSharedPreferences(storeName,0).edit().putString("state",arg).apply()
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
                    "readFont", "pickFont" -> {
                        check(!secret && arg in listOf("arial","times","custom"))
                        val file=File(filesDir,"home_${slot}_$arg.font")
                        if(call.method=="readFont") {
                            Thread {
                                val bytes=runCatching { if(file.length() in 1L..8388608L) file.readBytes() else null }.getOrNull()
                                runOnUiThread { result.success(bytes) }
                            }.start()
                        } else {
                            check(pending==null)
                            startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT)
                                .addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"),84)
                            backupText=arg
                            pending=result
                        }
                    }
                    "voice" -> {
                        check(pending==null)
                        val intent=Intent(android.speech.RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                            .putExtra(android.speech.RecognizerIntent.EXTRA_LANGUAGE_MODEL,android.speech.RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                        startActivityForResult(intent,85)
                        pending=result
                    }
                    "pickSearchImage" -> {
                        check(pending==null)
                        val picker = if (Build.VERSION.SDK_INT >= 33)
                            Intent(android.provider.MediaStore.ACTION_PICK_IMAGES).setType("image/*")
                        else Intent(Intent.ACTION_OPEN_DOCUMENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE)
                        startActivityForResult(picker,89)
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
                            .setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS,"Adaptation/"+category(name)+"/"+System.currentTimeMillis().toString()+"-"+name)
                        result.success(getSystemService(DownloadManager::class.java).enqueue(req))
                    }
                    "downloads" -> {startActivity(Intent(DownloadManager.ACTION_VIEW_DOWNLOADS));result.success(null)}
                    "conditions" -> result.success(conditions())
                    "folder" -> {
                        check(!secret)
                        result.success(File(cacheDir,"updates_$slot").apply { mkdirs() }.absolutePath)
                    }
                    "canInstall" -> result.success(!secret && packageManager.canRequestPackageInstalls())
                    "installSettings" -> {
                        check(!secret)
                        startActivity(Intent(android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName")))
                        result.success(null)
                    }
                    "installUpdate" -> {
                        check(!secret)
                        val apk=File(cacheDir,"updates_$slot/verified.apk")
                        Thread {
                            try {
                                stageUpdate(apk,arg)
                                runOnUiThread { result.success(true) }
                            } catch(e: Exception) {
                                runOnUiThread { result.error("update","Unable to install verified update",null) }
                            }
                        }.start()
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
        if(code !in 82..89)return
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

                if(code==84){
                    require(!secret && uri.scheme=="content" && payload in listOf("arial","times","custom"))
                    val buffer=java.io.ByteArrayOutputStream()
                    requireNotNull(contentResolver.openInputStream(uri)).use { stream ->
                        val chunk=ByteArray(32768)
                        while(true){
                            val n=stream.read(chunk)
                            if(n<0)break
                            require(buffer.size()+n<=8388608)
                            buffer.write(chunk,0,n)
                        }
                    }
                    val bytes=buffer.toByteArray()
                    require(java.nio.ByteBuffer.wrap(bytes).int in listOf(0x00010000,0x4F54544F))
                    val direct=java.nio.ByteBuffer.allocateDirect(bytes.size)
                    direct.put(bytes).rewind()
                    android.graphics.fonts.Font.Builder(direct).build()
                    val file=android.util.AtomicFile(File(filesDir,"home_${slot}_$payload.font"))
                    val output=file.startWrite()
                    try { output.write(bytes); file.finishWrite(output) }
                    catch(e:Exception){file.failWrite(output);throw e}
                    runOnUiThread { reply.success(bytes) }
                }else if(code==88){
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
                }else{
                    val src=android.graphics.ImageDecoder.createSource(contentResolver,uri)
                    val bitmap=android.graphics.ImageDecoder.decodeBitmap(src){decoder,info,_ ->
                        val scale=maxOf(info.size.width,info.size.height)/1280.0
                        if(scale>1)decoder.setTargetSize(maxOf(1,(info.size.width/scale).toInt()),maxOf(1,(info.size.height/scale).toInt()))
                        decoder.allocator=android.graphics.ImageDecoder.ALLOCATOR_SOFTWARE
                    }
                    if(code==89){
                        require(uri.scheme=="content" && contentResolver.getType(uri)?.startsWith("image/")==true)
                        val buffer=java.io.ByteArrayOutputStream()
                        check(bitmap.compress(android.graphics.Bitmap.CompressFormat.JPEG,85,buffer))
                        val preview=buffer.toByteArray()
                        bitmap.recycle()
                        runOnUiThread {reply.success(preview)}
                        return@Thread
                    }
                    val out=File(filesDir,if(slot==0)"wallpaper.jpg" else "wallpaper_$slot.jpg")
                    out.outputStream().use {bitmap.compress(android.graphics.Bitmap.CompressFormat.JPEG,90,it)}
                    val pixel=android.graphics.Bitmap.createScaledBitmap(bitmap,1,1,true).getPixel(0,0)
                    runOnUiThread {reply.success(listOf(out.absolutePath,pixel))}
                }
            }catch(e:Exception){runOnUiThread {reply.error("file",e.message,null)}}
        }.start()
    }
}
