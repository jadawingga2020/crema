# Keep Flutter & Crema native bridge classes intact under R8.
-keep class com.thanawutwongkongkeaw.crema.MainActivity { *; }
-keep class com.thanawutwongkongkeaw.crema.** { *; }

# Keep Flutter embedding & plugins.
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.tundralabs.fluttertts.** { *; }
-keep class com.lib.flutter_blue_plus.** { *; }
-keep class com.baseflow.permissionhandler.** { *; }
-keep class dev.fluttercommunity.plus.** { *; }

# Avoid noisy missing-class failures from optional Flutter Play Core references.
-dontwarn com.google.android.play.core.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.**
