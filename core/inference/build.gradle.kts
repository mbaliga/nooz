plugins {
    alias(libs.plugins.android.library)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.serialization)
}

android {
    namespace = "${property("riverwip.packageBase")}.inference"
    compileSdk = 36

    // Pinned rather than left to whatever's on the machine/runner: this is
    // the first native (NDK/CMake) build in the project (Nooz Cast's
    // onnxruntime-android is a prebuilt AAR, no compilation needed), and an
    // explicit, known-good version keeps it reproducible across local
    // machines and CI. AGP/sdkmanager auto-downloads it on demand.
    ndkVersion = "27.2.12479018"

    defaultConfig {
        minSdk = 31
        // Matches app/build.gradle.kts's own restriction (see that file's
        // comment) — every ABI llama.cpp would otherwise also get built for
        // here (armeabi-v7a, x86, x86_64) is one the app never ships anyway.
        ndk { abiFilters += listOf("arm64-v8a") }
        externalNativeBuild {
            cmake {
                arguments += "-DCMAKE_BUILD_TYPE=Release"
                // Phones with 16 KB memory pages (and Play, for any app
                // targeting Android 15 or later) need libraries linked for
                // them. NDK r27 still defaults to 4 KB. CI checks the packaged
                // result with tools/check_page_size.py.
                arguments += "-DANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES=ON"
            }
        }
    }
    // The llama.cpp build this pulls in (see src/main/cpp/CMakeLists.txt) is
    // real C/C++ source compiled from scratch — unlike every other module
    // here, a clean build of this one takes several minutes.
    externalNativeBuild {
        cmake {
            path("src/main/cpp/CMakeLists.txt")
            version = "3.22.1"
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }

    // `full` may add ML Kit GenAI; `foss` must stay free of proprietary deps.
    // The llama.cpp runtime below is MIT-licensed and open source, so it's
    // built into both flavors, unlike ML Kit.
    flavorDimensions += "distribution"
    productFlavors {
        create("foss") { dimension = "distribution" }
        create("full") { dimension = "distribution" }
    }
}

dependencies {
    api(project(":core:model"))

    implementation(libs.androidx.core.ktx)
    implementation(libs.kotlinx.coroutines.android)
    implementation(libs.kotlinx.serialization.json)
    implementation(libs.onnxruntime.android)

    testImplementation(libs.junit)
    testImplementation(libs.kotlinx.coroutines.test)
}
