group = "io.offerzy.flutter"
version = "0.2.1"

buildscript {
    val kotlinVersion = "2.4.20"
    repositories {
        google()
        mavenCentral()
    }

    dependencies {
        classpath("com.android.tools.build:gradle:9.3.1")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:$kotlinVersion")
    }
}

// Only extend existing project repositories. Settings-only builds declare the CDN in settings.gradle.kts.
rootProject.allprojects {
    if (!repositories.isEmpty()) {
        repositories.maven {
            url = uri("https://cdn.offerzy.io/maven")
            content { includeGroup("io.offerzy") }
        }
    }
}

plugins {
    id("com.android.library")
}

android {
    namespace = "io.offerzy.flutter"

    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets {
        getByName("main") {
            java.srcDirs("src/main/kotlin")
        }
        getByName("test") {
            java.srcDirs("src/test/kotlin")
        }
    }

    defaultConfig {
        minSdk = 24
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    // The Offerzy Android SDK this plugin wraps.
    implementation("io.offerzy:offerwall:0.2.0")
    // Pigeon runs the async show() in a coroutine on the main thread.
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
}
