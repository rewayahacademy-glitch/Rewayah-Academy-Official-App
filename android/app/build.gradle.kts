import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// La cle de signature vit hors du depot (ignoree par git) :
// `android/key.properties`, ou le fichier nomme par la variable
// `REWAYAH_CLE_ANDROID`. Quatre lignes : storeFile, storePassword, keyAlias,
// keyPassword. Voir docs/current/MAGASINS/00-LIRE-D-ABORD.md.
val fichierCle = System.getenv("REWAYAH_CLE_ANDROID")?.let { file(it) }
    ?: rootProject.file("key.properties")
val cle = Properties().apply {
    if (fichierCle.exists()) fichierCle.inputStream().use { load(it) }
}

android {
    namespace = "com.rewayahacademy.rewayah_academy"
    compileSdk = 37 // flutter_secure_storage exige 37 (HL-B-3)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Definitif des le premier depot au Play Store.
        applicationId = "com.rewayahacademy.rewayah_academy"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        // Google exige 36 (Android 16) depuis le 31/08/2026 : ecrit ici pour
        // qu'un changement de Flutter ne le fasse pas baisser en silence.
        // developer.android.com/google/play/requirements/target-sdk
        targetSdk = maxOf(36, flutter.targetSdkVersion)
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (fichierCle.exists()) {
            create("magasin") {
                storeFile = file(cle.getProperty("storeFile"))
                storePassword = cle.getProperty("storePassword")
                keyAlias = cle.getProperty("keyAlias")
                keyPassword = cle.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Sans fichier de cle, la cle de developpement : l'application se
            // construit et s'essaie, le Play Store la refuse.
            signingConfig = signingConfigs.getByName(
                if (fichierCle.exists()) "magasin" else "debug",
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
