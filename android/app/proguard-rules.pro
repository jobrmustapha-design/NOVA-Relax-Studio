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
# Fix: targeted keeps below + proguardFiles wired in the release buildType.
# Deliberately NOT blanket-keeping io.flutter.** / com.google.android.gms.**
# (first 4.0.2 attempt): that made R8 explode in CI time. Those SDKs ship
# their own consumer rules. Removing WorkManagerInitializer from the
# manifest was also rejected: the Ads SDK may call
# WorkManager.getInstance() internally and would then throw. The CI
# emulator smoke test installs and launches the minified release APK.

# --- WorkManager + Room (the crash) ---
-keep class androidx.work.impl.WorkDatabase { *; }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class androidx.work.WorkManagerInitializer { *; }
-keep class * extends androidx.room.RoomDatabase { *; }
-keep class androidx.room.RoomDatabase { *; }
-keep class **_Impl { *; }
-keep class androidx.startup.InitializationProvider { *; }
-keep class * extends androidx.work.ListenableWorker { *; }
-keep class androidx.work.impl.WorkManagerImpl { *; }
-keep class androidx.work.Configuration { *; }
-keep class androidx.sqlite.db.framework.FrameworkSQLiteOpenHelper { *; }
-dontwarn androidx.work.**
-dontwarn androidx.room.**
-dontwarn androidx.sqlite.**

# --- Ads / UMP / Billing: consumer rules cover the SDKs; silence warnings ---
-dontwarn com.google.android.gms.ads.**
-dontwarn com.google.android.ump.**
-dontwarn com.android.billingclient.**
-keep class com.google.android.gms.ads.MobileAds { *; }
-keep class com.android.billingclient.api.BillingClient { *; }

# --- Flutter embedding entry points ---
-keep class io.flutter.embedding.android.FlutterActivity { *; }
-keep class io.flutter.app.FlutterApplication { *; }
-dontwarn io.flutter.**

-keepattributes Signature, InnerClasses, EnclosingMethod, *Annotation*
-dontwarn kotlin.**
