# NOVA Relax Studio — R8/ProGuard keep rules (release builds).
#
# Root cause of the 4.0.0/4.0.1 launch crash on Redmi (proven by the
# device stack trace, 15/12/2026):
#   RuntimeException: Unable to get provider
#     androidx.startup.InitializationProvider
#   Caused by: Failed to create an instance of
#     androidx.work.impl.WorkDatabase
#     at androidx.work.WorkManagerInitializer
# WorkManager (transitive dependency of google_mobile_ads) creates its
# Room database by reflection (WorkDatabase_Impl). R8 in release stripped /
# renamed the generated Room implementation, so the app died natively in
# InitializationProvider.onCreate, before any Dart code ran. No
# proguardFiles were wired in build.gradle.kts.
#
# Fix: explicit keeps below + proguardFiles wired in the release buildType.
# Removing WorkManagerInitializer from the manifest was considered and
# rejected: the Google Mobile Ads SDK may call WorkManager.getInstance()
# internally, which would then throw IllegalStateException. Keeping the
# classes is the supported fix; the CI emulator smoke test now installs
# and launches the minified release APK to prove it.

# --- WorkManager + Room (the crash) ---
-keep class androidx.work.** { *; }
-keep interface androidx.work.** { *; }
-keep class androidx.room.** { *; }
-keep interface androidx.room.** { *; }
-keep class * extends androidx.room.RoomDatabase { *; }
-keep class **_Impl { *; }
-keep class androidx.sqlite.** { *; }
-keep class androidx.startup.** { *; }
-keep class com.google.common.util.concurrent.ListenableFuture { *; }
-dontwarn androidx.work.**
-dontwarn androidx.room.**

# --- Google Mobile Ads + UMP consent ---
-keep class com.google.android.gms.ads.** { *; }
-keep interface com.google.android.gms.ads.** { *; }
-keep class com.google.android.ump.** { *; }
-keep interface com.google.android.ump.** { *; }
-dontwarn com.google.android.gms.ads.**

# --- Google Play Billing (in_app_purchase) ---
-keep class com.android.billingclient.** { *; }
-keep interface com.android.billingclient.** { *; }
-dontwarn com.android.billingclient.**

# --- Flutter embedding / plugins ---
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.**

# --- Kotlin / coroutines metadata used reflectively by AndroidX ---
-keepattributes Signature, InnerClasses, EnclosingMethod, *Annotation*
-keep class kotlin.Metadata { *; }
-dontwarn kotlin.**
