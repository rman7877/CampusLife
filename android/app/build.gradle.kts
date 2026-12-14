plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}
val releaseKey = providers.environmentVariable("CAMPUS_KEYSTORE")
val releasePassword = providers.environmentVariable("CAMPUS_KEYSTORE_PASSWORD")

android {
    namespace = "ir.sharif.mp.campus_life"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }
    defaultConfig {
        applicationId = "ir.sharif.mp.s403106498"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }
    signingConfigs {
        if (releaseKey.isPresent) {
            create("courseRelease") {
                storeFile = file(releaseKey.get())
                storePassword = releasePassword.get()
                keyAlias = "campuslife"
                keyPassword = releasePassword.get()
            }
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (releaseKey.isPresent) "courseRelease" else "debug")
        }
    }
}
dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
kotlin {
    compilerOptions { jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17 }
}
flutter { source = "../.." }
