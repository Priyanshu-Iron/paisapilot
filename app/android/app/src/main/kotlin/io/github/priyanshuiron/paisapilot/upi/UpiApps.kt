package io.github.priyanshuiron.paisapilot.upi

import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import io.github.priyanshuiron.paisapilot.capture.supportedSources

/** Longer than any real name. Dart cleans and shortens it further before showing or storing it. */
private const val MAX_LABEL = 100

/** One activity that Android says can open a UPI payment link. */
class UpiHandler(
    val packageName: String,
    val enabled: Boolean,
    val installed: Boolean,
    val exported: Boolean,
    val label: () -> CharSequence?,
)

/**
 * The apps behind [handlers], one each, in the order Android gave them.
 *
 * This says nothing about reading alerts. Only `supportedSources` in the capture package decides
 * that, so any other app found here stays manual.
 */
fun upiApps(handlers: List<UpiHandler>): List<Map<String, String?>> = handlers
    .filter { it.enabled && it.installed && it.exported }
    .distinctBy { it.packageName }
    .map { mapOf("package" to it.packageName, "label" to it.shortLabel()) }

/** The name comes from the other app's resources, which can be missing or broken. */
private fun UpiHandler.shortLabel(): String? = try {
    label()?.take(MAX_LABEL)?.toString()
} catch (_: RuntimeException) {
    null
}

/**
 * Asks Android which activities can open `upi://pay`. It opens none of them.
 *
 * The manifest's `<queries>` limits what Android will name here to apps that handle that link.
 */
fun upiHandlers(packages: PackageManager): List<UpiHandler> {
    // No payee or amount, so this describes a kind of link and can't be a payment.
    val link = Intent(Intent.ACTION_VIEW, Uri.parse("upi://pay"))
    // The default category is what any app needs to be opened from another app's link.
    val found = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        packages.queryIntentActivities(
            link,
            PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong()),
        )
    } else {
        @Suppress("DEPRECATION")
        packages.queryIntentActivities(link, PackageManager.MATCH_DEFAULT_ONLY)
    }
    return found.mapNotNull { it.activityInfo }.map { activity ->
        val app = activity.applicationInfo
        UpiHandler(
            packageName = activity.packageName,
            // Android already leaves out activities that are switched off. ActivityInfo.enabled is
            // only the manifest's value, so it could hide one that was switched on later.
            enabled = app.enabled,
            installed = (app.flags and ApplicationInfo.FLAG_INSTALLED) != 0,
            exported = activity.exported,
            // The app's own name. An activity's can be something like "Pay by UPI".
            label = { app.loadLabel(packages) },
        )
    }
}

/**
 * The installed apps whose alerts can be read, as `Capture.status` finds them. A bank app that
 * Settings shows as installed is then offered for Paid via even if it opens no UPI link.
 */
fun supportedApps(packages: PackageManager): List<UpiHandler> = supportedSources
    .filter { packages.getLaunchIntentForPackage(it) != null }
    .mapNotNull { runCatching { packages.getApplicationInfo(it, 0) }.getOrNull() }
    .map { app ->
        UpiHandler(
            packageName = app.packageName,
            enabled = app.enabled,
            installed = (app.flags and ApplicationInfo.FLAG_INSTALLED) != 0,
            exported = true,
            label = { app.loadLabel(packages) },
        )
    }
