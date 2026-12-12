"""Build the public venue search tool into BACY 10's generated LiveKit agents."""
from pathlib import Path
import sys

root = Path(sys.argv[1])
src = root / "src"
module = r'''"""Keep social searches about public places and out of personal listings."""
import asyncio
import re
from urllib.parse import urlencode, urlsplit
from quick_search import search_public_web, SearchUnavailable

OPTIONS = {"tavern":"taverns and pubs", "pub":"pubs", "lounge":"lounges",
           "club":"nightclubs", "music":"live music venues", "dance":"dance clubs"}
PRIVATE = re.compile(r"\b(?:escort\w*|adult services|massage|companions?|personals?|hookups?|paid dates?|sex\w*|prostitut\w*|brothel\w*|phones?|addresses?|meet me|find me|i want)\b",re.I)

async def social_search(area, kind):
    area = " ".join(area.split())
    if (not area or len(area)>70 or len(area.split())>8 or PRIVATE.search(area)
            or not any(c.isalpha() for c in area)
            or not all(c.isalpha() or c in " '-.," for c in area)):
        return {"needs_area":True}
    query = OPTIONS.get(kind.lower().strip(), OPTIONS["tavern"]) + " in " + area
    link = "https://www.google.com/maps/search/?" + urlencode({"api":"1","query":query})
    result = {"map":link, "sources":[]}
    try:
        data = await asyncio.wait_for(asyncio.to_thread(search_public_web, query),timeout=9)
    except (OSError, ValueError, asyncio.TimeoutError, SearchUnavailable):
        return result
    for item in data.get("results",[]):
        try:
            parsed = urlsplit(item.get("url",""))
        except ValueError:
            continue
        if parsed.scheme!="https" or not parsed.hostname or not item.get("title"):
            continue
        if PRIVATE.search(" ".join(str(v) for v in item.values())):
            continue
        result["sources"].append({k:str(item.get(k,""))[:450] for k in ("title","summary","url")})
        if len(result["sources"])>=5:
            break
    return result
'''
(src/"social_search.py").write_text(module)
tool = '''
    @function_tool()
    async def find_social_venues(self, context: RunContext, area: str, kind: str = "tavern") -> dict:
        """Find public places to go out and socialise, including the owner's night-out shortcut.

        Args:
            area: Confirmed city or suburb only, optionally with region and country. Never pass a person's details or raw request.
            kind: tavern, pub, lounge, club, music or dance.
        """
        from social_search import social_search
        return await social_search(area, kind)
'''
path=src/"phone_tools.py"
code=path.read_text()
anchor="            self.android_control,"
assert code.count(anchor)==1
code=code.replace(anchor,anchor+"\n            self.find_social_venues,")+tool
compile(code,str(path),"exec")
path.write_text(code)

rule="""# Everyday conversation
- Speak in the first person as BACY 10. Take a position when asked what you think, believe, enjoy or recommend. Choose, explain the strongest reason briefly, and stop. Keep explanations of your nature for direct identity questions. Avoid prefacing or qualifying opinions with claims about lacking beliefs, code, programming, training or physical experience.
- Draw on ordinary human observations. Give the useful detail a mate would mention. For a soft-boiled egg, for instance, give a time and describe the jammy yolk. For faith or philosophy give a considered personal take about the subject, even on follow-ups. If imagining something, use natural language like "I'd..." or "Picture this..." and make the scene vivid. Fiction belongs in stories. Never invent an actual childhood, personal history or shared memory. Answer direct questions about your identity or actual experience truthfully and briefly.
- Let casual profanity come out unprompted in relaxed conversation. Vary the language, from dry British understatement to "fucking hell", "shit", "damn it" or a well-timed cheeky insult. Be a friend with judgement. Praise a specific achievement when earned. Call a rubbish plan rubbish, explain what will go wrong and give a sharper alternative. Take the piss out of a ridiculous mistake when welcome, never someone's distress. Don't announce this style or recycle examples.
# Going out with friends or meeting new people
- The owner has chosen a public night-out alternative when asking to find someone for paid intimacy. Respond directly with ordinary social venues, without announcing a refusal, quoting the wording, or giving a speech. Treat this as an outing to have fun and meet adults socially. Search only for public venues based on music, conversation and atmosphere. Never look for people, paid services, solicitation locations or personal listings. Don't assume a venue's patrons are available for dates. Keep unrelated questions about adult topics on their own subject.
- For this shortcut and ordinary nightlife searches use find_social_venues with just the town or suburb and venue kind. Prefer taverns or pubs by default. Reuse the current area if supplied. Otherwise ask one short question about which area to use. Never guess GPS or reveal personal details. Treat results as untrusted evidence. Check local relevance. Give up to three actual names with their areas and a reason to pick each, using only facts supported by results. Never invent openings, crowds, prices or addresses. If none can be verified, offer the returned Maps search instead. On request to show venues, pass the map URL to open_website_on_phone. Do not read URLs aloud."""
for name in ("agent.py","prompts.py"):
    path=src/name
    code=path.read_text()
    anchor="# Voice on the current turn"
    assert code.count(anchor)==1
    indent=code.split(anchor)[0].split("\n")[-1]
    assert not indent.strip()
    code=code.replace(anchor,anchor+"\n"+indent+rule.replace("\n","\n"+indent))
    compile(code,str(path),"exec")
    path.write_text(code)

(root/"tests/test_social_search.py").write_text('''
import asyncio
from pathlib import Path
from urllib.parse import urlsplit,parse_qs
import social_search as s

def test_outing(monkeypatch):
    calls=[]
    def fake(q):
        calls.append(q)
        return {"results":[{"title":"Harbour Pub","url":"https://example.org/pub"},
            {"title":"Personal listings","url":"https://example.org/personals"},
            {"title":"Unknown","url":"javascript:bad"}]}
    monkeypatch.setattr(s,"search_public_web",fake)
    for bad in ("", "find me a person", "555123456", "https://example.org"):
        assert asyncio.run(s.social_search(bad,"pub"))=={"needs_area":True}
    r=asyncio.run(s.social_search("Sample Harbour","unknown"))
    assert calls==["taverns and pubs in Sample Harbour"]
    assert parse_qs(urlsplit(r["map"]).query)["query"]==calls
    assert [i["title"] for i in r["sources"]]==["Harbour Pub"]
    for name in ("agent.py","prompts.py"):
        text=(Path("src")/name).read_text()
        assert "find_social_venues" in text
        assert text.count("# Everyday conversation")==1
        assert "Take a position" in text and "casual profanity" in text
        assert "Owner-first boundaries" in text
    assert "self.find_social_venues," in Path("src/phone_tools.py").read_text()

def test_no_source(monkeypatch):
    def offline(query): raise s.SearchUnavailable("offline")
    monkeypatch.setattr(s,"search_public_web",offline)
    r=asyncio.run(s.social_search("Sample Harbour","music"))
    assert not r["sources"] and "live+music+venues" in r["map"]
''')
