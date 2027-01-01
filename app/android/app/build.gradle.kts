import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

/** The --dart-defines for the assistant, which Flutter passes on in base64. */
val defines: Map<String, String> = (findProperty("dart-defines") as String?).orEmpty()
    .split(",").filter { it.isNotEmpty() }
    .map { String(Base64.getDecoder().decode(it)) }
    .associate { it.substringBefore("=") to it.substringAfter("=", "") }
val gateway = defines["PAISAPILOT_GATEWAY"].orEmpty()
// Dart reads anything but "true" as false.
val trial = defines["PAISAPILOT_TRIAL"] == "true"
val ownKey = defines["PAISAPILOT_BYOK"] == "true"
// A separate app with its own storage, so a test on a phone can't touch the ledger in the real one.
val deviceTest = defines["PAISAPILOT_DEVICE_TEST"] == "true"

if (deviceTest && (gateway.isNotEmpty() || trial || ownKey)) {
    throw GradleException("Isolated device tests use fictional providers only.")
}

android {
    namespace = "io.github.priyanshuiron.paisapilot"
    // The evening reminder's plugin needs 37, which is newer than Flutter's own default.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // The evening reminder's plugin needs it to handle times on older versions of Android.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "io.github.priyanshuiron.paisapilot"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Without a gateway or people's own keys there is nothing to contact, so the release can't use
    // the internet at all, and has no use for the microphone.
    val reach = if (gateway.isNotEmpty() || ownKey) "online" else "offline"
    sourceSets.getByName("release").manifest.srcFile("src/$reach/AndroidManifest.xml")

    if (deviceTest) {
        sourceSets.getByName("debug").manifest.srcFile("src/qa/AndroidManifest.xml")
    }

    buildTypes {
        debug {
            if (deviceTest) applicationIdSuffix = ".devicetest"
        }
        release {
            // Only a separately reviewed signing process may sign a production artifact.
            signingConfig = null
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    testImplementation("junit:junit:4.13.2")
}

// The app would leave the assistant out of such a release. Say so now instead.
gradle.taskGraph.whenReady {
    val releasing = allTasks.any { it.project == project && it.name in setOf("assembleRelease", "bundleRelease") }
    if (releasing && deviceTest) {
        throw GradleException("Device tests require the isolated debug application ID.")
    }
    if (releasing && gateway.isNotEmpty() && !Regex("https://[a-z0-9.-]+/?").matches(gateway)) {
        throw GradleException("PAISAPILOT_GATEWAY must be https with nothing after the host.")
    }
    if (releasing && trial && gateway.isEmpty()) {
        throw GradleException("PAISAPILOT_TRIAL needs a PAISAPILOT_GATEWAY to ask for trials.")
    }
}

flutter {
    source = "../.."
}
