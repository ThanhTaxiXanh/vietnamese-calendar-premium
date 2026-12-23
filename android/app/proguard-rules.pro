# Flutter / Dart
-keep class io.flutter.** { *; }
-dontwarn io.flutter.embedding.**

# flutter_local_notifications
-keep class com.dexterous.** { *; }

# sqflite
-keep class com.tekartik.sqflite.** { *; }

# cryptography / Ed25519 / X25519
-keep class org.bouncycastle.** { *; }
-dontwarn org.bouncycastle.**

# Play Core (deferred components) is not used.
-dontwarn com.google.android.play.core.**
