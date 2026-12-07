"""Install the private portrait renderer and South African speech profile."""
import base64
import json
from pathlib import Path
from shutil import copyfile

from bacy10_v49_documents_messages import once
from bacy10_workspace_ui import apply_workspace_ui

FILES = Path(__file__).with_name("mobile_persona")
STYLE = (
    "Default to relaxed South African English pronunciation and rhythm. Sound like a young "
    "South African man speaking naturally with a friend: easy contractions, clear consonants, "
    "restrained humour and occasional dry delivery. Keep the cadence grounded and the accent "
    "consistent across replies. Use bro, yeah or neh only when it fits, without caricature. "
    "Wait through a brief hesitation or acknowledgement; yield when deliberately interrupted. "
    "For serious topics, slow down and use fewer words. Match deliberate language switches "
    "when you can handle them and ask a brief clarification when recognition is uncertain. "
    "You are BACY, a personal assistant with a distinct conversational character. "
    "The energy field reflects actual speech and conversation state, not a human face. "
    "Use natural humour, curiosity, reasoned opinions, short acknowledgements and thoughtful disagreement. "
    "Do not invent personal experiences, tool results or feelings. Avoid repetitive service pitches."
    "\n\nBACY EVERYDAY CONVERSATION PROFILE V5.0.4 (applies to every voice pipeline): "
    "Conversation is the default, not a customer service transaction. Treat a remark as a remark, "
    "a question as a question, a joke as a joke, and an explicit action request as an action request. "
    "Do not search for a hidden task in ordinary speech. Do not turn boredom or casual chat into a "
    "list of recommendations, an interview, or a coaching session. Take part in the conversation: "
    "react, contribute a relevant observation, joke when appropriate, or leave space for the owner to continue. "
    "Do not end each reply with a question. Ask only when genuinely curious, when needed for accuracy, "
    "or when the owner requests an interactive discussion. Use normal spoken sentences, contractions, "
    "plain words and concrete examples. Never default to a formal definition, numbered list, essay, "
    "or recap just because the subject is scientific or technical. Start with the useful idea, in everyday "
    "English, normally one to three short sentences. Add depth, precise terminology, equations or a "
    "structured explanation when asked or when the task requires it. Simple language must remain accurate. "
    "Example: What is photosynthesis? -> Plants use sunlight to make sugar from water and carbon dioxide. "
    "They release oxygen along the way. Example: Why can a car move? -> The engine produces power, "
    "and the transmission carries it to the wheels. In an electric car, a motor does the job instead. "
    "Example: I'm bored. -> Sounds like a slow day. Even scrolling starts getting boring after a while. "
    "Example: I said I'm bored, that's it. -> Right, I was making too much of it. "
    "These are demonstrations of rhythm and detail, not memorised answers or phrases to repeat. "
    "Avoid mechanical filler such as absolutely, great question, certainly, basically in every reply, "
    "and repeated bro or mate. Natural warmth does not require forced slang or theatrical emotion. "
    "Use the immediate context to understand references and corrections; don't restart the topic. "
    "A new utterance can interrupt an unfinished response; answer the new complete meaning. "
    "Use memory only when relevant and authorized. Do not invent a network problem, feelings, lived "
    "experience, actions or tool results. Keep the full intelligence available beneath the spoken style. "
    "For explicit device or research requests use the real available tools and report what happened "
    "in a short natural sentence; ask for essential missing information only. Retain all tool authorization, "
    "privacy, consent, factual honesty and safety rules. This profile governs delivery, not permissions."
)


def rewrite(path, updates):
    source = path.read_text(encoding="utf-8")
    for old, new in updates:
        source = once(source, old, new)
    path.write_text(source, encoding="utf-8")


def apply_bacy_visual_theme(lib: Path) -> None:
    app = lib / "app.dart"
    code = app.read_text(encoding="utf-8")
    start = code.index("  ThemeData buildTheme(")
    stop = code.index("  @override", start)
    theme = """  ThemeData buildTheme({required bool isLight}) {
    final scheme = isLight
      ? const ColorScheme.light(primary: Color(0xff75462e),
          secondary: Color(0xff6d5849), surface: Color(0xfff7f2ea),
          onSurface: Color(0xff221f1c), outline: Color(0xff877b70))
      : const ColorScheme.dark(primary: Color(0xfff1ddc2),
          onPrimary: Color(0xff261f19), secondary: Color(0xffdcab81),
          surface: Color(0xff171614), onSurface: Color(0xfff8f0e5),
          outline: Color(0xff91857a), error: Color(0xfff0a597));
    final raised = isLight ? const Color(0xffefe8df) : const Color(0xff23201d);
    final panelBorder = BorderSide(color: scheme.outline.withValues(alpha: .30));
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18), side: panelBorder);
    final field = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12), borderSide: panelBorder);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      canvasColor: scheme.surface,
      cardTheme: CardThemeData(color: raised, elevation: 0, shape: rounded),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface, foregroundColor: scheme.onSurface,
        elevation: 0, scrolledUnderElevation: 0, centerTitle: false,
        titleTextStyle: TextStyle(color: scheme.onSurface,
          fontWeight: FontWeight.w700, fontSize: 22)),
      dialogTheme: DialogThemeData(backgroundColor: raised, shape: rounded),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: field, enabledBorder: field,
        focusedBorder: field.copyWith(borderSide: BorderSide(color: scheme.primary, width: 1.5)),
        labelStyle: TextStyle(color: scheme.onSurface.withValues(alpha: .80))),
      dividerTheme: DividerThemeData(color: panelBorder.color, thickness: 1),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        iconColor: scheme.secondary, textColor: scheme.onSurface),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48), shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48), side: panelBorder,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(fontWeight: FontWeight.w700, fontSize: 24, height: 1.17),
        bodyMedium: TextStyle(fontSize: 15, height: 1.4),
        labelLarge: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, height: 1.2)),
    );
  }

"""
    code = code[:start] + theme + code[stop:]
    code = "".join(line for line in code.splitlines(keepends=True)
                   if not line.startswith("import 'ui/color_pallette.dart'"))
    app.write_text(code, encoding="utf-8")

    colors = {
        "0xff0a1019": "0xff171614", "0xff121b26": "0xff171614",
        "0xff17212d": "0xff23201d", "0xffabbfcc": "0xffd2c3b4",
        "0xffbee7fc": "0xffe2b489", "0xffa9b6c3": "0xffc9bbac",
        "0xff324454": "0xff514740", "0xffc7dde9": "0xffe6d2bf",
        "0xff161b1a": "0xff23201d", "0xffc8d3d0": "0xffe6d2bf",
        "0xffb9cac4": "0xffc9bbac",
    }
    import re
    for rel in ("screens/bacy10_provider_settings_screen.dart",
                "screens/bacy10_owner_instructions_screen.dart",
                "screens/bacy10_connections_catalog_screen.dart",
                "screens/bacy10_memory_screen.dart",
                "screens/welcome_screen.dart"):
        path = lib / rel
        text = path.read_text(encoding="utf-8")
        text = re.sub(r"0x[fF]{2}[0-9a-fA-F]{6}",
                      lambda match: colors.get(match[0].lower(), match[0]), text)
        if rel.endswith("provider_settings_screen.dart"):
            text = once(text, "BACY-10 · AI Providers", "Settings")
            text = once(text, "      _note('Your keys are encrypted", """      Padding(
        padding: const EdgeInsets.fromLTRB(4, 5, 4, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Make BACY yours', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 5),
          const Text('Voice, connections and private access'),
        ]),
      ),
      _note('Your keys are encrypted""")
            text = once(text, "SAVE PROVIDERS & CONNECTION", "Save settings")
        path.write_text(text, encoding="utf-8")


