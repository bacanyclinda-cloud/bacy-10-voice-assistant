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
    settings.write_text(text, encoding="utf-8")
