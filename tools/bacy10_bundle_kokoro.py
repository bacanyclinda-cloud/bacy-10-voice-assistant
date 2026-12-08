"""Bundle the official quantized Kokoro model in the test APK, not in git."""
from pathlib import Path
import hashlib
import shutil
import sys
import tarfile
import tempfile
import urllib.request

URL = "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-int8-en-v0_19.tar.bz2"
DIGEST = "c9f0dd393615805b0bab050c340834d5e684e732aec91c0e860cd30e982c08bd"
SIZE = 103248205

def main(mobile: Path) -> None:
    target = mobile / "assets" / "chatgpt_kokoro"
    if target.exists():
        raise RuntimeError("Refusing to overwrite existing voice assets")
    with tempfile.TemporaryDirectory() as directory:
        temp = Path(directory)
        archive = temp / "kokoro.tar.bz2"
        with urllib.request.urlopen(URL, timeout=90) as response, archive.open("wb") as output:
            digest = hashlib.sha256()
            count = 0
            while chunk := response.read(1024 * 1024):
                count += len(chunk)
                if count > SIZE:
                    raise RuntimeError("Unexpected model size")
                digest.update(chunk)
                output.write(chunk)
        if count != SIZE or digest.hexdigest() != DIGEST:
            raise RuntimeError("Kokoro archive integrity check failed")
        unpacked = temp / "unpacked"
        unpacked.mkdir()
        with tarfile.open(archive, "r:bz2") as tar:
            members = tar.getmembers()
            if any(not (m.isfile() or m.isdir()) for m in members):
                raise RuntimeError("Unexpected archive member type")
            if sum(m.size for m in members) > 450 * 1024 * 1024:
                raise RuntimeError("Model archive unexpectedly large")
            tar.extractall(unpacked, filter="data")
        models = list(unpacked.rglob("model.int8.onnx"))
        if len(models) != 1:
            raise RuntimeError("Expected one INT8 model")
        source = models[0].parent
        for name in ("voices.bin", "tokens.txt", "espeak-ng-data", "LICENSE"):
            if not (source / name).exists():
                raise RuntimeError("Missing upstream file: " + name)
        shutil.copytree(source, target)
    directories = sorted({p.parent.relative_to(mobile).as_posix() + "/"
                          for p in target.rglob("*") if p.is_file()})
    pubspec = mobile / "pubspec.yaml"
    text = pubspec.read_text(encoding="utf-8")
    anchor = "\n  assets:\n"
    if text.count(anchor) != 1:
        raise RuntimeError("Unexpected Flutter asset layout")
    text = text.replace(anchor, anchor + "".join("    - " + d + "\n" for d in directories), 1)
    pubspec.write_text(text, encoding="utf-8")
    print("Verified Kokoro assets bundled; upstream license retained.")

if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve())