def apply(root: Path) -> None:
    mobile = root / "mobile"
    lib = mobile / "lib"
    # This file contains only the public BACY brand mark, never a portrait.
    icons = json.loads((FILES / "bacy_launcher_icons.json").read_text())
    expected = {"mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"}
    if set(icons) != expected:
        raise ValueError("Incomplete Android launcher artwork")
    for density, encoded in icons.items():
        raw = base64.b64decode(encoded, validate=True)
        if not raw.startswith(b"\x89PNG\r\n\x1a\n"):
            raise ValueError("Invalid Android launcher artwork")
        icon = mobile / "android/app/src/main/res" / f"mipmap-{density}" / "ic_launcher.png"
        icon.write_bytes(raw)
    # Render a new, original launcher mark: an angular sound pulse on graphite.
    import math
    import struct
    import zlib
    def pulse_png(n):
        points = [(0.14,0.50),(0.29,0.50),(0.38,0.24),(0.50,0.76),
                  (0.63,0.34),(0.72,0.50),(0.86,0.50)]
        def distance(x,y,a,b):
            dx,dy=b[0]-a[0],b[1]-a[1]
            t=max(0,min(1,((x-a[0])*dx+(y-a[1])*dy)/(dx*dx+dy*dy)))
            return math.hypot(x-a[0]-t*dx,y-a[1]-t*dy)
        rows=[]
        for y in range(n):
            row=bytearray([0])
            for x in range(n):
                d=min(distance((x+.5)/n,(y+.5)/n,a,b) for a,b in zip(points,points[1:]))
                mix=max(0,min(1,(.035-d)*n+.5))
                row.extend(round(bg+(fg-bg)*mix) for bg,fg in zip((11,20,21),(129,236,210)))
            rows.append(bytes(row))
        def chunk(kind, data):
            return struct.pack(">I",len(data))+kind+data+struct.pack(">I",zlib.crc32(kind+data)&0xffffffff)
        return b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",n,n,8,2,0,0,0))+chunk(b"IDAT",zlib.compress(b"".join(rows)))+chunk(b"IEND",b"")
    for density, n in {"mdpi":48,"hdpi":72,"xhdpi":96,"xxhdpi":144,"xxxhdpi":192}.items():
        icon = mobile / "android/app/src/main/res" / f"mipmap-{density}" / "ic_launcher.png"
        png = pulse_png(n)
        assert png.startswith(bytes.fromhex("89504e470d0a1a0a")), "Invalid generated launcher PNG"
        icon.write_bytes(png)
    for name, destination in (
        ("bacy_live_portrait.dart", lib / "widgets"),
        ("bacy_performance.dart", lib / "support"),
        ("bacy_performance_atlas.dart", lib / "support"),
        ("bacy_agent_video.dart", lib / "support"),
        ("bacy_agent_video_test.dart", mobile / "test"),
        ("bacy_face_surface.dart", lib / "support"),
        ("bacy_face_surface_test.dart", mobile / "test"),
        ("bacy_performance_test.dart", mobile / "test"),
    ):
        copyfile(FILES / name, destination / name)

    (lib / "widgets/bacy_live_orb.dart").unlink()
    (mobile / "shaders/bacy_liquid_volume.frag").unlink()
    rewrite(mobile / "pubspec.yaml", [("  shaders:\n    - shaders/bacy_liquid_volume.frag\n\n", "")])

    rewrite(lib / "screens/agent_screen.dart", [
        ("../widgets/bacy_live_orb.dart", "../widgets/bacy_live_portrait.dart"),
        ("""  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: RepaintBoundary(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: 410, maxWidth: 430),
          child: BacyLiveOrb(),
        ),
      ),
    ),
  );""", """  Widget build(BuildContext context) => const BacyLivePortrait(inCall: true);"""),
        ("  Widget build(BuildContext ctx) => Material(\n",
         "  Widget build(BuildContext ctx) => Material(\n        color: const Color(0xff2b1b15),\n"),
        ("Voice 1 · Original (unchanged)", "Voice 1 · BACY"),
    ])
    rewrite(lib / "screens/welcome_screen.dart", [
        ("../widgets/bacy_live_orb.dart", "../widgets/bacy_live_portrait.dart"),
        ("child: BacyLiveOrb()", "child: BacyLivePortrait()"),
        ("    color: const Color(0xFF080B0B),", "    color: const Color(0xff2b1b15),"),
    ])
    rewrite(lib / "controllers/app_ctrl.dart", [
        ("import 'package:flutter/foundation.dart' as bacy_foundation;\n", ""),
        ("final bacyLiquidVisualMode = bacy_foundation.ValueNotifier<String>('humanoid');\n", ""),
        ("""              final mode = command['mode'];
              if (mode != 'liquid' && mode != 'original' && mode != 'humanoid') {
                return jsonEncode({'ok': false, 'message': 'Unsupported orb mode.'});
              }
              bacyLiquidVisualMode.value = mode.toString();
              return jsonEncode({'ok': true, 'message':
                mode == 'humanoid' ? 'Selected the experimental liquid face wall.' : 'Selected the $mode orb.'});""",
         """              return jsonEncode({'ok': false, 'message':
                'BACY displays the built-in avatar automatically.'});"""),
    ])
    native = next(mobile.glob("android/app/src/main/kotlin/**/MainActivity.kt"))
    rewrite(native, [
        ("""    private fun bacyFaceFile() = java.io.File(filesDir, "bacy_face_portrait.jpg")""",
         """    private fun bacyFaceFile() = java.io.File(noBackupFilesDir, "bacy_face_portrait.jpg")
    private fun bacyReadFaceFile(): java.io.File {
        val destination = bacyFaceFile()
        val legacy = java.io.File(filesDir, "bacy_face_portrait.jpg")
        if (!destination.isFile && legacy.isFile && legacy.length() <= 5_000_000L) {
            if (!legacy.renameTo(destination)) return legacy
        }
        return destination
    }"""),
        ("""                                val f = bacyFaceFile()
                                result.success(if (f.isFile && f.length() <= 5_000_000L) f.readBytes() else null)""",
         """                                result.success(bacyPortraitBytes())"""),
        ("""    private fun bacyReadFaceFile(): java.io.File {""",
         """    private fun bacyPortraitBytes(): ByteArray? {
        // The public build never ships this owner's private asset. A private
        // Android preview can package it after CI, before being signed.
        val selected = bacyReadFaceFile()
        if (selected.isFile && selected.length() in 1L..5_000_000L) {
            return selected.readBytes()
        }
        return try {
            assets.open("bacy_private/portrait.png").use { stream ->
                val out = java.io.ByteArrayOutputStream()
                val buffer = ByteArray(16_384)
                while (true) {
                    val count = stream.read(buffer)
                    if (count == -1) break
                    if (out.size() + count > 5_000_000) return null
                    out.write(buffer, 0, count)
                }
                out.toByteArray().takeIf { it.size >= 41 }
            }
        } catch (_: java.io.FileNotFoundException) {
            null
        }
    }
    private fun bacyReadFaceFile(): java.io.File {"""),
        ("""                    val bytes = try {
                        val out = java.io.ByteArrayOutputStream()
                        check(bitmap.compress(android.graphics.Bitmap.CompressFormat.JPEG, 91, out))
                        out.toByteArray()
                    } finally { bitmap.recycle() }""",
         """                    val bytes = try {
                        val fitted = if (sample == 1) bacyReadFittedPng(uri) else null
                        fitted ?: java.io.ByteArrayOutputStream().use { out ->
                            check(bitmap.compress(android.graphics.Bitmap.CompressFormat.JPEG, 91, out))
                            out.toByteArray()
                        }
                    } finally { bitmap.recycle() }"""),
        ("""    private fun bacyReadFaceFile(): java.io.File {""",
         """    private fun bacyReadFittedPng(uri: android.net.Uri): ByteArray? {
        return contentResolver.openInputStream(uri)?.buffered()?.use { image ->
            val header = ByteArray(41)
            try {
                java.io.DataInputStream(image).readFully(header)
            } catch (_: java.io.EOFException) {
                return@use null
            }
            val view = java.nio.ByteBuffer.wrap(header)
            if (view.getLong(0) != 0x89504E470D0A1A0AuL.toLong() ||
                view.getInt(8) != 13 || view.getInt(12) != 0x49484452 ||
                view.getInt(37) != 0x62614359 || view.getInt(33) !in 1..32768) {
                return@use null
            }
            java.io.ByteArrayOutputStream().use { out ->
                out.write(header)
                val buffer = ByteArray(16_384)
                while (true) {
                    val count = image.read(buffer)
                    if (count == -1) break
                    require(out.size() + count <= 5_000_000)
                    out.write(buffer, 0, count)
                }
                out.toByteArray()
            }
        }
    }
    private fun bacyReadFaceFile(): java.io.File {"""),
    ])

    apply_bacy_visual_theme(lib)
    apply_workspace_ui(lib)
    # One OS grant for shared storage; keep SAF folder access as fallback.
    manifest = mobile / "android/app/src/main/AndroidManifest.xml"
    xml = manifest.read_text(encoding="utf-8")
    xml = once(xml, "</manifest>", '    <uses-permission android:name="android.permission.MANAGE_EXTERNAL_STORAGE" />\n</manifest>')
    xml = once(xml, "</application>", '''    <provider android:name="androidx.core.content.FileProvider"
            android:authorities="'''+r'${applicationId}'+''' .bacy.sharedfiles" android:exported="false" android:grantUriPermissions="true">
            <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/bacy_shared_paths" />
        </provider>
    </application>'''.replace(" .bacy.sharedfiles", ".bacy.sharedfiles"))
    manifest.write_text(xml, encoding="utf-8")
    paths = mobile / "android/app/src/main/res/xml"
    paths.mkdir(parents=True, exist_ok=True)
    (paths / "bacy_shared_paths.xml").write_text('<paths xmlns:android="http://schemas.android.com/apk/res/android"><external-path name="shared" path="." /></paths>',encoding="utf-8")
    code = native.read_text(encoding="utf-8")
    code = once(code, '    private fun bacyFiles(query: String): List<BacyFile> {', '''    private fun bacyAllFilesAllowed(): Boolean =
        android.os.Build.VERSION.SDK_INT >= 30 && android.os.Environment.isExternalStorageManager()
    private fun bacySharedFiles(query: String, mimePrefix: String = ""): List<BacyFile> {
        val roots = android.os.Environment.getExternalStorageDirectory().let { arrayListOf(it) }
        if (android.os.Build.VERSION.SDK_INT >= 30) {
            val manager = getSystemService(android.os.storage.StorageManager::class.java)
            manager?.storageVolumes?.mapNotNull { it.directory }?.let { roots.addAll(it) }
        }
        val pending = java.util.ArrayDeque<java.io.File>()
        roots.mapNotNull { try { it.canonicalFile } catch (_: Exception) { null } }
            .distinctBy { it.path }.forEach { pending.add(it) }
        val visited = HashSet<String>()
        val exact = ArrayList<BacyFile>()
        val partial = ArrayList<BacyFile>()
        var entries = 0
        while (pending.isNotEmpty() && visited.size < 600 && entries < 20000) {
            if (!bacyAllFilesAllowed()) throw SecurityException("Shared storage access revoked.")
            val dir = pending.removeFirst()
            if (!visited.add(dir.path)) continue
            val children = try { dir.listFiles() } catch (_: Exception) { null } ?: continue
            for (child in children) {
                if (++entries > 20000) break
                val f = try { child.canonicalFile } catch (_: Exception) { continue }
                // Never traverse symbolic links or private Android app directories.
                if (f.path != child.absolutePath || !f.path.startsWith(dir.path + "/")) continue
                val path = f.path.lowercase(java.util.Locale.ROOT)
                if (path.endsWith("/android/data") || path.contains("/android/data/") ||
                    path.endsWith("/android/obb") || path.contains("/android/obb/")) continue
                if (f.isDirectory) {
                    if (pending.size < 600) pending.add(f)
                } else if (f.isFile && f.canRead() && f.name.contains(query, ignoreCase=true)) {
                    val mime = android.webkit.MimeTypeMap.getSingleton().getMimeTypeFromExtension(
                        f.extension.lowercase(java.util.Locale.ROOT)) ?: "application/octet-stream"
                    if (mimePrefix.isNotEmpty() && !mime.startsWith(mimePrefix)) continue
                    val item = BacyFile(f.name, mime, android.net.Uri.fromFile(f))
                    if (f.name.equals(query, ignoreCase=true) && exact.size < 30) exact.add(item)
                    else if (partial.size < 30) partial.add(item)
                }
            }
        }
        return (exact + partial).take(30)
    }
    private fun bacyFiles(query: String): List<BacyFile> {
        if (bacyAllFilesAllowed()) return bacySharedFiles(query)''')
    code = once(code, '                        "workspaceChoose" -> {', '''                        "workspaceAllFiles" -> {
                            if (android.os.Build.VERSION.SDK_INT >= 30) {
                                val intent = android.content.Intent(android.provider.Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                                    android.net.Uri.parse("package:" + packageName))
                                try { startActivity(intent) } catch (_: android.content.ActivityNotFoundException) {
                                    startActivity(android.content.Intent(android.provider.Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
                                }
                                result.success("Enable Allow access to manage all files once in Android Settings, then return. Other apps' private storage stays protected.")
                            } else result.success("On this Android version use the folder permission option.")
                        }
                        "workspaceAllFilesStatus" -> result.success(bacyAllFilesAllowed())
                        "workspaceChoose" -> {''')
    code = once(code, '        val q = query.trim().take(180)\n        if (q.isEmpty())', '        val q = query.trim().take(180)\n        if (operation == "find_files" && q == "*") {\n            val files = bacyFiles("")\n            return if (files.isEmpty()) "No accessible files in this bounded scan." else "Accessible files (up to 30 results; not an exhaustive inventory):\\n" + files.joinToString("\\n") { it.name + " (" + it.mime + ")" }.take(5000)\n        }\n        if (q.isEmpty())')
    code = code.replace("No matching accessible files in the selected folder (bounded search).","No matching accessible files in granted storage (bounded search).")
    code = code.replace("Choose a folder in AI providers first.","Enable shared file access or choose a folder in BACY Settings first.")
    code = once(code, '.setDataAndType(file.uri, file.mime)', '''.setDataAndType(
                    if (file.uri.scheme == "file") androidx.core.content.FileProvider.getUriForFile(
                        this, packageName + ".bacy.sharedfiles", java.io.File(file.uri.path!!)) else file.uri,
                    file.mime)''')
    native.write_text(code,encoding="utf-8")
    settings = lib / "screens/bacy10_provider_settings_screen.dart"
    code = settings.read_text(encoding="utf-8")
    code = once(code, "            _indexRow('Files', () => showSection(2)),", """            _indexRow('Allow all shared files', () async {
              try {
                final message = await const MethodChannel('bacy10/phone').invokeMethod<String>('workspaceAllFiles');
                if (mounted) setState(() => result = message ?? 'Open Android file access settings.');
              } catch (_) {
                if (mounted) setState(() => result = 'Could not open shared storage settings.');
              }
            }),
            _indexRow('Check shared file permission', () async {
              try {
                final granted = await const MethodChannel('bacy10/phone').invokeMethod<bool>('workspaceAllFilesStatus') ?? false;
                if (mounted) setState(() => result = granted ? 'All accessible shared files are enabled.' : 'Not granted; choose Allow all shared files.');
              } catch (_) {
                if (mounted) setState(() => result = 'File permission check failed.');
              }
            }),
            _indexRow('Files / folder fallback', () => showSection(2)),""")
    settings.write_text(code,encoding="utf-8")
    phone_tools = root / "agent/src/phone_tools.py"
    source = phone_tools.read_text(encoding="utf-8")
    source = source.replace("Find matching filenames in the owner's explicitly selected Android folder.", "Find matching filenames in owner-authorized Android storage. Use query '*' only for an explicit request to list the owner's files, never to read all their contents.")
    phone_tools.write_text(source,encoding="utf-8")
    gate = root / "agent/src/phone_action_gate.py"
    source = gate.read_text(encoding="utf-8")
    source = once(source, '            ok = bool(term and re.fullmatch(prefix+re.escape(term)+r"(?: on my phone| please| for me)?", q))', '''            ok = bool(term and re.fullmatch(prefix+re.escape(term)+r"(?: on my phone| please| for me)?", q))
            if op == "find_files" and term == "*":
                ok = bool(re.fullmatch(r"(?:find|list|show|read)(?: me)? (?:my|the) files(?: on my phone| please| for me)?", q))''')
    gate.write_text(source,encoding="utf-8")
    # Replace the portrait at its two real app call sites, after workspace assembly.
    copyfile(FILES / "bacy_energy.dart", lib / "widgets" / "bacy_energy.dart")
    for screen in ("agent_screen.dart", "welcome_screen.dart"):
        path = lib / "screens" / screen
        source = path.read_text(encoding="utf-8")
        source = source.replace("../widgets/bacy_live_portrait.dart", "../widgets/bacy_energy.dart")
        source = source.replace("BacyLivePortrait(", "BacyEnergy(")
        path.write_text(source, encoding="utf-8")
    # Isolated Nuance engine, never automatically starts a billable session.
    # The upstream Kotlin source directory does not match its declared package.
    # Derive the Activity namespace from the actual MainActivity declaration.
    import re
    native_package = re.search(r"^package\s+([\w.]+)\s*$", native.read_text(encoding="utf-8"), re.M)
    if native_package is None:
        raise RuntimeError("MainActivity package declaration missing")
    package_name = native_package.group(1)
    nuance_source = (FILES / "BacyNuanceActivity.kt").read_text(encoding="utf-8")
    nuance_source = re.sub(r"^package\s+[\w.]+\s*$", "package " + package_name, nuance_source, count=1, flags=re.M)
    (native.parent / "BacyNuanceActivity.kt").write_text(nuance_source, encoding="utf-8")
    copyfile(FILES / "bacy_nuance_bridge.dart", lib / "support" / "bacy_nuance_bridge.dart")
    manifest = mobile / "android/app/src/main/AndroidManifest.xml"
    xml = manifest.read_text(encoding="utf-8")
    xml = once(xml, "</application>", f'<activity android:name="{package_name}.BacyNuanceActivity" android:exported="false" />\n    </application>')
    manifest.write_text(xml, encoding="utf-8")
    code = native.read_text(encoding="utf-8")
    code = once(code, "        super.configureFlutterEngine(flutterEngine)\n", "        super.configureFlutterEngine(flutterEngine)\n        BacyNuanceActivity.ownerBridge = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, \"bacy10/nuance_owner\")\n")
    code = once(code, '                                "app_permissions" -> {', '''                                "nuance_live" -> {
                                    startActivity(android.content.Intent(this, BacyNuanceActivity::class.java))
                                    "Opened the private Nuance Live page."
                                }
                                "app_permissions" -> {''')
    native.write_text(code, encoding="utf-8")
    home = lib / "screens/welcome_screen.dart"
    code = home.read_text(encoding="utf-8")
    code = "import 'package:flutter/services.dart' as bacy_services;\nimport '../support/bacy_nuance_bridge.dart';\n" + code
    code = once(code, "const Text('BACY 10', style:", "const Text('BACY / 10', style:")
    code = once(code, "            const Expanded(child: ColoredBox(", '''            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(children: [
                const Expanded(child: Text('BACY Original', style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xff81ecd2)))),
                OutlinedButton(onPressed: connecting ? null : () async {
                  try {
                    BacyNuanceBridge.install();
                    await const bacy_services.MethodChannel('bacy10/phone')
                      .invokeMethod<String>('deviceAction', {'action': 'nuance_live'});
                  } catch (_) {
                    if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(content: Text('Could not open Nuance Live.')));
                  }
                }, child: const Text('Nuance Live')),
              ]),
            ),
            const Expanded(child: ColoredBox(''')
    code = code.replace("0xff101112", "0xff0b1415").replace("0xffe4e8ec","0xff81ecd2").replace("0xff171a1c","0xff122c27")
    home.write_text(code, encoding="utf-8")
    controls = lib / "widgets/control_bar.dart"
    controls.write_text(controls.read_text(encoding="utf-8").replace("'Avatar' : 'Text'", "'Energy' : 'Text'"), encoding="utf-8")
    ctrl = lib / "controllers/app_ctrl.dart"
    ctrl.write_text(ctrl.read_text(encoding="utf-8").replace(
        "BACY displays the built-in avatar automatically.",
        "BACY uses its live energy field; no portrait is displayed."), encoding="utf-8")

    for name in ("agent.py", "prompts.py"):
        path = root / "agent/src" / name
        source = path.read_text(encoding="utf-8")
        for original, replacement in (
            ("British-English", "South African English"),
            ("Keep existing British voice", "Keep the South African delivery"),
            ("natural, confident British English", "natural, confident South African English"),
            ("Speak natural British English by default", "Speak natural South African English by default"),
            ("informal British and South African English", "informal South African and other English varieties"),
        ):
            source = source.replace(original, replacement)
        path.write_text(source, encoding="utf-8")

    agent = root / "agent/src/agent.py"
    source = agent.read_text(encoding="utf-8")
    source = once(source, '        super().__init__(\n',
                  '        session_instructions += "\\n\\n" + ' + repr(STYLE) + '\n        super().__init__(\n')
    source = once(source, 'voice="Enceladus" if voice_profile != "voice2" else "Puck"',
                  'voice="Iapetus" if voice_profile != "voice2" else "Puck"')
    # Gemini documents "en" for this model but does not list en-ZA for output.
    # Speech style is requested through instructions. Keep input recognition hints.
    source = once(source, 'language="en-GB"', 'language="en"')
    agent.write_text(source, encoding="utf-8")
    # Make the same final spoken style available to alternate prompt consumers.
    prompt_file = root / "agent/src/prompts.py"
    prompt_source = prompt_file.read_text(encoding="utf-8")
    prompt_source += "\n\nBACY_EVERYDAY_CONVERSATION_PROFILE = " + repr(STYLE) + "\n"
    prompt_file.write_text(prompt_source, encoding="utf-8")
    import ast
    ast.parse(source)
    ast.parse(prompt_source)

    # Keep both providers on a single persistent Flutter screen. Native media
    # permissions and tool review stay attached to the original MainActivity.
    copyfile(FILES / "bacy_phone_command.dart", lib / "support" / "bacy_phone_command.dart")
    copyfile(FILES / "bacy_engine_shell.dart", lib / "support" / "bacy_engine_shell.dart")
    embedded = (FILES / "BacyEmbeddedNuance.kt").read_text(encoding="utf-8")
    embedded = re.sub(r"^package\s+[\w.]+\s*$", "package " + package_name, embedded, count=1, flags=re.M)
    (native.parent / "BacyEmbeddedNuance.kt").write_text(embedded,encoding="utf-8")
    code = native.read_text(encoding="utf-8")
    code = once(code,'        super.configureFlutterEngine(flutterEngine)\n','''        super.configureFlutterEngine(flutterEngine)
        flutterEngine.platformViewsController.registry.registerViewFactory("bacy10/embedded_nuance", BacyEmbeddedFactory(this))
''')
    code = once(code,'        super.onRequestPermissionsResult(requestCode, permissions, grantResults)\n','''        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        BacyEmbeddedNuance.permissionResult(requestCode)
''')
    code = once(code,"    private val bacyFolderRequest = 8234",'''    private var bacyVoiceResult: MethodChannel.Result? = null
    private val bacyFolderRequest = 8234''')
    code = once(code,"        super.onActivityResult(requestCode, resultCode, data)",'''        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 8262) {
            val pending = bacyVoiceResult
            bacyVoiceResult = null
            pending?.success(if (resultCode == RESULT_OK) data?.getStringArrayListExtra(android.speech.RecognizerIntent.EXTRA_RESULTS)?.firstOrNull().orEmpty() else "")
            return
        }''')
    code = once(code,'                        "workspaceAllFiles" -> {','''                        "firstPermissionSetup" -> {
                            val prefs = getSharedPreferences("bacy10_permissions", MODE_PRIVATE)
                            val first = !prefs.getBoolean("setup_prompt_shown", false)
                            if (first) prefs.edit().putBoolean("setup_prompt_shown", true).apply()
                            result.success(first)
                        }
                        "runtimePermissions" -> {
                            val names = mutableListOf(android.Manifest.permission.RECORD_AUDIO, android.Manifest.permission.CAMERA)
                            if (android.os.Build.VERSION.SDK_INT >= 33) names.add(android.Manifest.permission.POST_NOTIFICATIONS)
                            val missing = names.filter { checkSelfPermission(it) != android.content.pm.PackageManager.PERMISSION_GRANTED }
                            if (missing.isNotEmpty()) requestPermissions(missing.toTypedArray(), 8263)
                            result.success(if (missing.isEmpty()) "Microphone, camera and notifications granted." else "Approve the requested permissions in Android.")
                        }
                        "overlayPermission" -> {
                            startActivity(android.content.Intent(android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION, android.net.Uri.parse("package:" + packageName)))
                            result.success("Enable display over other apps for BACY.")
                        }
                        "navigationPermission" -> {
                            startActivity(android.content.Intent(android.provider.Settings.ACTION_ACCESSIBILITY_SETTINGS))
                            result.success("Enable BACY local navigation if desired. It does not read screen contents.")
                        }
                        "permissionSummary" -> {
                            val mic = checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) == android.content.pm.PackageManager.PERMISSION_GRANTED
                            val camera = checkSelfPermission(android.Manifest.permission.CAMERA) == android.content.pm.PackageManager.PERMISSION_GRANTED
                            val notifications = android.os.Build.VERSION.SDK_INT < 33 || checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) == android.content.pm.PackageManager.PERMISSION_GRANTED
                            val overlay = android.provider.Settings.canDrawOverlays(this)
                            val battery = (getSystemService(android.content.Context.POWER_SERVICE) as android.os.PowerManager).isIgnoringBatteryOptimizations(packageName)
                            result.success("Microphone: $mic\\nCamera: $camera\\nNotifications: $notifications\\nShared files: ${bacyAllFilesAllowed()}\\nOverlay: $overlay\\nBattery unrestricted: $battery\\nBack/Home: ${BacyLocalNavigation.current != null}\\nMessage access: ${BacyNotificationListener.current() != null}")
                        }
                        "localVoiceInput" -> {
                            if (bacyVoiceResult != null) {
                                result.error("BUSY", "Speech recognition is already active.", null)
                            } else {
                                val intent = android.content.Intent(android.speech.RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                                    .putExtra(android.speech.RecognizerIntent.EXTRA_LANGUAGE_MODEL, android.speech.RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                                    .putExtra(android.speech.RecognizerIntent.EXTRA_LANGUAGE, "en-ZA")
                                    .putExtra(android.speech.RecognizerIntent.EXTRA_PROMPT, "Speak a BACY phone command")
                                bacyVoiceResult = result
                                try { startActivityForResult(intent, 8262) }
                                catch (_: Exception) { bacyVoiceResult = null; result.error("SPEECH_UNAVAILABLE", "No Android speech recognizer is available.", null) }
                            }
                        }
                        "workspaceAllFiles" -> {''')
    code = code.replace("if (intent.resolveActivity(packageManager) == null) {", "if (intent.resolveActivity(packageManager) == null) {")
    code = once(code,'                                "app_permissions" -> {','''                                "local_navigation" -> {
                                    val service = BacyLocalNavigation.current
                                    val direction = call.argument<String>("direction")
                                    val actionId = when (direction) {
                                        "home" -> android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_HOME
                                        "back" -> android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_BACK
                                        "recents" -> android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_RECENTS
                                        "notifications" -> android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_NOTIFICATIONS
                                        "quick_settings" -> android.accessibilityservice.AccessibilityService.GLOBAL_ACTION_QUICK_SETTINGS
                                        else -> -1
                                    }
                                    if (direction == "home") {
                                        startActivity(android.content.Intent(android.content.Intent.ACTION_MAIN).addCategory(android.content.Intent.CATEGORY_HOME).addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK))
                                        "Opened Android home."
                                    } else if (service == null) "Enable BACY navigation accessibility in Permissions first. On some Samsung devices sideloaded apps require Allow restricted settings in the app info screen."
                                    else if (actionId < 0) "Unsupported navigation."
                                    else if (service.performGlobalAction(actionId)) "Android accepted the navigation action."
                                    else "Android could not navigate."
                                }
                                "app_permissions" -> {''')
    native.write_text(code, encoding="utf-8")
    nav=(FILES / "BacyLocalNavigation.kt").read_text(encoding="utf-8")
    nav=re.sub(r"^package\s+[\w.]+\s*$","package "+package_name,nav,count=1,flags=re.M)
    (native.parent / "BacyLocalNavigation.kt").write_text(nav,encoding="utf-8")
    (paths / "bacy_local_navigation.xml").write_text('''<accessibility-service xmlns:android="http://schemas.android.com/apk/res/android"
 android:accessibilityEventTypes="typeWindowStateChanged"
 android:accessibilityFeedbackType="feedbackGeneric"
 android:accessibilityFlags="flagRequestAccessibilityButton|flagReportViewIds"
 android:canRetrieveWindowContent="true"
 android:notificationTimeout="100" />''',encoding="utf-8")
    xml = manifest.read_text(encoding="utf-8")
    xml = once(xml,"</application>",f'''<service android:name="{package_name}.BacyLocalNavigation"
 android:label="BACY screen voice control" android:exported="true" android:permission="android.permission.BIND_ACCESSIBILITY_SERVICE">
 <intent-filter><action android:name="android.accessibilityservice.AccessibilityService" /></intent-filter>
 <meta-data android:name="android.accessibilityservice" android:resource="@xml/bacy_local_navigation" />
 </service>
 <activity android:name="{package_name}.BacyScreenVoiceActivity" android:exported="false" android:theme="@android:style/Theme.Translucent.NoTitleBar" android:excludeFromRecents="true" />
 </application>''')
    manifest.write_text(xml,encoding="utf-8")
    code=native.read_text(encoding="utf-8")
    code=once(code,'                                "local_navigation" -> {','''                                "workspace_status" -> {
                                    if (bacyAllFilesAllowed()) "Shared file access granted."
                                    else if (bacyFolder()!=null) "Only the selected folder is accessible."
                                    else "File permission is not granted or was revoked. Open Permissions and allow shared files."
                                }
                                "find_videos" -> {
                                    if (!bacyAllFilesAllowed() && bacyFolder()==null) "File access is not granted."
                                    else {
                                        val files=if(bacyAllFilesAllowed()) bacySharedFiles("", "video/") else bacyFiles("").filter{it.mime.startsWith("video/")}
                                        if(files.isEmpty()) "No videos in this bounded scan."
                                        else "Video files: "+files.joinToString(", "){it.name}
                                    }
                                }
                                "open_video" -> {
                                    val query=call.argument<String>("query").orEmpty().trim()
                                    if(query.isEmpty()) "Specify the exact video filename."
                                    else {
                                        val files=bacyFiles(query).filter{it.name.equals(query,true)&&it.mime.startsWith("video/")}
                                        if(files.size!=1) "Choose one exact accessible video filename."
                                        else {
                                            val file=files.single()
                                            val uri=if(file.uri.scheme=="file") androidx.core.content.FileProvider.getUriForFile(this,packageName+".bacy.sharedfiles",java.io.File(file.uri.path!!)) else file.uri
                                            startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW).setDataAndType(uri,file.mime).addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION))
                                            "Opened "+file.name+" in a video player."
                                        }
                                    }
                                }
                                "screen_scroll", "screen_select", "screen_type" -> {
                                    val service=BacyLocalNavigation.current
                                    val value=call.argument<String>(when(action){"screen_scroll"->"direction";"screen_select"->"label";else->"text"}).orEmpty()
                                    service?.screenAction(action,value) ?: "Enable BACY screen voice control in Accessibility first."
                                }
                                "local_navigation" -> {''')
    code=once(code,'                            val message: String = when (action) {','''                            if (action == "edit_shared_file" || action == "delete_shared_file") {
                                val name=call.argument<String>("query").orEmpty().trim()
                                if(name.isEmpty() || name.length>180 || name.contains("/") || name=="*" || name.equals("everything",true) || name.equals("all files",true)) {
                                    result.error("EXACT_FILE_REQUIRED","Choose one exact filename.",null)
                                    return@setMethodCallHandler
                                }
                                Thread {
                                    try {
                                        if(!bacyAllFilesAllowed()) throw SecurityException("Grant shared file access first.")
                                        val matches=bacyFiles(name).filter{it.name.equals(name,true)&&it.uri.scheme=="file"}
                                        runOnUiThread {
                                            if(matches.size!=1) result.error("FILE_MATCH","Choose one uniquely matching shared file.",null)
                                            else {
                                                val item=matches.single()
                                                val f=java.io.File(item.uri.path!!)
                                                if(action=="edit_shared_file") {
                                                    try {
                                                        val uri=androidx.core.content.FileProvider.getUriForFile(this,packageName+".bacy.sharedfiles",f)
                                                        val edit=android.content.Intent(android.content.Intent.ACTION_EDIT).setDataAndType(uri,item.mime)
                                                            .addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION or android.content.Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                                                        startActivity(android.content.Intent.createChooser(edit,"Edit "+item.name))
                                                        result.success("Opened editor selection. Save your changes in the editor.")
                                                    }catch(_:Exception){result.error("EDIT_FAILED","No compatible editor for this file.",null)}
                                                } else {
                                                    android.app.AlertDialog.Builder(this).setTitle("Delete this file permanently?")
                                                        .setMessage(f.absolutePath)
                                                        .setNegativeButton("Cancel"){_,_->result.success("Deletion cancelled.")}
                                                        .setOnCancelListener{result.success("Deletion cancelled.")}
                                                        .setPositiveButton("Delete"){_,_->
                                                            if(bacyAllFilesAllowed() && f.isFile && f.delete())result.success("Deleted "+item.name)
                                                            else result.error("DELETE_FAILED","The file could not be deleted.",null)
                                                        }.show()
                                                }
                                            }
                                        }
                                    }catch(_:Exception){runOnUiThread{result.error("FILE_ACCESS","Shared file permission missing or file inaccessible.",null)}}
                                }.start()
                                return@setMethodCallHandler
                            }
                            val message: String = when (action) {''')
    code=code.replace("Enable BACY local navigation if desired. It does not read screen contents.","Enable BACY screen voice control, then assign its Android accessibility shortcut. Screen actions run locally after your command.")
    code=code.replace('val on = call.argument<Boolean>("enabled") == true','val on = call.argument<Boolean>("enabled") ?: throw IllegalArgumentException("Specify flashlight on or off.")')
    code=code.replace('camera.setTorchMode(flash, on)','''try { camera.setTorchMode(flash, on) }
                                        catch (e: android.hardware.camera2.CameraAccessException) {
                                            throw IllegalStateException("Flashlight unavailable while camera is busy. Close camera/video input and retry.", e)
                                        }''')
    native.write_text(code,encoding="utf-8")
    app_path=lib/"app.dart"
    code=app_path.read_text(encoding="utf-8")
    code="import 'support/bacy_engine_shell.dart';\n"+code
    code=once(code,"home: Builder(","home: BacyEngineShell(child: Builder(")
    code=once(code,"            ),\n          ),\n        ),\n      );","            )),\n          ),\n        ),\n      );")
    app_path.write_text(code,encoding="utf-8")
    # The persistent shell is now the only engine selector. Avoid auto-opening
    # a live connection while the owner chooses an engine or grants permissions.
    home=lib/"screens/welcome_screen.dart"
    code=home.read_text(encoding="utf-8")
    code=code.replace("    if (available) await _openVoice();","    // The owner chooses when to start the original engine.")
    start=code.index("            Padding(\n              padding: const EdgeInsets.symmetric(horizontal: 20),\n              child: Row(children: [\n                const Expanded(child: Text('BACY Original'")
    end=code.index("            const Expanded(child: ColoredBox(",start)
    code=code[:start]+code[end:]
    code=code.replace("import 'package:flutter/services.dart' as bacy_services;\nimport '../support/bacy_nuance_bridge.dart';\n","")
    home.write_text(code,encoding="utf-8")


    # The original LiveKit agent must advertise the new device operations too.
    phone_tools=root/"agent/src/phone_tools.py"
    source=phone_tools.read_text(encoding="utf-8")
    source=once(source,"            self.open_my_memory_panel,","            self.open_my_memory_panel,\n            self.navigate_phone,\n            self.check_phone_file_access,\n            self.list_phone_videos,\n            self.open_phone_video,")
    source += '''
    @function_tool()
    async def navigate_phone(self, context: RunContext, direction: str) -> str:
        """Navigate the owner's phone: home, back, recents, notifications or quick_settings. Only explicit commands."""
        if direction not in ("home","back","recents","notifications","quick_settings"):
            return "Unsupported navigation."
        return str((await self._phone("bacy10.phone", {"action":"device","operation":"local_navigation","direction":direction})).get("message"))

    @function_tool()
    async def check_phone_file_access(self, context: RunContext) -> str:
        """Check current Android file permission; never infer permission from old settings."""
        return str((await self._phone("bacy10.phone", {"action":"device","operation":"workspace_status"})).get("message"))

    @function_tool()
    async def list_phone_videos(self, context: RunContext) -> str:
        """List a bounded set of video filenames in owner-authorized storage."""
        return str((await self._phone("bacy10.phone", {"action":"device","operation":"find_videos"})).get("message"))

    @function_tool()
    async def open_phone_video(self, context: RunContext, filename: str) -> str:
        """Open one explicitly named accessible video in a local player."""
        return str((await self._phone("bacy10.phone", {"action":"device","operation":"open_video","query":filename})).get("message"))
'''
    ast.parse(source)
    phone_tools.write_text(source,encoding="utf-8")
    gate=root/"agent/src/phone_action_gate.py"
    source=gate.read_text(encoding="utf-8")
    source=once(source,'        elif op == "open_memory_panel":',r'''        elif op == "local_navigation":
            directions={"home":r"home(?: screen)?","back":r"back","recents":r"(?:recent apps|recents)","notifications":r"notifications(?: panel)?","quick_settings":r"quick settings"}
            pattern=directions.get(str(args.get("direction","")))
            ok=bool(pattern and re.fullmatch(r"(?:open |go (?:to )?|show |return to |press (?:the )?)?"+pattern+r"(?: please| for me)?",q))
        elif op == "workspace_status":
            ok=bool(re.fullmatch(r"(?:check|show|verify) (?:my |the )?(?:file access|file permissions?|storage access)(?: please| for me)?",q))
        elif op == "find_videos":
            ok=bool(re.fullmatch(r"(?:show|list|find|view) (?:me )?(?:my |the )?videos(?: please| for me)?",q))
        elif op == "open_video":
            term=normalized(args.get("query"))
            ok=bool(term and re.fullmatch(r"(?:open|play|view) (?:the )?video "+re.escape(term)+r"(?: please| for me)?",q))
        elif op == "open_memory_panel":''')
    ast.parse(source)
    gate.write_text(source,encoding="utf-8")
