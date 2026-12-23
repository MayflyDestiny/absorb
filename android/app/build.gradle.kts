import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.barnabas.absorb"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    buildFeatures {
        buildConfig = true
    }

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = (keystoreProperties["storeFile"] as String?)?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    defaultConfig {
        applicationId = "com.barnabas.absorb"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        resValue("string", "app_name", "Absorb")
        buildConfigField(
            "int",
            "ABSORB_BASE_VERSION_CODE",
            flutter.versionCode.toString()
        )
    }

    flavorDimensions += "distribution"
    productFlavors {
        // github + playstore keep the broad Flutter proguard keep. fdroid omits
        // it so R8 can strip Flutter's unused deferred-components manager, which
        // would otherwise drag proprietary Google Play Core class references into
        // the APK and fail F-Droid's scanner.
        create("github") {
            dimension = "distribution"
            proguardFiles("proguard-flutter-keep.pro")
        }
        create("playstore") {
            dimension = "distribution"
            proguardFiles("proguard-flutter-keep.pro")
        }
        // Local testing build that installs beside the stable app: its own
        // application id, name and icon tint, otherwise the github build.
        create("dev") {
            dimension = "distribution"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Absorb Dev")
            proguardFiles("proguard-flutter-keep.pro")
        }
        // GMS-free build for F-Droid: no Chromecast, Wear bridge, or in-app updater.
        create("fdroid") {
            dimension = "distribution"
        }
    }

    // GMS-touching Kotlin (cast + wear) is shared by github + playstore only.
    // fdroid gets src/fdroid/kotlin instead, which has no Google Play Services.
    // Uses java.srcDir (kotlin-android compiles it too) for broad Gradle/Kotlin
    // plugin compatibility.
    sourceSets {
        getByName("github").java.srcDir("src/gms/kotlin")
        getByName("playstore").java.srcDir("src/gms/kotlin")
        getByName("dev").java.srcDir("src/gms/kotlin")
    }

    buildTypes {
    debug {
        signingConfig = signingConfigs.getByName("release")
    }
    release {
        signingConfig = signingConfigs.getByName("release")
        isMinifyEnabled = true
        isShrinkResources = true
        proguardFiles(
            getDefaultProguardFile("proguard-android-optimize.txt"),
            "proguard-rules.pro"
        )
    }
}

    // F-Droid builds one APK per ABI and its recipe declares each build's code
    // as versionCode * 10 + abiCode, so that scheme has to stay exactly as it
    // is: flattening it would fail F-Droid's build and strand everyone already
    // installed on a higher code, since F-Droid never offers a lower one.
    // (Flutter's own split scheme puts the ABI in the highest digit, which
    // breaks F-Droid's update ordering, hence the override in the first place.)
    //
    // Everywhere else every APK keeps the plain build number, so the universal
    // APK and the per-ABI ones install over each other in either direction.
    val abiCodes = mapOf("armeabi-v7a" to 1, "arm64-v8a" to 2, "x86_64" to 3)
    applicationVariants.all {
        val variant = this
        outputs.all {
            val output = this as com.android.build.gradle.internal.api.ApkVariantOutputImpl
            val abi = output.filters.find { it.filterType == "ABI" }?.identifier
            val abiCode = abiCodes[abi]
            if (abiCode != null) {
                output.versionCodeOverride = if (variant.flavorName == "fdroid") {
                    variant.versionCode * 10 + abiCode
                } else {
                    // Flutter's split plugin already set abi * 1000 + code here,
                    // so the plain build number has to be written back over it.
                    variant.versionCode
                }
            }
            // Release assets are named so the GitHub page reads as two clearly
            // labelled families, and so the in-app updater can never hand a
            // device the wrong flavor. GitHub lists assets alphabetically, so
            // the names decide everything.
            //
            // This (github) flavor ships with the Google-services bits and
            // carries "-gms": absorb-<version>-<build>-gms-<abi>.apk. The
            // Android ABI tokens (universal / arm64-v8a / armeabi-v7a /
            // x86_64) stay in the name because updaters match them when
            // picking the download for the device.
            //
            // The GMS-free (fdroid) flavor ships the same release with
            // "-fdroid-" and ELF architecture names instead - aarch64 /
            // armv7 / amd64, and "all" rather than "universal" for the
            // every-ABI APK. The deliberately different tokens are the
            // safety: an updater picks its download by those tokens, so a
            // Google-services install can never be offered a GMS-free APK or
            // the other way round, however old the updater is. (Installing
            // the wrong flavor would put Google Play Services back on a
            // device that asked not to have them, or break one that needs
            // them.) The release workflow's fdroid staging step appends
            // these names; this flavor's gradle name is what lands on the
            // release directly.
            //
            // Ordering: f sorts above g, so the GMS-free family sits on top
            // of the page and this one below - on purpose. Within THIS family
            // the every-ABI APK sorts first ("all-universal" rather than
            // "universal" so it beats arm64-v8a/armeabi-v7a; the fdroid
            // family's own order is the workflow's business). A prerelease
            // "-pre" goes last on both families so the grouping survives beta
            // lists. Updaters select by token and the fdroid marker, never by
            // order, so the grouping costs them nothing. "-gms" is an
            // addition only: the name still carries no fdroid tokens, so both
            // current and shipped updaters classify these exactly as before.
            val packageKind = abi ?: "all-universal"
            val flavorTag = when (variant.flavorName) {
                "dev" -> "-dev"
                "github" -> "-gms"
                else -> ""
            }
            output.outputFileName =
                "absorb-${variant.versionName}-${variant.versionCode}$flavorTag-$packageKind.apk"
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
    testImplementation("junit:junit:4.13.2")

    // SAF document moves for custom download folders (MainActivity.moveBookToSaf).
    implementation("androidx.documentfile:documentfile:1.0.1")

    // The player's own file reader, for books Android's reader finds no audio
    // in (AudioWindowExtractor). Same version the player package brings.
    implementation("androidx.media3:media3-exoplayer:1.6.1")

    // Baseline armv8-a whisper engine for CPUs without dotprod/fp16 (Boox
    // Palma and friends); the plugin's Dart side picks it over the fast lib
    // at runtime.
    implementation(project(":whisper_ggml_plus_compat"))

    // Google Play Services — Chromecast + Wearable Data Layer (pushes ABS
    // session credentials to the paired Wear OS app so the watch can sign in
    // without typing on the watch keyboard). Scoped to github + playstore so
    // the fdroid flavor links no GMS.
    val gmsImpl = listOf(
        "com.google.android.gms:play-services-cast-framework:21.5.0",
        "com.google.android.gms:play-services-wearable:19.0.0",
        "org.jetbrains.kotlinx:kotlinx-coroutines-play-services:1.9.0",
        // Opens the watch app on the watch when the phone starts playing.
        // Its result is a Guava ListenableFuture; Guava already ships in
        // the app at runtime (same version), this only puts it on the
        // compile classpath.
        "androidx.wear:wear-remote-interactions:1.2.0",
        "com.google.guava:guava:33.3.1-android",
    )
    gmsImpl.forEach {
        add("githubImplementation", it)
        add("playstoreImplementation", it)
        add("devImplementation", it)
    }

    // audio_service's AudioService extends MediaBrowserServiceCompat, which the
    // GMS flavors get transitively from the cast SDK. Without GMS that class
    // vanishes from the classpath, so the fdroid flavor declares androidx.media
    // itself; MainActivity references AudioService as a type.
    add("fdroidImplementation", "androidx.media:media:1.7.0")
}

// F-Droid build must ship no Google Play Core (proprietary; the Flutter engine
// pulls it in for deferred components, which Absorb doesn't use). Scoped to the
// fdroid flavor so the github/playstore builds are unchanged.
configurations.matching { it.name.startsWith("fdroid") }.configureEach {
    exclude(group = "com.google.android.play")
}
