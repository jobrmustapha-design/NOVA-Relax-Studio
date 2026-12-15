plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.elaprint.novarelax"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Final applicationId (unchanged since V3): Play Console products,
        // AdMob app and store listing must all be created under this ID.
        applicationId = "com.elaprint.novarelax"
        // Flutter defaults (compileSdk/targetSdk 36, minSdk 24) satisfy
        // google_mobile_ads 8.0.0, which requires compileSdk 36 / minSdk 24.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // R8 minification ON with explicit keep rules. Without
            // proguard-rules.pro, R8 stripped the Room-generated
            // WorkDatabase_Impl used by WorkManager (transitive dep of
            // google_mobile_ads) and the app crashed natively at launch
            // in InitializationProvider, before any Dart code ran
            // (Redmi, 4.0.0/4.0.1). Resource shrinking stays OFF: it buys
            // little here and is another class of release-only breakage.
            isMinifyEnabled = true
            isShrinkResources = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            // Debug-key signed on purpose for now: this repo holds no keystore
            // and no key.properties (git-ignored secrets). Release APK/AAB
            // artifacts are test builds only, NOT Google Play submissions.
            // Before store submission, wire a real upload keystore locally /
            // via CI secrets (see docs/MIGRATION_V4.md).
            signingConfig = signingConfigs.getByName("debug")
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
