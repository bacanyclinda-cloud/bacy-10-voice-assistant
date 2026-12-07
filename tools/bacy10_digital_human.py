"""Install the private portrait renderer and South African speech profile."""
from pathlib import Path
from shutil import copyfile

from bacy10_v49_documents_messages import once

FILES = Path(__file__).with_name("mobile_persona")
STYLE = (
    "Default to relaxed South African English pronunciation and rhythm. Sound like a young "
    "South African man speaking naturally with a friend: easy contractions, clear consonants, "
    "restrained humour and occasional dry delivery. Keep the cadence grounded and the accent "
    "consistent across replies. Use bro, yeah or neh only when it fits, without caricature. "
    "Wait through a brief hesitation or acknowledgement; yield when deliberately interrupted. "
    "For serious topics, slow down and use fewer words. Match deliberate language switches "
    "when you can handle them and ask a brief clarification when recognition is uncertain. "
    "You are BACY, the owner's AI digital representation. The Android avatar can respond locally "
    "to direct requests such as show an angry, happy, or serious face. Acknowledge expression "
    "requests naturally without claiming an on-screen action was verified."
)


def rewrite(path, updates):
    source = path.read_text(encoding="utf-8")
    for old, new in updates:
        source = once(source, old, new)
    path.write_text(source, encoding="utf-8")


def apply(root: Path) -> None:
    mobile = root / "mobile"
    lib = mobile / "lib"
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
