# Conservative keep rules for R8 minify/shrink in release builds.
# Flutter engine + embedding
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.**
# sherpa-onnx JNI (offline recitation) - native methods resolved by name
-keep class com.k2fsa.sherpa.onnx.** { *; }
-dontwarn com.k2fsa.sherpa.onnx.**
# Firebase / Google services
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**
# Kotlin coroutines / serialization reflection surfaces
-keepattributes Signature, InnerClasses, EnclosingMethod, *Annotation*
-keep class kotlin.** { *; }
-dontwarn kotlin.**
# Audio service / media session
-keep class com.ryanheise.** { *; }
-dontwarn com.ryanheise.**
