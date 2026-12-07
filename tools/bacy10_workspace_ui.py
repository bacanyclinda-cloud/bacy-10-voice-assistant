"""Install BACY's new navigation and sectioned settings without changing services."""
import re

def apply_workspace_ui(lib):
    app = lib / "app.dart"
    code = app.read_text()
    code = code.replace("import 'screens/welcome_screen.dart';", """import 'screens/welcome_screen.dart';
import 'screens/bacy10_memory_screen.dart';
import 'screens/bacy10_provider_settings_screen.dart';""")
    code = code.replace('home: Builder(', 'home: _BacyWorkspace(voice: Builder(')
    code = code.replace('              ),\n            ),\n          ),\n        ),\n      );', '              ),\n            )),\n          ),\n        ),\n      );')
    code += """
class _BacyWorkspace extends StatelessWidget {
  const _BacyWorkspace({required this.voice});
  final Widget voice;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: voice,
    bottomNavigationBar: NavigationBar(
      height: 65,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.graphic_eq_rounded), label: 'Talk'),
        NavigationDestination(icon: Icon(Icons.folder_open_rounded), label: 'Library'),
        NavigationDestination(icon: Icon(Icons.tune_rounded), label: 'Settings'),
      ],
      onDestinationSelected: (index) {
        if (index == 0) return;
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => index == 1
          ? const BacyMemoryScreen() : const BacyProviderSettingsScreen()));
      },
    ),
  );
}
"""
    for old, new in {
        "75462e":"244e88", "6d5849":"37596c", "f7f2ea":"eef5ff", "221f1c":"111e31",
        "877b70":"647990", "f1ddc2":"bfeaff", "261f19":"102737", "dcab81":"80c9ed",
        "171614":"101d30", "f8f0e5":"eef7ff", "91857a":"8299b4",
        "efe8df":"dceafa", "23201d":"1a2b44",
    }.items():
        code = code.replace(f"0xff{old}", f"0xff{new}")
    code = code.replace("      cardTheme:", """      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: raised, indicatorColor: scheme.primary.withValues(alpha: .22),
      ),
      cardTheme:""")
    app.write_text(code)
    settings = lib / "screens/bacy10_provider_settings_screen.dart"
    code = settings.read_text()
    code = code.replace("  bool busy = false;", """  bool busy = false;
  int section = 0;
  final pageScroll = ScrollController();
  static const sections = [
    ('Phone', Icons.smartphone_rounded),
    ('Voice', Icons.graphic_eq_rounded),
    ('Tools', Icons.extension_outlined),
  ];

  void showSection(int next) {
    if (section == next) return;
    setState(() => section = next);
    if (pageScroll.hasClients) pageScroll.jumpTo(0);
  }""")
    code = code.replace("    super.dispose();", "    pageScroll.dispose();\n    super.dispose();")
    code = code.replace("0xff23201d","0xff1a2b44").replace("0xff171614","0xff101d30")
    code = code.replace("0xffd2c3b4","0xffb9cbe0").replace("0xffe2b489","0xff80c9ed")
    code = code.replace("0xffc9bbac","0xffb9cbe0").replace("0xff514740","0xff3c5675").replace("0xffe6d2bf","0xffbfeaff")
    first = code.index("    appBar:AppBar(title:const Text('Settings')")
    last = code.index("      Card(color:", first)
    code = code[:first] + """    appBar: AppBar(title: const Text('Settings')),
    bottomNavigationBar: section == 0 ? null : SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: FilledButton.icon(onPressed: busy ? null : _save,
        icon: const Icon(Icons.save_outlined),
        label: Text(busy ? 'Saving…' : 'Save settings')),
    ),
    body: SafeArea(child: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
        child: Align(alignment: Alignment.centerLeft, child: Text(
          'Control centre', style: Theme.of(context).textTheme.headlineLarge)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        child: SizedBox(width: double.infinity, child: SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [for (var i = 0; i < sections.length; i++)
            ButtonSegment(value: i, label: Text(sections[i].$1), icon: Icon(sections[i].$2, size: 16)),
          ],
          selected: {section},
          onSelectionChanged: (value) => showSection(value.single),
        )),
      ),
      if (result.isNotEmpty) Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        child: Semantics(liveRegion: true, child: Text(result))),
      Expanded(child: ListView(controller: pageScroll, padding: const EdgeInsets.all(16), children: [
      if (section == 0) ...[
""" + code[last:]
    code = code.replace("      _panel('Google Gemini',[", """      ],
      if (section == 1) ...[
      _note('Keys are encrypted on this phone, not uploaded to cloud memory.'),
      _panel('Google Gemini',[""")
    code = code.replace("      _panel('MCP tools · Gmail, Calendar and more',[", """      ],
      if (section == 2) ...[
      _panel('MCP tools · Gmail, Calendar and more',[""")
    cut = code.index("      if(result.isNotEmpty)Padding")
    code = code[:cut] + """      ],
    ])),
    ])),
  );
}
"""
    code = code.replace("Choose a folder to grant read-only access. Bacy searches it only when asked.", "Grant folder access once. Android remembers that folder so BACY can search it again without asking you to select each file.")
    settings.write_text(code)
    home = lib / "screens/welcome_screen.dart"
    code = home.read_text()
    code = code[:code.index("  @override\n  Widget build(BuildContext context) => Material(")] + """  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xff101d30),
    child: SafeArea(child: Consumer2<app.AppCtrl, sdk.Session>(
      builder: (ctx, controller, session, _) => LayoutBuilder(
        builder: (context, box) => ListView(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
          children: [
            Row(children: [
              Text('BACY / 10', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              IconButton(tooltip: 'Hands-free permissions',
                onPressed: _handsFreePermissions, icon: const Icon(Icons.hearing_rounded)),
              IconButton(tooltip: 'Default Android assistant',
                onPressed: _requestAssistantRole, icon: const Icon(Icons.settings_voice_rounded)),
            ]),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: ColoredBox(
                color: const Color(0xff0a1524),
                child: SizedBox(height: (box.maxHeight * .49).clamp(175.0, 470.0).toDouble(),
                  child: const BacyLivePortrait()),
              ),
            ),
            const SizedBox(height: 20),
            Text('Talk to BACY', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 6),
            Text(controller.connectionError ?? status ??
              (loading ? 'Starting…' : 'Your assistant connects when ready.')),
            const SizedBox(height: 18),
            if (!loading && !authorised)
              FilledButton.icon(
                onPressed: _activate, icon: const Icon(Icons.lock_open_rounded),
                label: const Text('Restore voice connection')),
            if (authorised && !controller.isSessionStarting)
              FilledButton.icon(
                onPressed: _openVoice, icon: const Icon(Icons.mic_rounded),
                label: const Text('Reconnect voice')),
            if (loading || controller.isSessionStarting) const LinearProgressIndicator(),
          ],
        ),
      ),
    )),
  );
}
"""
    code = code.replace("import 'bacy10_provider_settings_screen.dart';\n", "")
    home.write_text(code)
    for name in ("agent_screen.dart", "bacy10_memory_screen.dart",
                 "bacy10_owner_instructions_screen.dart", "bacy10_connections_catalog_screen.dart"):
        path = lib / "screens" / name
        code = path.read_text()
        for old, new in {"2b1b15":"0b1729","171614":"101d30","23201d":"1a2b44",
                         "d2c3b4":"b9cbe0","c9bbac":"b9cbe0","e2b489":"80c9ed",
                         "e6d2bf":"bfeaff","514740":"3c5675"}.items():
            code = re.sub(f"0xff{old}", f"0xff{new}", code, flags=re.I)
        path.write_text(code)
