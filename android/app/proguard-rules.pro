# Sique v5.0.0 — R8 / ProGuard Keep Rules

# Application entry points & Android AppWidget provider
-keep class com.h4rysh.sique.MainActivity { *; }
-keep class com.h4rysh.sique.SiqueMacroWidgetProvider { *; }

# Flutter embedding & generated plugin registrant
-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.embedding.engine.** { *; }

# Google Sign-In & Firebase Auth / Core
-keep class io.flutter.plugins.googlesignin.** { *; }
-keep class com.google.android.gms.auth.api.signin.** { *; }
-keep class io.flutter.plugins.firebase.** { *; }
-keep class com.google.firebase.FirebaseApp { *; }
-keep class com.google.firebase.auth.** { *; }
-keep class com.google.firebase.firestore.** { *; }
-keep class com.google.firebase.crashlytics.** { *; }
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile

# Health Connect & Flutter health plugin
-keep class cachet.plugins.health.** { *; }
-keep class androidx.health.connect.client.records.** { *; }
-keep class androidx.health.connect.client.permission.** { *; }

# SQLite native library bridge
-keep class eu.simonbinder.sqlite3_flutter_libs.** { *; }

# File Picker & Share Plus
-keep class com.mr.flutter.plugin.filepicker.** { *; }
-keep class dev.fluttercommunity.plus.share.** { *; }

# Mobile Scanner & ML Kit barcode scanning
-keep class dev.steenbakker.mobile_scanner.** { *; }
-keep class com.google.mlkit.vision.barcode.** { *; }

# Flutter embedding optionally references Play Core deferred components (unused)
-dontwarn com.google.android.play.core.**

