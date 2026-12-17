# Aturan R8 / ProGuard untuk menjaga plugin Android pada release build Memorix
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# flutter_local_notifications & Gson
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.google.gson.** { *; }
-keepattributes *Annotation*,Signature

# Firebase & Play Services
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.errorprone.annotations.**

# Flutter PlayStoreDeferredComponentManager (tidak dipakai kecuali deferred components aktif)
-dontwarn com.google.android.play.core.**
