plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.liqaa_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    androidResources {
        noCompress += listOf("riv")
        ignoreAssetsPattern = "!.svn:!.git:!.ds_store:!*.scc:.*:!CVS:!thumbs.db:!picasa.ini:!*~:!sherpa-onnx-wasm-web.wasm"
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.liqaa_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

// Strip web-only WASM runtime bundled transitively by sherpa_onnx_web from Android builds.
tasks.configureEach {
    if (name.startsWith("copyFlutterAssets") || (name.startsWith("merge") && name.endsWith("Assets"))) {
        doLast {
            outputs.files.files.forEach { outDir ->
                if (outDir.isDirectory) {
                    listOf(
                        outDir.resolve("packages/sherpa_onnx_web"),
                        outDir.resolve("flutter_assets/packages/sherpa_onnx_web"),
                    ).filter { it.exists() }.forEach { it.deleteRecursively() }
                    // The AI Lab (Whisper STT, benchmark clips) is debug-only.
                    if (name.contains("Release") || name.contains("Profile")) {
                        listOf("assets/ai_models/whisper_tiny", "assets/audio_samples")
                            .flatMap { listOf(outDir.resolve(it), outDir.resolve("flutter_assets/$it")) }
                            .filter { it.exists() }
                            .forEach { it.deleteRecursively() }
                    }
                }
            }
        }
    }
}
