pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.1.0" apply false
    id("org.jetbrains.kotlin.android") version "2.4.0" apply false
}

include(":app")

// WebView Android 1.1.3 uses a ProGuard preset removed in AGP 9.
// Keep the pub cache pristine and stop applying this shim once upstream fixes it.
findProject(":flutter_inappwebview_android")?.let { plugin ->
    val original = plugin.projectDir
    val script = original.resolve("build.gradle").readText()
    if ("proguard-android.txt" in script) {
        val local = rootDir.resolve("../build/webview-android-source").canonicalFile
        original.copyRecursively(local, overwrite = true)
        local.resolve("build.gradle").writeText(
            script.replace("proguard-android.txt", "proguard-android-optimize.txt")
        )
        plugin.projectDir = local
    }
}
