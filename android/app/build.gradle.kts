import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Debug builds use Google's sample units; release builds select the production
// units in Dart. Keep a release-time check for both production app and unit ids.
val manifestFile = file("src/main/AndroidManifest.xml")
val adMobServiceFile = file("../../lib/core/ads/ad_mob_service.dart")
val productionAdMobIds = listOf(
    "ca-app-pub-7934748138064768~5358128562",
    "ca-app-pub-7934748138064768/3957416987",
    "ca-app-pub-7934748138064768/1702963749",
    "ca-app-pub-7934748138064768/1239929314",
)
val manifestContents = manifestFile.readText()
val adMobServiceContents = adMobServiceFile.readText()
val hasProductionAdMobIds =
    manifestContents.contains(productionAdMobIds.first()) &&
        productionAdMobIds.drop(1).all(adMobServiceContents::contains)

android {
    namespace = "com.learnlaw.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.learnlaw.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("upload") {
            val keyPropertiesFile = rootProject.file("key.properties")
            if (keyPropertiesFile.exists()) {
                val properties = Properties()
                properties.load(FileInputStream(keyPropertiesFile))
                storeFile = file(properties.getProperty("storeFile", "upload-keystore.jks"))
                storePassword = properties.getProperty("storePassword", "")
                keyAlias = properties.getProperty("keyAlias", "")
                keyPassword = properties.getProperty("keyPassword", "")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("upload")
            // Kept off on purpose. R8 shrinking is switched on by adding
            // `isMinifyEnabled = true` together with the rules in
            // proguard-rules.pro; that change must be followed by a full
            // on-device test pass (Drift, Supabase, AdMob all use reflection),
            // so it is not flipped here as part of a security review.
            isDebuggable = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    // A release build must never be signed with a debug key: Google Play
    // rejects it, and a build that fell back silently would look fine locally.
    // The check runs only for release tasks so `flutter run` keeps working.
    val signsRelease = gradle.startParameter.taskNames.any {
        it.contains("Release", ignoreCase = true) || it.contains("bundle", ignoreCase = true)
    }
    if (signsRelease) {
        require(rootProject.file("key.properties").exists()) {
            "Missing android/key.properties. A release build must be signed with the upload keystore."
        }
        if (!hasProductionAdMobIds) {
            logger.warn(
                "WARNING: production AdMob ids are missing from " +
                    "AndroidManifest.xml or lib/core/ads/ad_mob_service.dart.",
            )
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
