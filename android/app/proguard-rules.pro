# Google ML Kit Text Recognition: plugin Flutter mereferensikan model
# Chinese/Devanagari/Japanese/Korean secara opsional (compileOnly).
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Pertahankan kelas Flutter, Firebase, Play Services, ML Kit, DataStore Proto,
# gRPC & image_picker apabila minifyEnabled diaktifkan kembali untuk Play Store.
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keep class io.flutter.** { *; }
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-keep class com.google.mlkit.** { *; }
-keep class com.google_mlkit_text_recognition.** { *; }
-keep class com.google_mlkit_commons.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class androidx.datastore.preferences.** { *; }
-keep class io.grpc.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**
-dontwarn com.google.mlkit.**
