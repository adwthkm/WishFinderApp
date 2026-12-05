# Firebase finds its parts by name when it starts, so R8 must not remove or rename them
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-keep class * implements com.google.firebase.components.ComponentRegistrar { *; }
-keep class * implements com.google.firebase.components.ComponentRegistrar
-keep class com.google.firebase.provider.FirebaseInitProvider { *; }
-keep class com.google.firebase.crashlytics.** { *; }
-keep class io.flutter.plugins.firebase.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**