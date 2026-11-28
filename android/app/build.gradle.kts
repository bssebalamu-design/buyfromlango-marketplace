import java.util.Properties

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
    "storePassword" to (keystoreProperties.getProperty("storePassword") ?: System.getenv("KEY_STORE_PASSWORD")),
    "storeFile" to (keystoreProperties.getProperty("storeFile") ?: System.getenv("KEYSTORE_FILE")),
)
val releaseKeystore = signingValues["storeFile"]?.let { file(it) }
val hasReleaseSigning = signingValues.values.all { !it.isNullOrBlank() } &&
    releaseKeystore?.isFile == true

android {
    namespace = "com.example.marketplace"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.marketplace"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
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
