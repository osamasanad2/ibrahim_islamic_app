import java.io.FileInputStream
import java.util.Properties

// Release signing secrets come ONLY from android/key.properties (gitignored,
// local builds) or environment variables (CI secrets). No keystore and no
// password fallback live in this repository. IMPORTANT: supply the SAME
// existing keystore through those secrets so updates keep installing in
// place over the already-installed app; rotating the key now would force
// uninstall/data loss, so rotation is deferred to a planned migration.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
fun signingValue(property: String, env: String): String? =
    (keystoreProperties[property] as String?)?.takeIf { it.isNotBlank() }
        ?: System.getenv(env)?.takeIf { it.isNotBlank() }

val releaseStoreFile = signingValue("storeFile", "ANDROID_KEYSTORE_PATH")
val releaseStorePassword = signingValue("storePassword", "ANDROID_KEYSTORE_PASSWORD")
val releaseKeyAlias = signingValue("keyAlias", "ANDROID_KEY_ALIAS")
val releaseKeyPassword = signingValue("keyPassword", "ANDROID_KEY_PASSWORD")
val hasReleaseSigning = listOf(
    releaseStoreFile, releaseStorePassword, releaseKeyAlias, releaseKeyPassword
).all { it != null }

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "com.ibrahim.islamic.ibrahim"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }


    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.ibrahim.islamic.ibrahim"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseStoreFile!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    // Per-ABI splits: a fat APK carried sherpa-onnx native libraries for
    // arm64-v8a + armeabi-v7a + x86_64 (~76 MB) although each phone uses
    // only one ABI (Galaxy S26 = arm64-v8a). Opt-in via -PabiSplits
    // because unconditional splits break plain `flutter build apk`
    // (debug CI and local builds expect a single app-*.apk output).
    // Day-to-day size control: flutter build apk --release
    // --target-platform android-arm64 (single small APK), or
    // --split-per-abi (one APK per ABI); Play app bundle serves all ABIs.
    splits {
        abi {
            isEnable = project.hasProperty("abiSplits")
            reset()
            include("arm64-v8a", "armeabi-v7a", "x86_64")
            isUniversalApk = false
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
    dependencies {
        coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    }
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

// Fail release builds loudly instead of silently producing an unsigned or
// debug-signed artifact when signing secrets are absent. Debug/analyze/test
// builds are unaffected.
gradle.taskGraph.whenReady {
    val wantsRelease = allTasks.any { task ->
        task.name.contains("Release") &&
            (task.name.startsWith("assemble") || task.name.startsWith("bundle") ||
                task.name.startsWith("package"))
    }
    if (wantsRelease && !hasReleaseSigning) {
        throw GradleException(
            "Release signing secrets are missing. Provide android/key.properties " +
                "(storeFile, storePassword, keyAlias, keyPassword) locally, or set " +
                "ANDROID_KEYSTORE_PATH, ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS " +
                "and ANDROID_KEY_PASSWORD in CI secrets, using the SAME existing " +
                "keystore so updates install in place over the installed app."
        )
    }
}
