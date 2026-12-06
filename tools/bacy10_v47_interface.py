"""Native Flutter refinement. No generated humanoid, fake data or life-task dashboard."""
from pathlib import Path
import ast
import re

def once(s, old, new):
    if s.count(old) != 1:
        raise RuntimeError(f"V4.7 interface anchor: {old[:80]} ({s.count(old)})")
    return s.replace(old,new,1)

def apply(root: Path):
    mobile=root/"mobile/lib"
    orb=mobile/"widgets/bacy_live_orb.dart"
    s=orb.read_text(encoding="utf-8")
    # Preserve real voice levels and connection state. Remove decorative
    # saturated colours from the existing native painter, not its animation.
    colors={
        "61E4F4":"D1D8DC","2498E8":"7D8E97","A2A2FF":"A6A39A","D8A4F3":"C2B294",
        "4BB8FF":"B7C3CA","9A65ED":"8D969B","DE8F75":"BBAA89",
        "72DAF5":"C5CFD4","BEA3EE":"C2BBA8","8EE3B7":"B8C5BC",
        "7FDCF1":"D2D8DB","BDCFDA":"D2D6D8","203A57":"343B40",
        "090D1D":"171A1C","080912":"101214","15233D":"34383B",
    }
    # Also desaturate unknown highly saturated blue/purple painter literals.
    def material_color(m):
        hexval=m.group(1)
        if hexval.upper() in colors:
            return "0xFF"+colors[hexval.upper()]
        r,g,b=[int(hexval[i:i+2],16) for i in (0,2,4)]
        if b>r+25 and max(r,g,b)-min(r,g,b)>30:
            light=round(.2126*r+.7152*g+.0722*b)
            return "0xFF"+f"{min(255,light):02X}{min(255,light+4):02X}{min(255,light+7):02X}"
        return m.group(0)
    s=re.sub(r"0xFF([0-9a-fA-F]{6})",material_color,s)
    orb.write_text(s,encoding="utf-8")

    memory=mobile/"screens/bacy10_memory_screen.dart"
    s=memory.read_text(encoding="utf-8")
    s=once(s,"  Map<String, String> facts = {};", """  Map<String, String> facts = {};
  String filter = '';
  Iterable<MapEntry<String,String>> get visibleFacts => facts.entries.where((entry) =>
      entry.key.toLowerCase().contains(filter.toLowerCase()) ||
      entry.value.toLowerCase().contains(filter.toLowerCase()));""")
    s=once(s,"          for (final entry in facts.entries)",'''          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF181A1C),
              border: Border.all(color: const Color(0xFF383C3E)),
              borderRadius: BorderRadius.circular(12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('\${facts.length}', style: const TextStyle(
                fontSize: 36, fontWeight: FontWeight.w500, color: Colors.white)),
              const Text('Saved personal facts', style: TextStyle(color: Color(0xFFB8BFC3))),
              const SizedBox(height: 12),
              Text('\${visibleFacts.length} matching records',
                style: const TextStyle(color: Color(0xFFB8BFC3))),
              const SizedBox(height: 8),
              if (facts.isNotEmpty) LinearProgressIndicator(
                value: visibleFacts.length / facts.length,
                color: const Color(0xFFB8AA90),
                backgroundColor: const Color(0xFF333638)),
            ])),
          const SizedBox(height: 16),
          TextField(
            onChanged: (value) => setState(() => filter = value),
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'Search saved memory',
              border: OutlineInputBorder())),
          const SizedBox(height: 16),
          if (visibleFacts.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No matching saved facts.', style: TextStyle(color: Color(0xFFB8BFC3)))),
          for (final entry in visibleFacts)'''.replace(r"\$","$"))
    s=s.replace("0xFF070B11","0xFF101214").replace("0xFF14202B","0xFF1B1E20").replace("0xFFA9D7E5","0xFFD4D8DB")
    memory.write_text(s,encoding="utf-8")

    result=mobile/"support/bacy_results.dart"
    s=result.read_text(encoding="utf-8")
    s=once(s,"  final Uint8List? image;",'''  final Uint8List? image;
  final List<Map<String,String>> sources;''')
    s=once(s,"this.outputs = const [], this.image});","this.outputs = const [], this.image, this.sources = const []});")
    s=once(s,"  static void imageResult(Uint8List bytes)",'''  static void research(Map<String,dynamic> data) {
    final raw = data['results'];
    final sources = <Map<String,String>>[];
    if (raw is List) {
      for (final row in raw.take(7)) {
        if (row is! Map) continue;
        final url = (row['url'] ?? '').toString();
        final uri = Uri.tryParse(url);
        if (uri == null || uri.scheme != 'https' || uri.host.isEmpty ||
            uri.userInfo.isNotEmpty) continue;
        sources.add({
          'title': (row['title'] ?? uri.host).toString(),
          'url': url,
          'summary': (row['summary'] ?? '').toString(),
        });
      }
    }
    if (sources.isEmpty) return;
    current.value = BacyResult(kind: 'research',
      title: (data['query'] ?? 'Research results').toString(),
      summary: 'Search results, not independently verified. Open the original source to confirm.',
      sources: sources);
  }
  static void imageResult(Uint8List bytes)''')
    s=once(s,"                if (result.image != null) ...[",'''                for (final source in result.sources)
                  Padding(padding: const EdgeInsets.only(bottom: 18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(source['title'] ?? '', style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16)),
                      const SizedBox(height: 6),
                      Text(source['summary'] ?? '', style: const TextStyle(color: Color(0xFFB8BFC3))),
                      const SizedBox(height: 8),
                      SelectableText(source['url'] ?? '', style: const TextStyle(
                        color: Color(0xFFD2C3A6), fontSize: 12)),
                      TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: source['url'] ?? ''));
                        },
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('Copy source link')),
                      const Divider(color: Color(0xFF383C3E)),
                    ])),
                if (result.image != null) ...[''')
    for old,new in {"0xFC071827":"0xFF151719","0xFF326483":"0xFF383C3E","0xFF1A4269":"0xFF000000","0xFF7FDCF1":"0xFFD2D8DB","0xFF112A3A":"0xFF242729"}.items():
        s=s.replace(old,new)
    result.write_text(s,encoding="utf-8")
    ctrl=mobile/"controllers/app_ctrl.dart"
    s=ctrl.read_text(encoding="utf-8")
    s=once(s,"        if (data['kind'] != 'lesson') return jsonEncode({'ok': false});",'''        if (data['kind'] == 'research') {
          BacyResults.research(data);
          return jsonEncode({'ok': true});
        }
        if (data['kind'] != 'lesson') return jsonEncode({'ok': false});''')
    ctrl.write_text(s,encoding="utf-8")
    tools=root/"agent/src/tools.py"
    s=tools.read_text(encoding="utf-8")
    s=once(s,"            return await asyncio.wait_for(asyncio.to_thread(search_public_web, query),\n                                          timeout=17.0)",'''            result = await asyncio.wait_for(asyncio.to_thread(search_public_web, query),
                                            timeout=17.0)
            # Display actual retrieved search results, never a model-generated
            # list of sources. Rendering failure must not interrupt speech.
            try:
                import json
                from livekit.agents import get_job_context
                room = get_job_context().room
                participants = list(room.remote_participants.values())
                if len(participants) == 1 and result.get("results"):
                    payload = {"kind":"research", "query":result.get("query","Research"),
                               "results":result["results"][:7]}
                    await room.local_participant.perform_rpc(
                        destination_identity=participants[0].identity,
                        method="bacy10.visual",payload=json.dumps(payload),
                        response_timeout=2.0)
            except Exception:
                pass
            return result''')
    ast.parse(s)
    tools.write_text(s,encoding="utf-8")

    (root/"agent/tests/test_v47_interface.py").write_text('''import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
class InterfaceTest(unittest.TestCase):
    def test_data_sources(self):
        mobile=ROOT/"mobile/lib"
        memory=(mobile/"screens/bacy10_memory_screen.dart").read_text()
        self.assertIn("facts.length",memory)
        self.assertIn("visibleFacts",memory)
        self.assertIn("BacyMemory.readAll()",memory)
        results=(mobile/"support/bacy_results.dart").read_text()
        self.assertIn("source['url']",results)
        self.assertIn("independently verified",results)
        tools=(ROOT/"agent/src/tools.py").read_text()
        self.assertIn('result["results"][:7]',tools)
        self.assertIn('method="bacy10.visual"',tools)
''',encoding="utf-8")
