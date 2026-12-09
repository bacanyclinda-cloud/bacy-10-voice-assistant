"""Add only local document tools after generating the original V4.0 app."""
import re
import shutil
import sys
from pathlib import Path

assets = Path(__file__).resolve().parents[1] / "experimental/v40-utilities"
mobile = Path(sys.argv[1])
settings = mobile / "lib/screens/bacy10_provider_settings_screen.dart"
source = settings.read_text(encoding="utf-8")
import_anchor = "import 'bacy10_connections_catalog_screen.dart';"
tile_anchor = "        ListTile(\n          leading:const Icon(Icons.hub_outlined"
for anchor in (import_anchor, tile_anchor):
    if source.count(anchor) != 1:
        raise RuntimeError("Original V4 settings anchor missing or ambiguous")
source = source.replace(import_anchor, import_anchor + "\nimport 'bacy_office_export.dart';", 1)
source = source.replace(tile_anchor, """        ListTile(
          leading:const Icon(Icons.save_alt_outlined,color:Color(0xFFBEE7FC)),
          title:const Text('Export a document',style:TextStyle(color:Colors.white)),
          subtitle:const Text('Save text to Word or Excel',style:TextStyle(color:Color(0xFFABBFCC))),
          onTap:()=>showBacyOfficeExport(context),
        ),
""" + tile_anchor, 1)
settings.write_text(source, encoding="utf-8")
pubspec = mobile / "pubspec.yaml"
manifest = pubspec.read_text(encoding="utf-8")
add = {k: v for k,v in {"archive":"4.0.9","file_picker":"10.3.10"}.items()
       if not re.search(rf"(?m)^  {k}:", manifest)}
if add:
    manifest,n = re.subn(r"(?m)^dependencies:$",
                         lambda m: m[0] + "".join(f"\n  {k}: {v}" for k,v in add.items()),manifest)
    if n != 1:
        raise RuntimeError("Original V4 dependencies marker missing or ambiguous")
    pubspec.write_text(manifest, encoding="utf-8")
(mobile/"test").mkdir(exist_ok=True)
for path, dest in {
    "bacy_exports.dart":"lib/support/bacy_exports.dart",
    "bacy_office_export.dart":"lib/screens/bacy_office_export.dart",
    "bacy_v40_export_test.dart":"test/bacy_v40_export_test.dart",
}.items():
    shutil.copy2(assets/path,mobile/dest)
