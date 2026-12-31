import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.alfaacademy.physical"
    compileSdk = maxOf(36, flutter.compileSdkVersion) // flutter_tts / audioplayers को 36 चाहिए
    ndkVersion = flutter.ndkVersion

    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "in.alfaacademy.physical" // एक बार बँटने के बाद कभी नहीं बदलता
        minSdk = 24 // Android 7+
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // APK सीधे डाउनलोड होता है: .so दबाकर (छोटी फ़ाइल), और केवल फ़ोन वाले ABI (armeabi-v7a, arm64-v8a)।
    packaging {
        jniLibs {
            useLegacyPackaging = true
            excludes += setOf("lib/x86_64/**", "lib/x86/**")
        }
    }

    // key.properties पूरा न हो तो release भी debug key से sign होता है: बाँटने से पहले असली key से दोबारा sign करें।
    val hasReleaseKey = listOf("keyAlias", "keyPassword", "storeFile", "storePassword")
        .all { !(keystoreProperties[it] as String?).isNullOrBlank() }
    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
            // R8: अपना कोई नियम नहीं चाहिए (OPrep जैसा); हर plugin अपने नियम साथ लाता है
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
