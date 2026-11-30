# Google ML Kit Text Recognition: plugin Flutter mereferensikan model
# Chinese/Devanagari/Japanese/Korean secara opsional (compileOnly).
# Aplikasi hanya memakai model Latin, jadi abaikan kelas yang tidak dibundel
# agar build release (R8) tidak gagal.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
