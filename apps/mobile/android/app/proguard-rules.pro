# Sablekeep — R8 keep kuralları (release küçültme). Flutter kendi kurallarını ekler; burada
# YANSIMA (reflection) ya da JNI ile erişilen yerel sınıflar korunur. Bir kural kaldırılırsa
# release build'i GERÇEK CİHAZDA docs/DEVICE_TEST.md S22 ile yeniden denenmeli.

# flutter_webrtc + libwebrtc: native (JNI) taraf Java sınıflarını ADIYLA çağırır.
-keep class org.webrtc.** { *; }
-keep class com.cloudwebrtc.webrtc.** { *; }
-dontwarn org.webrtc.**

# flutter_secure_storage (Android Keystore + EncryptedSharedPreferences).
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class androidx.security.crypto.** { *; }

# flutter_local_notifications: zamanlanmış bildirimleri Gson ile serileştirir.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# Uygulamanın kendi yerel sınıfları (MethodChannel köprüleri, ön plan servisi).
-keep class com.foxroot.tokengate_mobile.** { *; }

# Flutter deferred components / Play Core (kullanılmıyor; uyarıları sustur).
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
