plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
    id("org.jetbrains.kotlin.plugin.serialization")
}

android {
    namespace = "com.fikrapp.app"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.fikrapp.app"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "0.1.0"

        // Fikr API server (backend/), same as iOS.
        buildConfigField("String", "FIKR_API_URL", "\"https://fikr-api.fikrapp.workers.dev\"")
    }

    buildTypes {
        debug {
            // RevenueCat Test Store key — public by design; never ship it in release.
            buildConfigField("String", "REVENUECAT_API_KEY", "\"test_LjSPAXMInlokMnoguTvrMlbjbrS\"")
        }
        release {
            // RevenueCat Google Play public key (starts with goog_). Empty = purchases unavailable.
            buildConfigField("String", "REVENUECAT_API_KEY", "\"\"")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    // The Quran text, translations and reflections are shared with the iOS app.
    sourceSets["main"].assets.srcDirs("../../ios/Fikr/Resources/Quran")

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    buildFeatures {
        compose = true
        buildConfig = true
    }
    packaging { resources.excludes += "/META-INF/{AL2.0,LGPL2.1}" }
}

dependencies {
    val composeBom = platform("androidx.compose:compose-bom:2024.12.01")
    implementation(composeBom)
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.compose.ui:ui-tooling-preview")
    debugImplementation("androidx.compose.ui:ui-tooling")

    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.lifecycle:lifecycle-runtime-compose:2.8.7")
    implementation("androidx.lifecycle:lifecycle-process:2.8.7")
    implementation("androidx.navigation:navigation-compose:2.8.5")

    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.7.3")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")

    // Prayer times (same Adhan family as iOS, MIT)
    implementation("com.batoulapps.adhan:adhan2:0.0.5")
    implementation("org.jetbrains.kotlinx:kotlinx-datetime:0.6.1")
    // Purchases
    implementation("com.revenuecat.purchases:purchases:8.22.1")
    // Recitation audio
    implementation("androidx.media3:media3-exoplayer:1.5.1")
    // Home-screen widget
    implementation("androidx.glance:glance-appwidget:1.1.1")
    implementation("androidx.glance:glance-material3:1.1.1")

    testImplementation("junit:junit:4.13.2")
}
