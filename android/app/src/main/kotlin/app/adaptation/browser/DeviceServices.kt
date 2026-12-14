package app.adaptation.browser

import android.app.Activity
import android.app.ActivityManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.widget.Toast
import java.io.File
import java.security.MessageDigest

internal fun Activity.conditions(): Map<String, Any?> {
    val memory = ActivityManager.MemoryInfo()
    val manager = getSystemService(ActivityManager::class.java)
    manager.getMemoryInfo(memory)
    val battery = getSystemService(BatteryManager::class.java)
    val level = battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
    val net = getSystemService(ConnectivityManager::class.java)
    val speed = net.getNetworkCapabilities(net.activeNetwork)?.linkDownstreamBandwidthKbps ?: 0
    return mapOf(
        "power" to (getSystemService(PowerManager::class.java).isPowerSaveMode ||
            (!battery.isCharging && level in 0..20)),
        "memory" to (memory.lowMemory || memory.availMem < 512L * 1024 * 1024 || manager.isLowRamDevice),
        "metered" to net.isActiveNetworkMetered,
        "slow" to (speed in 1..1500 || net.restrictBackgroundStatus == ConnectivityManager.RESTRICT_BACKGROUND_STATUS_ENABLED),
        "accent" to if (Build.VERSION.SDK_INT >= 31) getColor(android.R.color.system_accent1_500) else null
    )
}

internal fun category(name: String): String = when (name.substringAfterLast('.', "").lowercase()) {
    "jpg","jpeg","png","gif","webp","svg","heic","avif" -> "Images"
    "mp3","wav","ogg","flac","m4a" -> "Audio"
    "mp4","mkv","mov","webm" -> "Videos"
    "txt","pdf","epub","docx","pptx","xlsx","csv","doc" -> "Documents"
    "zip","tar","gz","rar","7z" -> "Archives"
    "apk" -> "Apps"
    else -> "Other"
}

private const val RELEASE_CERT = "ce3d2a86e11ce7893a2e8a008f38b482a06b889fce1aeec37ae584d0a3df0df5"

// Verify the installed identity and archive before staging. Android verifies again at commit.
internal fun Activity.stageUpdate(file: File, tag: String) {
    val flags = PackageManager.GET_SIGNING_CERTIFICATES
    val apk = requireNotNull(packageManager.getPackageArchiveInfo(file.path, flags))
    val own = packageManager.getPackageInfo(packageName, flags)
    require(apk.packageName == packageName && apk.longVersionCode > own.longVersionCode)
    require(apk.versionName == tag.removePrefix("v") + ".0")
    val signer = requireNotNull(own.signingInfo).apkContentsSigners.single()
    require(requireNotNull(apk.signingInfo).apkContentsSigners.single() == signer)
    val digest = MessageDigest.getInstance("SHA-256").digest(signer.toByteArray())
    require(digest.joinToString("") { "%02x".format(it) } == RELEASE_CERT)
    val installer = packageManager.packageInstaller
    val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
    params.setAppPackageName(packageName)
    params.setSize(file.length())
    if (Build.VERSION.SDK_INT >= 31) {
        params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
    }
    val id = installer.createSession(params)
    try {
        installer.openSession(id).use { session ->
            session.openWrite("base.apk", 0, file.length()).use { output ->
                file.inputStream().use { it.copyTo(output) }
                session.fsync(output)
            }
            val callback = Intent(this, UpdateStatus::class.java)
            val mutable = if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
            val reply = PendingIntent.getActivity(this, id, callback, PendingIntent.FLAG_UPDATE_CURRENT or mutable)
            check(!isFinishing && !isDestroyed && hasWindowFocus())
            session.commit(reply.intentSender)
        }
    } catch (e: Exception) {
        installer.abandonSession(id)
        throw e
    }
}

// Explicit, non-exported callback for the OS confirmation screen.
class UpdateStatus : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        when (intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                @Suppress("DEPRECATION")
                val confirmation = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                if (confirmation != null) startActivity(confirmation)
            }
            PackageInstaller.STATUS_SUCCESS -> Toast.makeText(this, "Adaptation updated", Toast.LENGTH_SHORT).show()
            else -> Toast.makeText(this, "Update was not installed", Toast.LENGTH_SHORT).show()
        }
        finish()
    }
}
