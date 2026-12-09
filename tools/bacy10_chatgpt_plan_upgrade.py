"""Optional native BACY-10 ChatGPT-plan test integration.
Run on the generated source tree only; production builds stay unchanged.
"""
from pathlib import Path
import re
import shutil

def apply(root: Path) -> None:
    mobile = root / "mobile"
    source = Path(__file__).resolve().parents[1] / "experimental" / "mobile"
    target = mobile / "lib" / "chatgpt_plan"
    files = (
        "chatgpt_plan_client.dart", "chatgpt_plan_oauth.dart",
        "chatgpt_model_policy.dart", "chatgpt_plan_login.dart",
        "chatgpt_plan_screen.dart", "chatgpt_oidc_validation.dart",
        "chatgpt_plan_device.dart", "chatgpt_plan_voice.dart",
        "bacy_design_system.dart", "bacy_modern_shell.dart", "bacy_presence.dart", "bacy_orbit_stage.dart", "bacy_offline_screen.dart", "bacy_offline_mic.dart", "bacy_gemma.dart", "bacy_model_restore.dart", "bacy_offline_guard.dart", "bacy_offline_preferences.dart", "bacy_voice_turn.dart", "bacy_long_memory.dart", "bacy_plugin_oauth.dart", "bacy_google.dart", "bacy_google_screen.dart", "bacy_phone_media.dart", "bacy_tasks.dart", "bacy_exports.dart", "bacy_media_client.dart", "bacy_creation_screen.dart",
    )
    target.mkdir(parents=True, exist_ok=True)
    for filename in files:
        shutil.copy2(source / filename, target / filename)
    pubspec = mobile / "pubspec.yaml"
    content = pubspec.read_text(encoding="utf-8")
    dependencies = {
        "crypto": "^3.0.6",
        "jose": "^0.3.5+2",
        "url_launcher": "^6.3.1",
        "flutter_secure_storage": "^9.2.4",
        "path_provider": "^2.1.5",
        "sherpa_onnx": "1.12.20",
        "audioplayers": "^6.1.0",
        "speech_to_text": "^7.0.0",
        "file_picker": "^10.3.3",
        "llama_flutter_android": "0.2.6",
        # Pin compatible versions: image 4.11.0 calls archive.decodeLazy,
        # which does not exist in archive 4.0.9 on Flutter 3.38.2.
        "pdf": "3.11.3",
        "archive": "4.0.9",
        "image": "4.5.4",
        "google_sign_in": "7.2.0",
        "video_player": "^2.10.0",
        "record": "6.1.2",
        "flutter_litert_lm": "0.3.0",
    }
    if content.count("\ndependencies:\n") != 1:
        raise RuntimeError("Unexpected mobile dependency layout")
    section = content.split("\ndependencies:\n", 1)[1]
    section = re.split(r"\n[^ #\n][^\n]*:\s*\n", section, maxsplit=1)[0]
    missing = "".join(f"  {name}: {version}\n" for name, version in dependencies.items()
                      if not re.search(rf"^  {re.escape(name)}:", section, re.M))
    content = content.replace("\ndependencies:\n", "\ndependencies:\n" + missing, 1)
    pubspec.write_text(content, encoding="utf-8")
    settings = mobile / "lib" / "screens" / "bacy10_provider_settings_screen.dart"
    text = settings.read_text(encoding="utf-8")
    anchor = "_panel('Google Gemini',["
    if text.count(anchor) != 1:
        raise RuntimeError("ChatGPT settings insertion anchor changed; inspect generated UI")
    panel = """_panel('ChatGPT plan · experimental',[
        _note('Connect your eligible ChatGPT plan directly from this phone. Plan limits apply. Kokoro voice runs on-device. You can opt into existing BACY memory. This test chat stores its own encrypted history.'),
        OutlinedButton(
          onPressed: busy ? null : () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ChatGptPlanDevice().screen(
              instructions: 'You are BACY 10, a personal assistant. Be natural, concise and truthful. Use the owner’s preferred familiar tone when appropriate. Do not claim actions succeeded unless confirmed.',
            )),
          ),
          child: const Text('Open ChatGPT chat'),
        ),
      ]),
      """
    text = "import '../chatgpt_plan/chatgpt_plan_device.dart';\n" + text.replace(anchor, panel + anchor, 1)
    def restyle_legacy(s):
        s = re.sub(r'backgroundColor:\s*const Color\(0x[0-9A-Fa-f]{8}\),?', '', s)
        s = re.sub(r'Card\(color:\s*const Color\(0x[0-9A-Fa-f]{8}\),', 'Card(', s)
        s = re.sub(r'(TextStyle\([^)]*?)color:\s*(?:Colors\.white|Color\(0x[0-9A-Fa-f]{8}\))\s*,?', r'\1', s)
        s = re.sub(r'(TextStyle\([^)]*?),\s*\)', r'\1)', s)
        return s
    text = restyle_legacy(text).replace("BACY-10 · AI Providers","Accounts and voice").replace("ChatGPT plan · experimental","ChatGPT (test connection)").replace("Open ChatGPT chat","Open conversation").replace("SAVE PROVIDERS & CONNECTION","Save changes").replace("PLEASE WAIT","Saving…").replace("MCP tools · Gmail, Calendar and more","Advanced app connections")
    settings.write_text(text, encoding="utf-8")
    for name in ("bacy10_owner_instructions_screen.dart","bacy10_connections_catalog_screen.dart","bacy10_memory_screen.dart"):
        legacy = mobile / "lib" / "screens" / name
        if legacy.exists():
            legacy.write_text(restyle_legacy(legacy.read_text(encoding="utf-8")), encoding="utf-8")


    # Install the modern shell around the real, unchanged LiveKit layout.
    # All original providers, controllers, session state and avatar remain mounted.
    app = mobile / "lib" / "app.dart"
    text = app.read_text(encoding="utf-8")
    changes = (
        ("child: MaterialApp(",
         "child: ValueListenableBuilder<BacyAppearance>(\n"
         "          valueListenable: BacyAppearanceStore.state,\n"
         "          builder: (context, appearance, _) => MaterialApp("),
        ("theme: buildTheme(isLight: true),\n"
         "            darkTheme: buildTheme(isLight: false),\n"
         "            themeMode: ThemeMode.dark,",
         "theme: BacyDesign.theme(appearance.mode, appearance.accent, Brightness.light),\n"
         "            darkTheme: BacyDesign.theme(appearance.mode, appearance.accent, Brightness.dark),\n"
         "            themeMode: appearance.mode == BacyTheme.system ? ThemeMode.system :\n"
         "              (appearance.mode == BacyTheme.graphite || appearance.mode == BacyTheme.midnight ? ThemeMode.dark : ThemeMode.light),\n"
         "            themeAnimationDuration: BacyDesign.motion,\n"
         "            themeAnimationCurve: BacyDesign.curve,"),
        ("home: Builder(", "home: BacyModernShell(child: Builder("),
        ("            ),\n          ),\n        ),\n      );",
         "            )),\n          )),\n        ),\n      );"),
    )
    for old, new in changes:
        if text.count(old) != 1:
            raise RuntimeError("Modern app shell anchor mismatch: " + old[:70])
        text = text.replace(old, new, 1)
    app.write_text("import 'chatgpt_plan/bacy_design_system.dart';\n"
                   "import 'chatgpt_plan/bacy_modern_shell.dart';\n" + text, encoding="utf-8")
    main = mobile / "lib" / "main.dart"
    text = main.read_text(encoding="utf-8")
    old = "  await dotenv.load("
    if text.count(old) != 1:
        raise RuntimeError("Theme startup anchor mismatch")
    text = text.replace(old, "  WidgetsFlutterBinding.ensureInitialized();\n"
                            "  await BacyAppearanceStore.load();\n" + old, 1)
    main.write_text("import 'chatgpt_plan/bacy_design_system.dart';\n" + text, encoding="utf-8")

    test_dir = mobile / "test"
    test_dir.mkdir(exist_ok=True)
    shutil.copy2(source / "tests" / "bacy_design_test.dart", test_dir / "bacy_design_test.dart")

    # Keep the original LiveKit visual as a selectable fallback; default to an open line field.
    # Only the painter changes: live audio, readiness and microphone state stay real.
    orb = mobile / "lib" / "widgets" / "bacy_live_orb.dart"
    text = orb.read_text(encoding="utf-8")
    anchor = "painter: _ReferenceHaloPainter("
    if text.count(anchor) != 1:
        raise RuntimeError("Original voice visual anchor changed")
    text = text.replace(anchor, """painter: BacyAppearanceStore.state.value.modernPresence
                  ? BacyPresencePainter(
                    phase: MediaQuery.disableAnimationsOf(context) ? 0 : _motion.value,
                    energy: energy,
                    accent: Theme.of(context).colorScheme.primary,
                    dark: Theme.of(context).brightness == Brightness.dark,
                  )
                  : _ReferenceHaloPainter(""", 1)
    orb.write_text("import '../chatgpt_plan/bacy_design_system.dart';\n"
                   "import '../chatgpt_plan/bacy_presence.dart';\n" + text, encoding="utf-8")
    welcome = mobile / "lib" / "screens" / "welcome_screen.dart"
    text = welcome.read_text(encoding="utf-8")
    anchor = "const SizedBox(width: 322, height: 322, child: BacyLiveOrb())"
    if text.count(anchor) == 1:
        text = text.replace(anchor, """SizedBox.square(
              dimension: (MediaQuery.sizeOf(context).shortestSide * .72).clamp(160.0, 320.0).toDouble(),
              child: const BacyLiveOrb())""", 1)
        welcome.write_text(text, encoding="utf-8")

    # Replace the presentation, retaining pairing and session callbacks.
    text = welcome.read_text(encoding="utf-8")
    text = text.replace(
        "    if (available) {\n      unawaited(BacyMemory.readAll()); // Sync after reconnecting or reinstall.\n      await _openVoice();\n    }",
        "    // Wait for an explicit Start voice or an enabled wake event.",
        1,
    )
    start = text.rfind("  @override\n  Widget build(BuildContext context)")
    if start < 0:
        raise RuntimeError("Voice landing build method not found")
    text = restyle_legacy(text[:start]) + '''  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    child: SafeArea(child: Consumer2<app.AppCtrl, sdk.Session>(
      builder: (ctx, controller, session, _) => Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(14,4,14,0),child:Row(children:[
          IconButton(tooltip:'Accounts',onPressed:()=>Navigator.of(ctx).push(MaterialPageRoute(builder:(_)=>const BacyProviderSettingsScreen())),icon:const Icon(Icons.key_outlined)),
          const Spacer(),
          IconButton(tooltip:'Voice permissions',onPressed:_handsFreePermissions,icon:const Icon(Icons.tune_rounded)),
          IconButton(tooltip:'Default assistant',onPressed:_requestAssistantRole,icon:const Icon(Icons.settings_voice_outlined)),
        ])),
        Expanded(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(20),child:Column(mainAxisSize:MainAxisSize.min,children:[
          SizedBox(width:MediaQuery.sizeOf(context).width*.86,height:160,child:const BacyOrbitStage()),
          const SizedBox(height:20),
          Text(loading?'Getting ready…':!authorised?'Connect your voice':controller.isSessionStarting?'Connecting…':'Ready when you are',textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height:10),
          Text(controller.connectionError ?? status ?? 'Talk naturally.',textAlign:TextAlign.center,style:Theme.of(context).textTheme.bodyMedium?.copyWith(color:Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height:22),
          if(!loading&&!authorised)FilledButton.icon(onPressed:_activate,icon:const Icon(Icons.link_rounded),label:const Text('Connect voice')),
          if(authorised&&!controller.isSessionStarting)FilledButton.tonalIcon(onPressed:_openVoice,icon:const Icon(Icons.call_outlined),label:const Text('Start voice')),
        ])))),
      ]),
    )),
  );
}
'''
    text = text.replace("      ctrl.connect();","      unawaited(BacyMemory.readAll());\n      ctrl.connect();",1)
    text = text.replace("import '../widgets/bacy_live_orb.dart';", "import '../chatgpt_plan/bacy_orbit_stage.dart';")
    welcome.write_text(text, encoding="utf-8")
    android = mobile / "android" / "app" / "src" / "main"
    activities = list((android / "kotlin").rglob("MainActivity.kt"))
    if len(activities) != 1:
        raise RuntimeError("Android activity anchor changed")
    activity = activities[0]
    activity_source = activity.read_text(encoding="utf-8")
    hook = "        super.configureFlutterEngine(flutterEngine)"
    if activity_source.count(hook) != 1:
        raise RuntimeError("Android Flutter engine anchor changed")
    download_source = (source / "BacyModelDownload.kt").read_text(encoding="utf-8")
    package = re.search(r"(?m)^package\s+([\w.]+)$", activity_source)
    if not package:
        raise RuntimeError("Android package anchor changed")
    download_source = re.sub(r"(?m)^package .+$", "package " + package[1], download_source, count=1)
    (activity.parent / "BacyModelDownload.kt").write_text(download_source, encoding="utf-8")
    activity_source = activity_source.replace(hook, hook + "\n        BacyModelDownload(applicationContext).register(flutterEngine.dartExecutor.binaryMessenger)", 1)
    activity_source = activity_source.replace(
        hook,
        hook + """
        io.flutter.plugin.common.MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "bacy10/internet")
            .setMethodCallHandler { call, result ->
                if (call.method != "openInternetSettings") {
                    result.notImplemented()
                } else {
                    val action = if (android.os.Build.VERSION.SDK_INT >= 29)
                        android.provider.Settings.Panel.ACTION_INTERNET_CONNECTIVITY
                        else android.provider.Settings.ACTION_WIFI_SETTINGS
                    try { startActivity(android.content.Intent(action)); result.success(null) }
                    catch (_: Exception) { result.error("SETTINGS", "Android could not open Wi-Fi settings.", null) }
                }
            }
""".rstrip(), 1)
    activity.write_text(activity_source, encoding="utf-8")
    drawable = android / "res" / "drawable"
    drawable.mkdir(parents=True, exist_ok=True)
    (drawable / "bacy_mark.xml").write_text("""<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108">
    <path android:fillColor="#202B3D" android:pathData="M0,0H108V108H0Z"/>
    <path android:fillColor="#00000000" android:strokeColor="#F5F7FA" android:strokeWidth="7" android:strokeLineCap="round" android:pathData="M24,63 C36,63 41,28 54,28 C67,28 72,63 84,63 M24,77 C36,77 41,42 54,42 C67,42 72,77 84,77"/>
</vector>""", encoding="utf-8")
    manifest = android / "AndroidManifest.xml"
    manifest_text = manifest.read_text(encoding="utf-8")
    manifest_text = re.sub(r'android:(?:roundIcon|icon)="@(?:mipmap|drawable)/[^"]+"', lambda m: m.group(0).split("=")[0]+'="@drawable/bacy_mark"', manifest_text)
    if manifest_text.count("<queries>") != 1:
        raise RuntimeError("Android TTS service visibility anchor not found")
    manifest_text = manifest_text.replace("<queries>", """<queries>
        <intent>
            <action android:name="android.intent.action.TTS_SERVICE" />
        </intent>""", 1)
    manifest.write_text(manifest_text, encoding="utf-8")

    # Expose the existing local profile without initiating cloud requests.
    memory = mobile / "lib" / "support" / "bacy10_memory.dart"
    text = memory.read_text(encoding="utf-8")
    anchor = "  static Future<Map<String,String>> readAll() async {"
    if text.count(anchor) != 1:
        raise RuntimeError("Existing memory interface changed")
    text = text.replace(anchor, """  static Future<Map<String,String>> readLocal() async {
    final facts = await _local();
    facts.removeWhere((key, value) => value == _deleted);
    return facts;
  }

""" + anchor, 1)
    memory.write_text(text, encoding="utf-8")

    # llama_flutter_android requires Android API 26. Do not force the
    # manifest merger to accept unsupported Android API 24 devices.
    gradle_candidates = [mobile / "android" / "app" / name
                         for name in ("build.gradle.kts", "build.gradle")]
    gradle = next((p for p in gradle_candidates if p.is_file()), None)
    if gradle is None:
        raise RuntimeError("Android Gradle application configuration missing")
    text = gradle.read_text(encoding="utf-8")
    text, count = re.subn(
        r"(?m)^(\s*)minSdk(?:Version)?\s*(?:=\s*)?(?:flutter\.minSdkVersion|\d+)\s*$",
        lambda match: match.group(1) + ("minSdk = 26" if gradle.suffix == ".kts" else "minSdkVersion 26"),
        text,
    )
    if count != 1:
        raise RuntimeError("Android minSdk anchor changed")
    # Keep the release JNI entrypoints and Kotlin callbacks for local inference.
    # Native code can resolve callback names directly; Dart cannot catch SIGABRT.
    rules = gradle.parent / "proguard-rules.pro"
    existing = rules.read_text(encoding="utf-8") if rules.exists() else ""
    keep = """# BACY local inference JNI
-keep class com.write4me.llama_flutter_android.** { *; }
-keep class kotlin.jvm.functions.Function1
-keepclassmembers class * implements kotlin.jvm.functions.Function1 {
    public java.lang.Object invoke(java.lang.Object);
}
-keepclasseswithmembernames class * {
    native <methods>;
}
"""
    if keep not in existing:
        rules.write_text(existing + "\n" + keep, encoding="utf-8")
    if "proguard-rules.pro" not in text:
        release = r"(?m)^([ \t]*)release\s*\{"
        def preserve_jni(match):
            line = ('proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")'
                    if gradle.suffix == ".kts" else
                    'proguardFiles getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro"')
            return match.group(0) + "\n" + match.group(1) + "    " + line
        text, count = re.subn(release, preserve_jni, text)
        if count != 1:
            raise RuntimeError("Android release configuration changed; cannot safely attach JNI keep rules")
    gradle.write_text(text, encoding="utf-8")
