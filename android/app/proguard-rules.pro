# Google ML Kit Text Recognition: plugin Flutter mereferensikan model
# Chinese/Devanagari/Japanese/Korean secara opsional (compileOnly).
# Aplikasi hanya memakai model Latin, jadi abaikan kelas yang tidak dibundel
# agar build release (R8) tidak gagal.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Pertahankan jembatan plugin ML Kit & image_picker agar R8 tidak menghapus
# metode yang dipanggil melalui refleksi / MethodChannel pada build release.
-keep class com.google_mlkit_text_recognition.** { *; }
-keep class com.google_mlkit_commons.** { *; }
-keep class com.google.mlkit.vision.text.** { *; }
-keep class io.flutter.plugins.imagepicker.** { *; }
