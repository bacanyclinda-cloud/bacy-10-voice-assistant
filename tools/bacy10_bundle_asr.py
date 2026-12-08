"""Bundle English on-device speech recognition from a pinned upstream revision."""
import hashlib
from pathlib import Path
import sys
import urllib.request

REV = "d026532c022fa99fd789d6b32446a1df7b6bfc43"
BASE = "https://huggingface.co/csukuangfj/sherpa-onnx-whisper-tiny.en/resolve/" + REV + "/"
FILES = {
    "tiny.en-encoder.int8.onnx": (12937772, "0ce578b827c94a961aacb8fa14b02f096504b337e5c94be37c36238cbe3e8bc6"),
    "tiny.en-decoder.int8.onnx": (89853865, "06c0e6ff6348d427e51839219d1c886c18cfdf411e629e33f5e1679bff9c1527"),
    "tiny.en-tokens.txt": (None, None),
}

def main(mobile):
    target = mobile / "assets" / "bacy_asr"
    target.mkdir(parents=True, exist_ok=False)
    for name, (size, digest) in FILES.items():
        sha = hashlib.sha256()
        count = 0
        with urllib.request.urlopen(BASE + name, timeout=120) as response, (target / name).open("wb") as output:
            while chunk := response.read(1024 * 1024):
                count += len(chunk)
                if count > (size or 2 * 1024 * 1024):
                    raise RuntimeError("Speech asset exceeds size limit")
                sha.update(chunk)
                output.write(chunk)
        if not count or (size is not None and count != size) or (digest and sha.hexdigest() != digest):
            raise RuntimeError("Speech asset integrity check failed: " + name)
        if name.endswith(".txt") and len((target / name).read_text(encoding="utf-8").splitlines()) < 50000:
            raise RuntimeError("Invalid token table")
    (target / "NOTICE.txt").write_text("OpenAI Whisper tiny.en (MIT), converted to ONNX by sherpa-onnx.\nSource: " + BASE + "\nSee https://github.com/openai/whisper/blob/main/LICENSE\n", encoding="utf-8")
    (target / "LICENSE.txt").write_text("""MIT License

Copyright (c) 2022 OpenAI

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
""", encoding="utf-8")
    pubspec = mobile / "pubspec.yaml"
    text = pubspec.read_text(encoding="utf-8")
    anchor = "\n  assets:\n"
    if text.count(anchor) != 1:
        raise RuntimeError("Unexpected Flutter assets")
    pubspec.write_text(text.replace(anchor, anchor + "    - assets/bacy_asr/\n", 1), encoding="utf-8")
    print("Bundled pinned Whisper English microphone model")

if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve())
