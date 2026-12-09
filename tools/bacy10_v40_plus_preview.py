"""Make an isolated preview of the V4.0 utility backport. No signing changes."""
import sys
from pathlib import Path

mobile = Path(sys.argv[1])

def replace(path: Path, old: str, new: str) -> None:
    text = path.read_text(encoding="utf-8")
    if text.count(old) != 1:
        raise RuntimeError(f"Unexpected original V4.0 marker in {path.name}: {old!r}")
    path.write_text(text.replace(old, new, 1), encoding="utf-8")

replace(mobile / "pubspec.yaml", "version: 4.0.0+44", "version: 4.0.1+45")
gradle = mobile / "android/app/build.gradle"
replace(gradle, 'applicationId = "za.co.bacy10.personalassistant"',
        'applicationId = "za.co.bacy10.personalassistant.v4plus"')
replace(mobile / "android/app/src/main/AndroidManifest.xml",
        'android:label="BACY-10"', 'android:label="BACY-10 V4 Plus"')
with gradle.open("a", encoding="utf-8") as out:
    out.write("\nandroid { packagingOptions { jniLibs { useLegacyPackaging = true } } }\n")
