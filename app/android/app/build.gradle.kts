import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

/** The --dart-define for the assistant's gateway, which Flutter passes on in base64. */
val gateway: String = (findProperty("dart-defines") as String?).orEmpty()
    .split(",").filter { it.isNotEmpty() }
    .map { String(Base64.getDecoder().decode(it)) }
    .firstOrNull { it.startsWith("PAISAPILOT_GATEWAY=") }
    ?.substringAfter("=").orEmpty()

android {
    namespace = "io.github.priyanshuiron.paisapilot"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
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

    // Without a gateway there is nothing to contact, so the release can't use the internet at all.
    if (gateway.isNotEmpty()) {
        sourceSets.getByName("release").manifest.srcFile("src/gateway/AndroidManifest.xml")
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    testImplementation("junit:junit:4.13.2")
}

// The app would leave the assistant out of such a release. Say so now instead.
gradle.taskGraph.whenReady {
    val releasing = allTasks.any { it.project == project && it.name in setOf("assembleRelease", "bundleRelease") }
    if (releasing && gateway.isNotEmpty() && !Regex("https://[a-z0-9.-]+/?").matches(gateway)) {
        throw GradleException("PAISAPILOT_GATEWAY must be https with nothing after the host.")
    }
}

flutter {
    source = "../.."
}
