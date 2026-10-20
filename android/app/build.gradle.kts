import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Notifications push : actif seulement si android/app/google-services.json (projet Firebase) est présent
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// Clé de signature de la version finale (Play Store) : android/key.properties, hors git.
// Voir README, section « Publication ».
val proprietesCle = Properties()
val fichierCle = rootProject.file("key.properties")
if (fichierCle.exists()) {
    proprietesCle.load(FileInputStream(fichierCle))
}

android {
    namespace = "sn.terangafitness.teranga_fitness"
    compileSdk = 36 // requis par mobile_scanner (CameraX)
    ndkVersion = "27.0.12077973" // requis par les plugins (mobile_scanner, url_launcher…)

    compileOptions {
        isCoreLibraryDesugaringEnabled = true // requis par flutter_local_notifications
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // Identifiant définitif sur le Play Store : ne plus le modifier après publication
        applicationId = "sn.terangafitness.app"
        minSdk = 24 // Android 7.0 : requis par Firebase (notifications)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (fichierCle.exists()) {
            create("release") {
                keyAlias = proprietesCle["keyAlias"] as String
                keyPassword = proprietesCle["keyPassword"] as String
                storeFile = file(proprietesCle["storeFile"] as String)
                storePassword = proprietesCle["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Sans key.properties, signature de développement (refusée par le Play Store)
            signingConfig = if (fichierCle.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
