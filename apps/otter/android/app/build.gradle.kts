import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The release key, which stays out of the repository: docs/releasing.md.
val releaseKey = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use(::load)
}

android {
    namespace = "dev.sofluffy.otter"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // The line between Otter and the helper for Android apps.
    buildFeatures {
        aidl = true
    }

    defaultConfig {
        applicationId = "dev.sofluffy.otter"
        // A test build that sits beside the Otter on a phone, with data of
        // its own: flutter build apk -P otter-id-suffix=.test
        applicationIdSuffix = providers.gradleProperty("otter-id-suffix").orNull
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // Native plugins can otherwise advertise ABIs for which a targeted
        // APK has no Flutter engine. Let Flutter handle split APKs itself.
        val targets = providers.gradleProperty("target-platform").orNull?.split(",").orEmpty()
        val abis = mapOf(
            "android-arm" to "armeabi-v7a",
            "android-arm64" to "arm64-v8a",
            "android-x64" to "x86_64",
        )
        if (!providers.gradleProperty("split-per-abi").orNull.toBoolean() &&
            targets.isNotEmpty() && targets.all { it in abis }
        ) {
            ndk.abiFilters.clear()
            ndk.abiFilters.addAll(targets.map(abis::getValue))
        }
    }

    // PRoot comes from the third_party/proot submodule. Without it checked
    // out, Otter builds without Linux.
    sourceSets["main"].jniLibs.srcDir("../../../../third_party/proot/jniLibs")

    // virglrenderer draws for Linux programs on the graphics chip. Without it
    // checked out, they draw on the processor.
    sourceSets["main"].jniLibs.srcDir("../../../../third_party/virglrenderer/jniLibs")

    // PocketNT runs Windows programs, and its own Windows programs are read
    // as assets. Without it checked out, Otter builds without Windows.
    sourceSets["main"].jniLibs.srcDir("../../../../third_party/pocketnt/jniLibs")
    sourceSets["main"].assets.srcDir("../../../../third_party/pocketnt/assets")

    packaging {
        // PRoot, virglrenderer and PocketNT ship as lib*.so and run from nativeLibraryDir,
        // the one place Android lets an app run programs from. That needs the
        // libraries on disk rather than left inside the APK.
        jniLibs {
            useLegacyPackaging = true
        }
    }

    signingConfigs {
        if (!releaseKey.isEmpty) {
            create("release") {
                storeFile = file(releaseKey.getProperty("storeFile"))
                storePassword = releaseKey.getProperty("storePassword")
                keyAlias = releaseKey.getProperty("keyAlias")
                keyPassword = releaseKey.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Without the release key it's a local preview, signed as a debug
            // build. scripts/package_android.sh refuses to package that.
            signingConfig = signingConfigs.findByName("release")
                ?: signingConfigs.getByName("debug")
            proguardFiles("proguard-rules.pro")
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

dependencies {
    // FileProvider, so Files can open a file in another app.
    implementation("androidx.core:core:1.13.1")
    // Shizuku, which starts the helper for Android apps without a computer.
    implementation("dev.rikka.shizuku:api:13.1.5")
    implementation("dev.rikka.shizuku:provider:13.1.5")
}
