import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.alfaacademy.oprep"
    compileSdk = maxOf(36, flutter.compileSdkVersion) // flutter_tts / audioplayers को 36 चाहिए
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Play पर प्रकाशित होने के बाद यह कभी नहीं बदलता (हर flavor अपना applicationId रखता है — नीचे productFlavors)।
        applicationId = "in.oprep.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24 // Android 7+ (ARCHITECTURE नियम 5)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // दो ऐप (निदेशक, 3 दिसंबर 2026) — एक ही code, एक ही upload key, एक ही Firebase प्रोजेक्ट (oprep-c9bea):
    //   oprep     = in.oprep.app        "OPrep" (सारी परीक्षाएँ; pubspec का default-flavor)
    //   constable = in.oprep.constable  "OPrep Constable" (Play: "OPrep Bihar Police Constable" — सिर्फ़ सिपाही)
    // applicationId Play पर पहली बार चढ़ने के बाद कभी नहीं बदलता। google-services.json: oprep → app/ (root),
    // constable → src/constable/ (दोनों gitignored)। Dart में रूप: lib/core/flavor.dart (appFlavor)।
    flavorDimensions += "app"
    productFlavors {
        create("oprep") {
            dimension = "app"
            applicationId = "in.oprep.app"
            manifestPlaceholders["appLabel"] = "OPrep"
        }
        create("constable") {
            dimension = "app"
            applicationId = "in.oprep.constable"
            manifestPlaceholders["appLabel"] = "OPrep Constable"
        }
    }

    // key.properties पूरी हो तो upload key से signing; न हो (जैसे निजी फ़ोन वाला APK, बिना Secrets) तो debug key से,
    // ताकि build रुके नहीं। Play Store के लिए हमेशा पूरी key.properties चाहिए।
    val hasUploadKey = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        .all { !(keystoreProperties[it] as String?).isNullOrBlank() }
    signingConfigs {
        create("release") {
            if (hasUploadKey) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    // release build में lintVital जाँच बंद: camera_android_camerax की Java फ़ाइल पढ़ते समय lint ख़ुद crash
    // होता है (NoSuchMethodError, JavaDocParser — lint का अपना bug), जिससे signed AAB नहीं बनता (15 दिसं 2026)।
    lint {
        checkReleaseBuilds = false
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasUploadKey) "release" else "debug")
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

// v0.3.4: रिकॉर्डिंग/संगीत के शुद्ध Kotlin हिसाब के JVM unit tests (APK में नहीं जाते)
dependencies {
    testImplementation("junit:junit:4.13.2")
}
