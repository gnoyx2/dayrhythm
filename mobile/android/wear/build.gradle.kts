import java.util.Properties

plugins {
    id("com.android.application")
}

android {
    namespace = "io.github.gnoyx2.dayrhythm.wear"
    compileSdk = 36

    defaultConfig {
        applicationId = "io.github.gnoyx2.dayrhythm"
        minSdk = 30
        targetSdk = 36
        versionCode = 100001
        versionName = "1.0.0"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        // Same Play upload key as the phone app (android/key.properties). Without it, release uses the debug key.
        val keyFile = rootProject.file("key.properties")
        if (keyFile.exists()) {
            val props = Properties().apply { keyFile.inputStream().use { load(it) } }
            create("release") {
                storeFile = file(props.getProperty("storeFile"))
                storePassword = props.getProperty("storePassword")
                keyAlias = props.getProperty("keyAlias")
                keyPassword = props.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("com.google.android.gms:play-services-wearable:20.0.1")
}
