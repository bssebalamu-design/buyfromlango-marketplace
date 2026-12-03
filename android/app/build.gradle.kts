import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        keystorePropertiesFile.inputStream().use { load(it) }
    }
}
val signingValues = mapOf(
    "keyAlias" to (keystoreProperties.getProperty("keyAlias") ?: System.getenv("KEY_ALIAS")),
    "keyPassword" to (keystoreProperties.getProperty("keyPassword") ?: System.getenv("KEY_PASSWORD")),
    "storePassword" to (keystoreProperties.getProperty("storePassword") ?: System.getenv("KEYSTORE_PASSWORD")),
    "storeFile" to (keystoreProperties.getProperty("storeFile") ?: System.getenv("KEYSTORE_FILE")),
)
val releaseKeystore = signingValues["storeFile"]?.let { file(it) }
val hasReleaseSigning = signingValues.values.all { !it.isNullOrBlank() } &&
    releaseKeystore?.isFile == true

android {
    namespace = "com.fasbec.buyfromlangoapp"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    // This is the new way to set Kotlin options in AGP 9.0+
    kotlin {
        compilerOptions {
            jvmTarget.set(JvmTarget.JVM_11)
        }
    }

    defaultConfig {
        applicationId = "com.fasbec.buyfromlangoapp"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    if (hasReleaseSigning) {
        signingConfigs {
            create("release") {
                keyAlias = requireNotNull(signingValues["keyAlias"])
                keyPassword = requireNotNull(signingValues["keyPassword"])
                storeFile = requireNotNull(releaseKeystore)
                storePassword = requireNotNull(signingValues["storePassword"])
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

val validateReleaseSigning = tasks.register("validateReleaseSigning") {
    doLast {
        if (!hasReleaseSigning) {
            throw GradleException(
                "Release signing is not configured. Add android/key.properties with " +
                    "keyAlias, keyPassword, storePassword, and storeFile, and ensure the keystore exists."
            )
        }
    }
}

tasks.configureEach {
    if (name.startsWith("package", ignoreCase = true) &&
        name.contains("Release", ignoreCase = true)
    ) {
        dependsOn(validateReleaseSigning)
    }
}

flutter {
    source = "../.."
}