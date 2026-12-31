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

    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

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
        create("direct") {
            // सीधा APK (UPI + अनलॉक-कोड): Play वाले से अलग package ताकि टकराव न हो। google-services.json: src/direct/ (gitignored)
            dimension = "app"
            applicationId = "in.alfaacademy.oprep.direct"
            manifestPlaceholders["appLabel"] = "OPrep"
        }
        create("constable") {
            dimension = "app"
            applicationId = "in.oprep.constable"
            manifestPlaceholders["appLabel"] = "OPrep Constable"
        }
    }

    // upload key तभी लगती है जब key.properties पूरा हो (चारों मान भरे)। अधूरा/ग़ायब हो तो release भी debug key से
    // sign होता है — ऐसा APK सिर्फ़ बीच का है: उसे बाँटने से पहले असली upload key से दोबारा sign किया जाता है।
    val hasUploadKey = listOf("keyAlias", "keyPassword", "storeFile", "storePassword")
        .all { !(keystoreProperties[it] as String?).isNullOrBlank() }
    signingConfigs {
        if (hasUploadKey) {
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

// Direct APK छात्र सीधे डाउनलोड करते हैं: .so फ़ाइलें दबाकर (56 से लगभग 25 MB), फ़ोन इंस्टॉल के समय खोल लेता है।
// Play का AAB जैसा था वैसा ही (वहाँ Play ख़ुद हर फ़ोन के लिए छोटा करता है)।
androidComponents {
    onVariants(selector().withFlavor("app" to "direct")) {
        it.packaging.jniLibs.useLegacyPackaging.set(true)
        it.packaging.jniLibs.excludes.add("lib/x86_64/**") // plugin की छोटी .so भी नहीं: नहीं तो emulator पर इंस्टॉल होकर खुलता नहीं
    }
}

// भुगतान का SDK किस रूप में जाए। Razorpay (src/rzp + SDK) केवल Direct में; Play वाले में केवल Google Play Billing।
// oprepUcb: Google के "Google या अपना भुगतान, छात्र चुने" कार्यक्रम में Play Console से नाम जुड़ जाने के बाद ही
//   ORG_GRADLE_PROJECT_oprepUcb=true (या -PoprepUcb=true) और --dart-define=OPREP_PLAY_UCB=true, दोनों साथ। उससे पहले कभी नहीं।
val playUcb = providers.gradleProperty("oprepUcb").orNull == "true"
android.sourceSets {
    getByName("direct").kotlin.srcDir("src/rzp/kotlin")
    getByName("oprep").kotlin.srcDir(if (playUcb) "src/rzp/kotlin" else "src/norzp/kotlin")
    getByName("constable").kotlin.srcDir("src/norzp/kotlin")
}

flutter {
    source = "../.."
}

// v0.3.4: रिकॉर्डिंग/संगीत के शुद्ध Kotlin हिसाब के JVM unit tests (APK में नहीं जाते)
dependencies {
    testImplementation("junit:junit:4.13.2")
    // Razorpay Standard Checkout: सामान्य Play AAB और constable में यह SDK, उसकी play-services-wallet/auth निर्भरता और उसके चौड़े
    // <queries> आते ही नहीं। R8 नियम SDK अपने साथ लाता है।
    "directImplementation"("com.razorpay:checkout:1.6.41")
    if (playUcb) "oprepImplementation"("com.razorpay:checkout:1.6.41")
    // Google Play Billing: केवल Play Store वाला रूप
    "oprepImplementation"("com.android.billingclient:billing:9.2.1")
}
