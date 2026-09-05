import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
}

val signingProperties = Properties()
val signingPropertiesFile = rootProject.file("key.properties")
if (signingPropertiesFile.exists()) {
    signingPropertiesFile.inputStream().use(signingProperties::load)
}

fun signingValue(environmentName: String, propertyName: String): String? =
    System.getenv(environmentName) ?: signingProperties.getProperty(propertyName)

val releaseStorePath = signingValue("RAVAAL_KEYSTORE_PATH", "storeFile")
val releaseStorePassword = signingValue("RAVAAL_KEYSTORE_PASSWORD", "storePassword")
val releaseKeyAlias = signingValue("RAVAAL_KEY_ALIAS", "keyAlias")
val releaseKeyPassword = signingValue("RAVAAL_KEY_PASSWORD", "keyPassword")
val releaseSigningComplete = listOf(
    releaseStorePath,
    releaseStorePassword,
    releaseKeyAlias,
    releaseKeyPassword,
).all { !it.isNullOrBlank() }
val releaseTaskRequested = gradle.startParameter.taskNames.any {
    it.contains("release", ignoreCase = true)
}

if (releaseTaskRequested && !releaseSigningComplete) {
    throw GradleException(
        "Release signing requires key.properties or RAVAAL_KEYSTORE_PATH, " +
            "RAVAAL_KEYSTORE_PASSWORD, RAVAAL_KEY_ALIAS and RAVAAL_KEY_PASSWORD.",
    )
}

dependencies {
    implementation("androidx.core:core-ktx:1.13.1")
    // Myket billing via AIDL (ir.mservices.market.InAppBillingService) - no external jar required for offline build.
    // For SDK 1.19 via JitPack, add at build time: implementation("com.github.myketstore:myket-billing-client:1.19")
}

android {
    namespace = "ir.ravaal.app"
    // flutter_secure_storage 11 publishes AAR metadata demanding API 37+.
    // targetSdk stays at 35 (the Myket requirement); compileSdk only controls
    // which APIs are available at compile time.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "ir.ravaal.app"
        minSdk = flutter.minSdkVersion
        targetSdk = 35
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // ABIs are selected by Flutter's --target-platform, not here: AGP
        // rejects ndk.abiFilters whenever --split-per-abi configures splits.
        // Release builds must pass:
        //   --split-per-abi --target-platform android-arm,android-arm64
    }

    signingConfigs {
        if (releaseSigningComplete) {
            create("release") {
                storeFile = file(releaseStorePath!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
            isDebuggable = false
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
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
