#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source_dir="$1/android/app/src/main"
mkdir -p fixture/src/main/java fixture/src/main/res/{xml,values}
cp "$source_dir/kotlin/com/livekit/example/VoiceAssistant/BacyAccessibilityService.kt" "$here/GestureCheck.kt" fixture/src/main/java/
cp "$source_dir/res/xml/bacy10_accessibility.xml" fixture/src/main/res/xml/
cp "$source_dir/res/values/strings.xml" fixture/src/main/res/values/
cd fixture
cat > settings.gradle <<'END'
pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name='VoiceTest'
END
cat > build.gradle <<'END'
plugins {
    id 'com.android.application' version '8.11.1'
    id 'org.jetbrains.kotlin.android' version '2.2.20'
}
android {
    namespace 'com.livekit.example.VoiceAssistantFlutter'
    compileSdk 36
    defaultConfig {
        applicationId 'za.co.bacy10.gesturetest'
        minSdk 24
        targetSdk 36
        versionCode 1
        versionName '1'
    }
    compileOptions { sourceCompatibility JavaVersion.VERSION_17; targetCompatibility JavaVersion.VERSION_17 }
    kotlinOptions { jvmTarget='17' }
}
END
cat > src/main/AndroidManifest.xml <<'END'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
  <application android:theme="@android:style/Theme.Material.Light.NoActionBar">
    <activity android:name=".GestureCheck" android:exported="true"/>
    <service android:name=".BacyAccessibilityService" android:permission="android.permission.BIND_ACCESSIBILITY_SERVICE" android:exported="true">
      <intent-filter><action android:name="android.accessibilityservice.AccessibilityService"/></intent-filter>
      <meta-data android:name="android.accessibilityservice" android:resource="@xml/bacy10_accessibility"/>
    </service>
  </application>
</manifest>
END
gradle --no-daemon assembleDebug
