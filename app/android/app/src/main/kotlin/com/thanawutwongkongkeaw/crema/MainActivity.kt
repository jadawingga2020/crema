package com.thanawutwongkongkeaw.crema

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val updaterChannel = "com.thanawutwongkongkeaw.crema/updater"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Keep the screen awake while Crema is in the foreground.
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updaterChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getSdkInt" -> {
                        result.success(Build.VERSION.SDK_INT)
                    }

                    "canRequestPackageInstalls" -> {
                        val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(allowed)
                    }

                    "openInstallPermissionSettings" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                val intent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName"),
                                )
                                startActivity(intent)
                            }
                            result.success(null)
                        } catch (error: Exception) {
                            result.error(
                                "OPEN_SETTINGS_FAILED",
                                error.message ?: "Could not open install permission settings",
                                null,
                            )
                        }
                    }

                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrEmpty()) {
                            result.error("INVALID_PATH", "APK path is missing", null)
                            return@setMethodCallHandler
                        }
                        val file = File(path)
                        val allowedDir = File(cacheDir, "updates").canonicalFile
                        val canonicalFile = try {
                            file.canonicalFile
                        } catch (error: Exception) {
                            result.error("INVALID_PATH", "Invalid APK path", null)
                            return@setMethodCallHandler
                        }
                        if (!canonicalFile.path.startsWith(allowedDir.path + File.separator) ||
                            !canonicalFile.extension.equals("apk", ignoreCase = true)
                        ) {
                            result.error("INVALID_PATH", "APK path is not allowed", null)
                            return@setMethodCallHandler
                        }
                        if (!canonicalFile.exists() || !canonicalFile.isFile) {
                            result.error("FILE_NOT_FOUND", "APK file was not found", null)
                            return@setMethodCallHandler
                        }
                        val archiveInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageArchiveInfo(
                                canonicalFile.path,
                                PackageManager.PackageInfoFlags.of(0),
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageArchiveInfo(canonicalFile.path, 0)
                        }
                        if (archiveInfo == null || archiveInfo.packageName != packageName) {
                            result.error(
                                "INVALID_APK",
                                "Downloaded APK does not match this app",
                                null,
                            )
                            return@setMethodCallHandler
                        }
                        val currentInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageInfo(
                                packageName,
                                PackageManager.PackageInfoFlags.of(0),
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageInfo(packageName, 0)
                        }
                        val archiveCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            archiveInfo.longVersionCode
                        } else {
                            @Suppress("DEPRECATION")
                            archiveInfo.versionCode.toLong()
                        }
                        val currentCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            currentInfo.longVersionCode
                        } else {
                            @Suppress("DEPRECATION")
                            currentInfo.versionCode.toLong()
                        }
                        if (archiveCode < currentCode) {
                            result.error(
                                "INVALID_APK",
                                "Downloaded APK is older than the installed version",
                                null,
                            )
                            return@setMethodCallHandler
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            result.success("permission_required")
                            return@setMethodCallHandler
                        }
                        try {
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                canonicalFile,
                            )
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(
                                    uri,
                                    "application/vnd.android.package-archive",
                                )
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(intent)
                            result.success("started")
                        } catch (error: Exception) {
                            result.error(
                                "INSTALL_FAILED",
                                error.message ?: "Could not start the installer",
                                null,
                            )
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
