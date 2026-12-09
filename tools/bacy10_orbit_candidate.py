"""Mark Orbit CI builds as a separate Android test install; no signing-key edits."""
from pathlib import Path
import sys

def replace(path: Path, old: str, new: str) -> None:
    contents = path.read_text(encoding="utf-8")
    if contents.count(old) != 1:
        raise RuntimeError(f"Candidate identity anchor changed in {path.name}")
    path.write_text(contents.replace(old, new, 1), encoding="utf-8")

def prepare(mobile: Path, restore: bool = False) -> None:
    replace(mobile / "pubspec.yaml", "version: 4.0.0+44", "version: 4.0.5+49" if restore else "version: 4.0.4+48")
    gradle = mobile / "android/app/build.gradle"
    replace(gradle, 'applicationId = "za.co.bacy10.personalassistant"',
            'applicationId = "za.co.bacy10.personalassistant.orbit.restore"' if restore
            else 'applicationId = "za.co.bacy10.personalassistant.orbit"')
    # Ask Android to extract native libraries at install instead of loading
    # them directly from the APK; this is an isolated compatibility candidate.
    config = gradle.read_text(encoding="utf-8")
    gradle.write_text(config + "\nandroid { packagingOptions { jniLibs { useLegacyPackaging = true } } }\n", encoding="utf-8")
    manifest = mobile / "android/app/src/main/AndroidManifest.xml"
    replace(manifest, 'android:label="BACY-10"', 'android:label="BACY Orbit Restore"' if restore else 'android:label="BACY Orbit"')
    replace(manifest, 'android:launchMode="singleTop"', 'android:launchMode="singleTask"')
    if restore:
        return  # Do not claim normal Orbit’s sign-in callback.
    replace(manifest, '            <!-- Specifies an Android theme', '''            <meta-data android:name="flutter_deeplinking_enabled" android:value="false" />
            <intent-filter>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="bacyorbit" android:host="return" />
            </intent-filter>
            <!-- Specifies an Android theme''')

if __name__ == "__main__":
    prepare(Path(sys.argv[1]), restore='--restore' in sys.argv[2:])
