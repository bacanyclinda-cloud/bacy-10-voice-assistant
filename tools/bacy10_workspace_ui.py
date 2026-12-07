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
    # Settings uses a document-like index. Each destination has a focused page.
    settings = lib / "screens/bacy10_provider_settings_screen.dart"
    code = settings.read_text()
    start = code.index('  static const sections')
    stop = code.index('  bool geminiSaved', start)
    code = code[:start] + """  static const sections = [
    ('', ''),
    ('Notification inbox', 'Choose what BACY can see from Android notifications.'),
    ('File access', 'Give BACY a folder to search.'),
    ('Google Gemini', 'Connect your own Google key.'),
    ('ElevenLabs', 'Set up an optional speaking voice.'),
    ('Voice connection', 'Pair this phone or change its endpoint.'),
    ('Tool servers', 'Connect tools you’ve already authorised.'),
  ];

  void showSection(int next) {
    if (section == next) return;
    setState(() { section = next; result = ''; });
    if (pageScroll.hasClients) pageScroll.jumpTo(0);
  }
""" + code[stop:]
    a = code.index('  Widget _panel(')
    b = code.index('  @override\n  Widget build', a)
    code = code[:a] + """  Widget _panel(String title, List<Widget> contents) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: contents,
  );

  Widget _note(String value) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Text(value, style: const TextStyle(color: Color(0xff445449), fontSize: 14, height: 1.5)),
  );

  Widget _indexRow(String number, String label, String detail, VoidCallback open) =>
    InkWell(onTap: open, child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 42, child: Text(number, style: const TextStyle(
          color: Color(0xff526344), fontFamily: 'monospace', fontSize: 13))),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          const SizedBox(height: 3), Text(detail),
        ])),
        const SizedBox(width: 10), const Text('›', style: TextStyle(fontSize: 24, height: 1)),
      ]),
    ));
""" + code[b:]
    a = code.index('  @override\n  Widget build')
    b = code.index("      _panel('Messages & permissions'", a)
    code = code[:a] + """  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.light(
        primary: Color(0xff264330), onPrimary: Colors.white,
        surface: Color(0xfff8f4e8), onSurface: Color(0xff1d2920), outline: Color(0xff758175),
      ),
      scaffoldBackgroundColor: const Color(0xfff8f4e8),
      dividerColor: const Color(0xffc8cfc0),
      dividerTheme: const DividerThemeData(color: Color(0xffc8cfc0), thickness: 1),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xfff8f4e8), elevation: 0),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      )),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      )),
      textTheme: const TextTheme(bodyMedium: TextStyle(
        color: Color(0xff445449), fontSize: 14, height: 1.5)),
    ),
    child: PopScope(
      canPop: section == 0,
      onPopInvokedWithResult: (popped, _) { if (!popped && section != 0) showSection(0); },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: section == 0 ? null : () => showSection(0)),
          title: Text(section == 0 ? 'BACY / PERSONAL' : 'SETUP / ${section.toString().padLeft(2, '0')}',
            style: const TextStyle(fontSize: 12, letterSpacing: 2, fontFamily: 'monospace')),
        ),
        bottomNavigationBar: section < 3 ? null : SafeArea(
          minimum: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: FilledButton(onPressed: busy ? null : _save,
            child: Text(busy ? 'Saving…' : 'Apply changes')),
        ),
        body: SafeArea(child: ListView(controller: pageScroll,
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 28), children: [
          Text(section == 0 ? 'Make it yours.' : sections[section].$1,
            style: const TextStyle(fontFamily: 'serif', fontSize: 42,
              letterSpacing: -1.5, height: 1.06, color: Color(0xff1d2920))),
          const SizedBox(height: 11),
          _note(section == 0 ? 'Set up what BACY can use on this phone.' : sections[section].$2),
          if (result.isNotEmpty) Semantics(liveRegion: true, child: _note(result)),
          const Divider(height: 1),
          if (section == 0) ...[
            for (var i = 1; i < sections.length; i++) ...[
              _indexRow(i.toString().padLeft(2, '0'), sections[i].$1, sections[i].$2, () => showSection(i)),
              const Divider(height: 1),
            ],
            _indexRow('07', 'Personal instructions', 'Tell BACY how you like to work.',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BacyOwnerInstructionsScreen()))),
            const Divider(height: 1),
            _indexRow('08', 'Setup guides', 'See how to connect another service.',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BacyConnectionsCatalogScreen()))),
          ],
          if (section != 0) const SizedBox(height: 22),
          if (section == 1)
""" + code[b:]
    code = code.replace("      _panel('Phone files & music',[","      if (section == 2) _panel('Phone files & music',[")
    code = code.replace("      ],\n      if (section == 1) ...[\n      _note('Keys are encrypted on this phone, not uploaded to cloud memory.'),\n      _panel('Google Gemini',[","      if (section == 3) _panel('Google Gemini',[")
    code = code.replace("      _panel('ElevenLabs',[","      if (section == 4) _panel('ElevenLabs',[")
    code = code.replace("      _panel('LiveKit connection',[","      if (section == 5) _panel('LiveKit connection',[")
    code = code.replace("      ],\n      if (section == 2) ...[\n      _panel('MCP tools · Gmail, Calendar and more',[","      if (section == 6) _panel('MCP tools · Gmail, Calendar and more',[")
    end = code.rindex("      ],\n")
    code = code[:end] + """        ])),
      ),
    ),
  );
}
"""
    code = code.replace("style:TextStyle(color:Colors.white)", "style:TextStyle(fontWeight: FontWeight.w600)")
    code = code.replace("0xff101d30", "0xfff8f4e8").replace("0xffb9cbe0", "0xff445449").replace("0xff3c5675", "0xffc8cfc0")
    code = code.replace("Manage Android notification access", "Open Android permissions")
    code = code.replace("View WhatsApp messages and reply", "Open WhatsApp notification inbox")
    code = code.replace("Choose accessible folder", "Allow a folder").replace("Remove folder access", "Revoke access")
    code = code.replace("Test Gemini key", "Check connection").replace("Test & load voices", "Find available voices")
    code = code.replace("Use default LiveKit endpoint", "Restore the default endpoint")
    code = code.replace("New phone pairing code (optional)", "Phone pairing code")
    code = code.replace("Grant folder access once. Android remembers that folder so BACY can search it again without asking you to select each file.", "Allow a folder once. BACY can search it again when you ask, without a new picker for each file.")
    settings.write_text(code)
    home = lib / "screens/welcome_screen.dart"
    code = home.read_text()
    at = code.index("  @override\n  Widget build(BuildContext context) => Material(")
    layout = code[at:].replace("color: const Color(0xff101d30)", "color: const Color(0xfff8f4e8)")
    layout = layout.replace("Text('BACY / 10', style: Theme.of(context).textTheme.titleLarge)", """const Text('BACY / PERSONAL', style: TextStyle(
                fontFamily: 'monospace', fontSize: 12, letterSpacing: 1.9))""")
    layout = layout.replace("            const SizedBox(height: 14),\n            ClipRRect(", """            const SizedBox(height: 13),
            const Text('Talk with BACY.', style: TextStyle(
              fontFamily: 'serif', fontSize: 40, height: 1.06, letterSpacing: -1.4)),
            const SizedBox(height: 8),
            const Text('Your voice assistant', style: TextStyle(color: Color(0xff445449))),
            const SizedBox(height: 19),
            ClipRRect(""")
    layout = layout.replace("BorderRadius.circular(22)", "BorderRadius.circular(5)")
    layout = layout.replace("color: const Color(0xff0a1524)", "color: const Color(0xff25342b)")
    layout = layout.replace("            Text('Talk to BACY', style: Theme.of(context).textTheme.headlineMedium),\n            const SizedBox(height: 6),", """            const Text('VOICE STATUS', style: TextStyle(
              fontFamily: 'monospace', fontSize: 11, letterSpacing: 1.6)),
            const SizedBox(height: 7),""")
    layout = layout.replace("    color: const Color(0xfff8f4e8),", """    color: const Color(0xfff8f4e8),
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Color(0xff1d2920)),
      child: IconTheme(
        data: const IconThemeData(color: Color(0xff264330)),""")
    layout = layout.replace("    child: SafeArea", "        child: SafeArea")
    layout = layout.replace("    )),\n  );", "    )),\n      ),\n    ),\n  );")
    layout = layout.replace("                onPressed: _activate, icon:", "                style: FilledButton.styleFrom(backgroundColor: const Color(0xff264330), foregroundColor: Colors.white, textStyle: const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w600)),\n                onPressed: _activate, icon:")
    layout = layout.replace("                onPressed: _openVoice, icon:", "                style: FilledButton.styleFrom(backgroundColor: const Color(0xff264330), foregroundColor: Colors.white, textStyle: const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w600)),\n                onPressed: _openVoice, icon:")
    home.write_text(code[:at] + layout)

    app = lib / "app.dart"
    code = app.read_text()
    code = code.replace("    bottomNavigationBar: NavigationBar(", """    bottomNavigationBar: Theme(
      data: ThemeData(colorScheme: const ColorScheme.light(
        primary: Color(0xff264330), secondaryContainer: Color(0xffdbe5d3),
        surface: Color(0xfff8f4e8), onSurface: Color(0xff1d2920))),
      child: NavigationBar(
      backgroundColor: const Color(0xfff8f4e8),""")
    code = code.replace("    ),\n  );\n}", "      ),\n    ),\n  );\n}")
    app.write_text(code)

    # Keep everyday controls on the call screen and move setup behind the gear.
    app = lib / "app.dart"
    code = app.read_text()
    code = code[:code.index("\nclass _BacyWorkspace")]
    code = code.replace("import 'screens/bacy10_memory_screen.dart';\n", "")
    code = code.replace("import 'screens/bacy10_provider_settings_screen.dart';\n", "")
    code = code.replace("home: _BacyWorkspace(voice: Builder(", "home: Builder(")
    code = code.replace("            )),\n          ),\n        ),\n      );", "            ),\n          ),\n        ),\n      );")
    colors = {"101d30":"101112","1a2b44":"171819","bfeaff":"d8ddff","80c9ed":"a5b5ff",
              "102737":"171c34","eef7ff":"f4f4f5","8299b4":"73747a"}
    for old, new in colors.items():
        code = code.replace(f"0xff{old}", f"0xff{new}")
    app.write_text(code)

    home = lib / "screens/welcome_screen.dart"
    code = home.read_text().replace("import '../widgets/bacy_live_portrait.dart';",
      "import '../widgets/bacy_live_portrait.dart';\nimport 'bacy10_provider_settings_screen.dart';")
    at = code.index("  @override\n  Widget build(BuildContext context) => Material(")
    home.write_text(code[:at] + """  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xff101112),
    child: SafeArea(
      child: Consumer2<app.AppCtrl, sdk.Session>(
        builder: (ctx, controller, session, _) {
          final connecting = loading || controller.isSessionStarting;
          final error = controller.connectionError ??
            (status == 'Restore your secure voice connection after reinstalling.' ? null : status);
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(21, 6, 10, 8),
              child: Row(children: [
                const Text('BACY 10', style: TextStyle(color: Colors.white, fontSize: 18,
                  fontWeight: FontWeight.w600)),
                const Spacer(),
                IconButton(
                  tooltip: 'Settings',
                  icon: const Icon(Icons.settings_outlined, color: Color(0xffe2e2e5)),
                  onPressed: () => Navigator.of(ctx).push(MaterialPageRoute(
                    builder: (_) => BacyProviderSettingsScreen(
                      onHandsFree: _handsFreePermissions,
                      onDefaultAssistant: _requestAssistantRole,
                    ),
                  )),
                ),
              ]),
            ),
            const Expanded(child: ColoredBox(
              color: Color(0xff101112),
              child: SizedBox.expand(child: BacyLivePortrait()),
            )),
            if (error != null && error.isNotEmpty && !connecting)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 9, 20, 0),
                child: Text(error, maxLines: 2, overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center, style: const TextStyle(color: Color(0xffc0c1c6))),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 17),
              child: SizedBox(width: double.infinity, child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 52),
                  backgroundColor: const Color(0xffe4e8ec), foregroundColor: const Color(0xff171a1c),
                  textStyle: const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w600),
                ),
                onPressed: connecting ? null : (authorised ? _openVoice : _activate),
                icon: connecting ? const SizedBox.square(
                  dimension: 17, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.mic_none_rounded, size: 21),
                label: Text(connecting ? 'Connecting…' :
                  authorised ? 'Talk' : 'Set up voice'),
              )),
            ),
          ]);
        },
      ),
    ),
  );
}
""")

    settings = lib / "screens/bacy10_provider_settings_screen.dart"
    code = settings.read_text()
    code = code.replace("import 'bacy10_connections_catalog_screen.dart';",
      "import 'bacy10_connections_catalog_screen.dart';\nimport 'bacy10_memory_screen.dart';")
    code = code.replace("  const BacyProviderSettingsScreen({super.key});", """  const BacyProviderSettingsScreen({super.key, this.onHandsFree, this.onDefaultAssistant});
  final VoidCallback? onHandsFree;
  final VoidCallback? onDefaultAssistant;""")
    code = code.replace("  int section = 0;", "  int section = 0;\n  bool advanced = false;")
    begin = code.index("  Widget _indexRow(")
    end = code.index("  @override\n  Widget build", begin)
    code = code[:begin] + """  Widget _indexRow(String label, VoidCallback open) =>
    ListTile(contentPadding: EdgeInsets.zero, title: Text(label), onTap: open,
      trailing: const Icon(Icons.chevron_right_rounded, size: 19));

""" + code[end:]
    begin = code.index("          Text(section == 0 ? 'Make it yours.'")
    end = code.index("          if (section != 0) const SizedBox", begin)
    code = code[:begin] + """          if (section != 0) _note(sections[section].$2),
          if (result.isNotEmpty) Semantics(liveRegion: true, child: _note(result)),
          if (section == 0) ...[
            _indexRow('Voice', () => showSection(5)),
            _indexRow('Files', () => showSection(2)),
            _indexRow('Memory', () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => const BacyMemoryScreen()))),
            const Divider(height: 16),
            _indexRow('Android app permissions', () async {
              try {
                await const MethodChannel('bacy10/phone').invokeMethod<String>(
                  'deviceAction', {'action': 'app_permissions'});
              } catch (_) {
                if (mounted) setState(() => result = 'Could not open Android app settings.');
              }
            }),
            _indexRow('Check phone controls', () async {
              try {
                final answer = await const MethodChannel('bacy10/phone').invokeMethod<String>(
                  'deviceAction', {'action': 'list_apps'});
                if (mounted) setState(() => result =
                  answer != null && answer.startsWith('Installed apps:')
                  ? 'Local Android controls respond. Voice actions also need a connected BACY agent.'
                  : 'Android did not return launchable apps. Check device access.');
              } catch (_) {
                if (mounted) setState(() => result = 'Android control connection failed.');
              }
            }),
            _indexRow('Notification access', () => showSection(1)),
            if (widget.onHandsFree != null) _indexRow('Hands-free', () {
              final open = widget.onHandsFree!;
              Navigator.pop(context);
              open();
            }),
            if (widget.onDefaultAssistant != null) _indexRow('Default Android assistant', () {
              final open = widget.onDefaultAssistant!;
              Navigator.pop(context);
              open();
            }),
            ListTile(contentPadding: EdgeInsets.zero, title: const Text('Advanced'),
              trailing: Icon(advanced ? Icons.expand_less_rounded : Icons.expand_more_rounded),
              onTap: () => setState(() => advanced = !advanced)),
            if (advanced) ...[
              for (final i in [3, 4, 6])
                _indexRow(sections[i].$1, () => showSection(i)),
              _indexRow('Personal instructions', () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => const BacyOwnerInstructionsScreen()))),
              _indexRow('Setup guides', () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => const BacyConnectionsCatalogScreen()))),
            ],
          ],
""" + code[end:]
    code = code.replace("title: Text(section == 0 ? 'BACY / PERSONAL' : 'SETUP / ${section.toString().padLeft(2, '0')}',\n            style: const TextStyle(fontSize: 12, letterSpacing: 2, fontFamily: 'monospace')),",
      "title: Text(section == 0 ? 'Settings' : sections[section].$1),")
    code = code.replace("ColorScheme.light(", "ColorScheme.dark(")
    colors = {"f8f4e8":"101112", "264330":"bbc6ff", "1d2920":"f4f4f5", "758175":"73747a",
              "c8cfc0":"292a2d", "445449":"c0c1c6"}
    for old, new in colors.items():
        code = code.replace(f"0xff{old}", f"0xff{new}")
    code = code.replace("primary: Color(0xffbbc6ff), onPrimary: Colors.white",
                        "primary: Color(0xffe4e8ec), onPrimary: Color(0xff171a1c)")
    settings.write_text(code)
    for rel in ("screens/agent_screen.dart", "screens/bacy10_memory_screen.dart",
                "screens/bacy10_owner_instructions_screen.dart", "screens/bacy10_connections_catalog_screen.dart"):
        path = lib / rel
        code = path.read_text()
        for old, new in {"0b1729":"090a0b", "101d30":"101112", "1a2b44":"171819",
                         "80c9ed":"a5b5ff", "bfeaff":"d8ddff", "b9cbe0":"c0c1c6"}.items():
            code = re.sub(f"0xff{old}", f"0xff{new}", code, flags=re.I)
        path.write_text(code)

    # Android calls are audio-only for the owner; the avatar still receives video.
    controls = lib / "widgets/control_bar.dart"
    controls.write_text("""import 'package:flutter/material.dart';
import 'package:livekit_components/livekit_components.dart' as components;
import 'package:provider/provider.dart';
import '../controllers/app_ctrl.dart' show AppCtrl, AgentScreenState;

class ControlBar extends StatelessWidget {
  const ControlBar({super.key});

  ButtonStyle _style(Color bg, Color fg) => FilledButton.styleFrom(
    backgroundColor: bg,
    foregroundColor: fg,
    minimumSize: const Size(48, 50),
    padding: const EdgeInsets.symmetric(horizontal: 5),
    textStyle: const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w600),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );

  @override
  Widget build(BuildContext context) => Row(children: [
    Expanded(child: components.MediaDeviceContextBuilder(
      builder: (context, roomCtx, device) => FilledButton(
        style: _style(device.microphoneOpened ? const Color(0xff26292d) : const Color(0xffe4e8ec),
          device.microphoneOpened ? const Color(0xfff4f4f5) : const Color(0xff171a1c)),
        onPressed: () {
          if (device.microphoneOpened) {
            device.disableMicrophone();
          } else {
            device.enableMicrophone();
          }
        },
        child: Text(device.microphoneOpened ? 'Mute' : 'Unmute'),
      ),
    )),
    const SizedBox(width: 8),
    Expanded(child: Selector<AppCtrl, AgentScreenState>(
      selector: (_, app) => app.agentScreenState,
      builder: (context, state, _) => FilledButton(
        style: _style(const Color(0xff26292d), const Color(0xfff4f4f5)),
        onPressed: () => context.read<AppCtrl>().toggleAgentScreenMode(),
        child: Text(state == AgentScreenState.transcription ? 'Avatar' : 'Text'),
      ),
    )),
    const SizedBox(width: 8),
    Expanded(child: FilledButton(
      style: _style(const Color(0xff402829), const Color(0xfff8dedb)),
      onPressed: () => context.read<AppCtrl>().disconnect(),
      child: const Text('End call'),
    )),
  ]);
}
""")
    agent = lib / "screens/agent_screen.dart"
    code = agent.read_text()
    code = code.replace("import '../widgets/camera_toggle_button.dart';\n", "")
    code = code.replace("            isCameraVisible: appCtrl.isUserCameEnabled,\n", "")
    code = code.replace("            isScreenshareVisible: appCtrl.isScreenshareEnabled,\n", "")
    a = code.index("        buildCameraView:")
    b = code.index("        transcriptionsBuilder:", a)
    code = code[:a] + """        buildCameraView: (_) => const SizedBox.shrink(),
        buildScreenShareView: (_) => const SizedBox.shrink(),
""" + code[b:]
    agent.write_text(code)
