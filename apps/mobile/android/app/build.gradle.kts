import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release imzalama — gizli keystore android/key.properties'ten okunur (commitlENMEZ).
//
// DOSYA YOKSA RELEASE BUILD ARTIK HATA VERİR — sessizce debug anahtarına DÜŞMEZ.
//
// NEDEN: Android debug anahtarı evrenseldir (alias "androiddebugkey", parola
// "android"); herkeste aynı. Debug anahtarıyla imzalanmış bir release APK
// doğrudan (mağaza dışı, pilot) dağıtılırsa aynı imzayı herkes üretebildiği
// için cihazlar sahte bir "güncellemeyi" meşru güncelleme olarak kabul eder.
// Eski davranış sessizdi: build başarıyla bitiyor, dosya "release" adıyla
// çıkıyor ve imzanın debug olduğunu kimse fark etmiyordu.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseSigning = keystorePropertiesFile.exists()
if (hasReleaseSigning) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// Kontrol YALNIZCA release görevleri çalışacaksa tetiklenir; debug build'ler
// (günlük cihaz akışı, flutter test/analyze) etkilenmez. Konfigürasyon anında
// fırlatmak bütün build'leri kırardı, bu yüzden görev grafiği hazır olunca bakılır.
gradle.taskGraph.whenReady {
    val isReleaseBuild = allTasks.any { task ->
        val n = task.name
        (n.contains("Release") || n.contains("release")) &&
            (n.startsWith("assemble") || n.startsWith("bundle") ||
             n.startsWith("package") || n.startsWith("install"))
    }
    if (isReleaseBuild && !hasReleaseSigning) {
        throw GradleException(
            """
            RELEASE BUILD DURDURULDU: android/key.properties bulunamadi.

            Imzasiz birakilirsa build sessizce DEBUG anahtarina duserdi. O anahtar
            evrenseldir (alias androiddebugkey / parola android) - boyle imzalanmis
            bir APK dogrudan dagitilirsa, ayni imzayi herkes uretip cihazlara
            sahte 'guncelleme' gecirebilir.

            Cozum: android/key.properties.example (veya .template) dosyasini ornek
            alarak android/key.properties olustur ve gercek keystore bilgilerini gir.

            Yalnizca cihazda deneme yapiyorsan release'e gerek yok:
              flutter build apk --debug
            """.trimIndent()
        )
    }
}

android {
    namespace = "com.foxroot.tokengate_mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications (Faz 6.25) java.time API'lerini kullanır;
        // minSdk 24'te bunlar yoktur → desugaring ile geriye taşınır.
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // Google Play global yayın kimliği (GLOBAL_LAUNCH_PLAN G0). Yayından sonra
        // DEĞİŞTİRİLEMEZ. Eski `com.foxroot.tokengate` pilot kurulumları bunun üzerine
        // güncellenmez, cihazdan elle kaldırılmalıdır.
        applicationId = "com.foxroot.sablekeep"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Paylaşılan davet linkinin host'u (Android App Links). Dart tarafındaki
        // TG_INVITE_BASE_URL ile AYNI olmalı: -PinviteHost=join.example.com
        manifestPlaceholders["inviteHost"] =
            (project.findProperty("inviteHost") as String?) ?: "join.sablekeep.com"
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = (keystoreProperties["storeFile"] as String?)?.let { rootProject.file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Anahtar yoksa DEBUG'a DÜŞÜLMEZ. Buraya (release görevi olarak)
            // gelinebilmesi için yukarıdaki taskGraph kontrolünün geçmiş olması,
            // yani key.properties'in var olması gerekir. Yine de imzayı koşulsuz
            // atamak yerine açıkça release config'i veriyoruz ki gelecekte biri
            // taskGraph kontrolünü kaldırırsa build imzasız kalıp patlasın —
            // sessizce debug ile imzalanmasın.
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            }
            // R8 küçültme + kaynak budama (ship 3.11). Keep kuralları proguard-rules.pro'da;
            // her değişiklikten sonra release build GERÇEK CİHAZDA denenir (DEVICE_TEST S22).
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Yalnız desugaring için; uygulama koduna kütüphane EKLEMEZ.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
