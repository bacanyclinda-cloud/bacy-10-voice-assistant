"""Bundle pinned local model and Inter without committing binary weights."""
from pathlib import Path
import hashlib
import io
import json
import sys
import urllib.request
import zipfile
REV = "dd26da440ef0330c47919d1ecae0966d24022222"
BASE = f"https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/{REV}/"
MODEL = "qwen2.5-1.5b-instruct-q4_k_m.gguf"
SIZE = 1117320736
DIGEST = "6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e"
def fetch(url,limit):
    with urllib.request.urlopen(url,timeout=120) as r:
        data=r.read(limit+1)
    if not data or len(data)>limit:
        raise RuntimeError("Unexpected upstream asset size")
    return data
def main(mobile, separate_model=False):
    root=mobile/"assets/bacy_local"
    root.mkdir(parents=True,exist_ok=False)
    total=count=0
    if not separate_model:
        digest=hashlib.sha256()
        with urllib.request.urlopen(BASE+MODEL,timeout=120) as response:
            while chunk:=response.read(8*1024*1024):
                total+=len(chunk)
                if total>SIZE: raise RuntimeError("Model too large")
                digest.update(chunk)
                (root/f"part-{count:03d}.bin").write_bytes(chunk)
                count+=1
        if total!=SIZE or digest.hexdigest()!=DIGEST:
            raise RuntimeError("Bundled model integrity failure")
        (root/"manifest.json").write_text(json.dumps({"size":total,"sha256":DIGEST,"parts":count}))
    (root/"LICENSE.txt").write_bytes(fetch("https://www.apache.org/licenses/LICENSE-2.0.txt",50000))
    (root/"NOTICE.txt").write_text("Qwen project. Qwen2.5-1.5B-Instruct-GGUF, Apache 2.0. "+BASE+MODEL+"\n")
    fonts=mobile/"assets/bacy_fonts"
    fonts.mkdir(parents=True,exist_ok=False)
    data=fetch("https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip",80*1024*1024)
    specs=[]
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        names=z.namelist()
        for weight,style in [(400,"Regular"),(500,"Medium"),(600,"SemiBold"),(700,"Bold")]:
            matches=[n for n in names if Path(n).name in (f"Inter-{style}.ttf",f"Inter-{style}.otf")]
            if not matches: matches=[n for n in names if Path(n).name=="InterVariable.ttf"]
            if not matches: raise RuntimeError("Inter font missing")
            n=sorted(matches)[0]
            target=fonts/f"Inter-{weight}{Path(n).suffix}"
            target.write_bytes(z.read(n))
            specs.append((target.relative_to(mobile).as_posix(),weight))
        licenses=[n for n in names if Path(n).name.lower() in ("license.txt","ofl.txt")]
        if not licenses: raise RuntimeError("Inter license missing")
        (fonts/"LICENSE.txt").write_bytes(z.read(licenses[0]))
    pubspec=mobile/"pubspec.yaml"
    text=pubspec.read_text()
    anchor="\n  assets:\n"
    if text.count(anchor)!=1: raise RuntimeError("Unexpected Flutter asset layout")
    text=text.replace(anchor,anchor+"    - assets/bacy_local/\n    - assets/bacy_fonts/LICENSE.txt\n",1)
    font_assets="    - family: BacyInter\n      fonts:\n"+"".join(f"        - asset: {p}\n          weight: {w}\n" for p,w in specs)
    if "\n  fonts:\n" in text: text=text.replace("\n  fonts:\n","\n  fonts:\n"+font_assets,1)
    else: text=text.replace(anchor,"\n  fonts:\n"+font_assets+anchor,1)
    pubspec.write_text(text)
    print("Qwen downloads separately; Inter bundled." if separate_model else f"Verified bundled model: {total} bytes, {count} chunks. Inter bundled.")
if __name__=="__main__": main(Path(sys.argv[1]).resolve(), "--separate-model" in sys.argv[2:])
