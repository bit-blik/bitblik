import com.android.build.api.dsl.ApkSigningConfig
import com.android.build.api.dsl.SigningConfig
import java.io.FileInputStream
import java.util.Base64
import java.security.MessageDigest
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

fun getKeystoreFile(base64String: String?, hash: String, fileName: String): File {
    if (base64String == null) {
        throw GradleException("Keystore is null")
    }
    val decodedBytes = Base64.getDecoder().decode(base64String)
    val tempFile = File("${layout.buildDirectory.get()}/keystores/${fileName}")
    tempFile.parentFile.mkdirs()
    tempFile.writeBytes(decodedBytes)

    val digest = MessageDigest.getInstance("SHA-256")
    val tmpHash = digest.digest(decodedBytes)
    if (tmpHash.joinToString("") { "%02x".format(it) } != hash) {
        throw GradleException("Keystore hash mismatch")
    }
    return tempFile
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = if (keystorePropertiesFile.exists()) {
    Properties().apply {
        load(FileInputStream(keystorePropertiesFile))
    }
} else {
    Properties()
}

android {
    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("keyFile") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }
}

fun getSigningConfig(): ApkSigningConfig? {
    if (!System.getenv("KEYSTORE").isNullOrEmpty()) {
        println("Signing: using env vars")
        val cfg = android.signingConfigs.create("env") {
            keyAlias = System.getenv("KEY_ALIAS")
            keyPassword = System.getenv("KEY_PASSWORD")
            storeFile = System.getenv("KEYSTORE")?.let {
                getKeystoreFile(
                    it,
                    System.getenv("KEYSTORE_SHA256"),
                    "store.jks"
                )
            }
            storePassword = System.getenv("KEYSTORE_PASSWORD")
        }
        return cfg
    }
    if (keystorePropertiesFile.exists()) {
        println("Signing: using key.properties")
        return android.signingConfigs.getByName("keyFile")
    }
    println("Signing: no key.properties or KEYSTORE env found, using default debug signing")
    return null
}

// pick signing config (null means: fall back to default debug signing, release will fail without one)
val cfg = getSigningConfig()

android {
    namespace = "app.bitblik"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "28.2.13676358"

    testOptions {
        unitTests.isIncludeAndroidResources = true
    }

    buildFeatures {
        resValues = true
    }

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "app.bitblik"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            if (cfg != null) {
                signingConfig = cfg
            } else {
                println("WARNING: no signing config (key.properties or KEYSTORE env) found, release build will be unsigned")
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
        debug {
            applicationIdSuffix = ".dev"
            if (cfg != null) {
                signingConfig = cfg
            }
            // else: leave unset -> AGP's default debug signing config is used
        }
        // For installing test builds over a slow connection: same app as debug,
        // but a fraction of its size. Keeps logs, readable stack traces and
        // DevTools; no hot reload, breakpoints or asserts. Only for arm64 phones:
        //   flutter build apk --profile --flavor bitblik -t lib/main_bitblik.dart \
        //     --target-platform android-arm64
        getByName("profile") {
            applicationIdSuffix = ".dev"
            if (cfg != null) {
                signingConfig = cfg
            }
        }
    }

    // Payment-system flavors. Use the matching entrypoint so the app's default
    // payment system is deterministic from process start:
    //   flutter build apk --flavor bitblik -t lib/main_bitblik.dart
    //   flutter build apk --flavor bitway -t lib/main_bitway.dart
    //   flutter build apk --flavor bittwint -t lib/main_bittwint.dart
    //   flutter build apk --flavor veksli -t lib/main_veksli.dart
    flavorDimensions += "system"
    productFlavors {
        create("bitblik") {
            dimension = "system"
            resValue("string", "app_name", "bitblik")
        }
        create("bitway") {
            dimension = "system"
            // Distinct appId; debug build adds `.dev` → me.bitway.dev
            applicationId = "me.bitway"
            resValue("string", "app_name", "bitway")
        }
        create("bittwint") {
            dimension = "system"
            applicationId = "app.bittwint"
            resValue("string", "app_name", "bittwint")
        }
        create("veksli") {
            dimension = "system"
            applicationId = "li.veks"
            resValue("string", "app_name", "veks.li")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11
    }
}

flutter {
    source = "../.."
}

dependencies {
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.14.1")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

// Flutter supplies merged assets outside AGP's normal unit-test dependency chain.
tasks.configureEach {
    val variant = Regex("package(.+)UnitTestForUnitTest").matchEntire(name)?.groupValues?.get(1)
    if (variant != null) {
        dependsOn("copyFlutterAssets$variant")
    }
}

// Native libraries compressed, and only for arm64. (Flutter adds the other ABIs
// to every build, so abiFilters cannot leave them out.)
androidComponents {
    onVariants(selector().withBuildType("profile")) { variant ->
        variant.packaging.jniLibs.useLegacyPackaging.set(true)
        variant.packaging.jniLibs.excludes.addAll(
            "lib/armeabi-v7a/**", "lib/x86/**", "lib/x86_64/**"
        )
    }
}
