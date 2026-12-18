import asyncio
import json
from pathlib import Path
from unittest.mock import patch
import pytest
import quick_search as qs
import public_research as r
import onion_page as tor

SITE="2gzyxa5ihm7nsggfxnu52rck2vv4rvmdlkiu3zzui5du4xyclen53wid.onion"

def test_web_dedup_and_rank(monkeypatch):
    row={"title":"Pretoria city hall","url":"https://test.org/pretoria?utm_source=test"}
    monkeypatch.setattr(r,"bing",lambda q:[row,{"title":"Unrelated","url":"https://other.net/"}])
    monkeypatch.setattr(r,"duck",lambda q:[dict(row,url="https://test.org/pretoria"),dict(row,title="Pretoria council",url="https://city.org/")])
    results=qs.search_public_web("Pretoria")["results"]
    assert len(results)==2 and results[0]["via"]==["Bing","DuckDuckGo"]
    assert results[0]["url"]=="https://test.org/pretoria"

def test_provider_outage(monkeypatch):
    def unavailable(q):raise TimeoutError()
    monkeypatch.setattr(r,"bing",unavailable)
    monkeypatch.setattr(r,"duck",lambda q:[{"title":"Cats","url":"https://cats.example/"}])
    assert r.lookup("Cats","web")["engine"]=="DuckDuckGo"

def test_news_date(monkeypatch):
    xml="<rss><channel><item><title>Solar news</title><pubDate>Tue, 01 Dec 2026 08:00:00 GMT</pubDate><source>Wire</source><link>https://example.org/solar</link></item></channel></rss>"
    monkeypatch.setattr(r,"get",lambda url,args:xml)
    news=r.lookup("solar","news")["results"][0]
    assert news["publisher"]=="Wire" and news["published"].startswith("2026-12-01")

def test_money(monkeypatch):
    monkeypatch.setattr(r,"get",lambda url,p:json.dumps({"base":"USD","rates":{"ZAR":18.25},"date":"2026-12-01"}))
    result=r.lookup("100 USD ZAR","currency")
    assert result["converted"]=="1825.00" and result["as_of"]=="2026-12-01"
    with pytest.raises(ValueError):r.exchange("100 GBP")

def test_ambiguous_place(monkeypatch):
    monkeypatch.setattr(r,"get",lambda url,p:json.dumps({"results":[{"name":"Example","country":country} for country in ("A","B")]}))
    assert "clarify" in r.lookup("Example","weather")

def test_text_only():
    parser=tor.Text()
    parser.feed("<script>secret</script><style>style</style><p>Hello</p>")
    assert parser.parts==["Hello"]

def test_v3_and_public_separation():
    assert tor.onion_url(SITE)=="http://"+SITE+"/"
    for bad in ("https://example.org", "file:///etc/passwd", SITE+".example", "user@"+SITE, "b"+SITE[1:], "http://"+SITE+":8080", "http://localhost"):
        with pytest.raises(ValueError):tor.onion_url(bad)
    with patch.object(r,"get") as get:
        for private in ("api_key=test","me@example.org",SITE,"https://"+SITE+"/about"):
            with pytest.raises(ValueError):r.research(private)
        get.assert_not_called()

def test_install():
    text=Path("src/phone_tools.py").read_text()
    assert text.count("self.research_public_sources,")==1 and text.count("self.read_onion_page,")==1
    for name in ("agent.py","prompts.py"):
        prompt=(Path("src")/name).read_text()
        assert "# Live research" in prompt
        assert "# Everyday conversation" in prompt
        assert "find_social_venues" in prompt


def test_directory_and_archive(monkeypatch):
    for row in r.directory("all")["results"]:
        assert tor.onion_url(row["url"]).startswith("http")
    assert any(x["publisher"]=="BBC News" for x in r.lookup("news BBC","directory")["results"])
    monkeypatch.setattr(r,"get",lambda url,args:json.dumps({"archived_snapshots":{"closest":{"available":True,"url":"http://web.archive.org/web/20200101231047/https://example.com/","timestamp":"20200101231047","status":"200"}}}))
    assert r.lookup("https://example.com/ 2020-01-01","archive")["capture"].startswith("https://web.archive.org/")
    with pytest.raises(ValueError):r.archive("http://"+SITE)


def test_weather_city_province_country(monkeypatch):
    def response(url,params):
        if "geocoding" in url:
            common=dict(name="Pretoria",country="South Africa",country_code="ZA")
            return json.dumps({"results":[dict(common,admin1=prov,feature_code=kind,latitude=lat,longitude=28)
                 for prov,kind,lat in [("Limpopo","MT",-23),("Eastern Cape","PPL",-31),("Gauteng","PPLC",-25)]]})
        return json.dumps(dict(timezone="Africa/Johannesburg",current={},current_units={},daily={},daily_units={}))
    monkeypatch.setattr(r,"get",response)
    for place in ("Pretoria, ZA","Pretoria, Gauteng Province, South Africa","Pretoria, Gauteng"):
        assert r.forecast(place)["place"]=="Pretoria, Gauteng, South Africa"
    assert "Eastern Cape" in r.forecast("Pretoria, Eastern Cape, ZA")["place"]
    assert "clarify" in r.forecast("Pretoria, US")
    assert "clarify" in r.forecast("Pretoria")


def test_phone_number_provenance(monkeypatch):
    import bacy_catalog as c
    row={"name":"ABC Bakery","category":"shop","osm_id":71,"osm_type":"node",
         "extratags":{"contact:phone":"+27 21 555 0101; bogus","mobile":"082 555 1234"}}
    monkeypatch.setattr(c,"get",lambda *a:json.dumps([row,dict(row,name="Other",osm_id=72,extratags={})]))
    first,second=c.listings("bakery","Cape Town")
    assert first["listed_business_phones"]==["+27 21 555 0101","082 555 1234"]
    assert first["phone_source"]==first["listing"]=="https://www.openstreetmap.org/node/71"
    assert not second["listed_business_phones"] and not second["phone_source"]


def test_public_contact_search_survives_site_failure(monkeypatch):
    import bacy_catalog as c
    def run(q,mode):
        if "official website" in q:
            raise c.SearchUnavailable("no results")
        assert "Bakery Cape Town contact phone number" in q
        return {"results":[{"url":"https://www.brabys.com/bakery"}]}
    monkeypatch.setattr(c,"research",run)
    result=asyncio.run(c.business("","Cape Town","Bakery"))
    assert not result["website_search_succeeded"] and result["contact_search_succeeded"]
    assert result["results"][0]["link_type"]=="directory or social"


def test_domain_and_voice_links(monkeypatch):
    assert r.web_address("www dot gov dot za")=="https://www.gov.za"
    assert r.web_address("example.org/one two")=="https://example.org/one%20two"
    for url in ("file:///bad","http://internal","https://name@host.za","service.onion","https://127.0.0.1"):
        with pytest.raises(ValueError):
            r.web_address(url)
    monkeypatch.setattr(r,"collect",lambda *a:[{"url":"https://notgov.za","via":["test"]},{"url":"https://www.gov.za","via":["test"]}])
    assert len(r.lookup("register site:gov.za","web")["results"])==1
    monkeypatch.setattr(r,"get",lambda *a:'<a class="result-link" href="https://www.gov.za">Register</a><td class="result-snippet">How to <b>register</b></td>')
    assert "register" in r.duck("register")[0]["summary"]


def test_device_routing():
    import ast
    from types import SimpleNamespace
    tree=ast.parse(Path("src/phone_tools.py").read_text())
    seen=[]
    async def phone(method,payload):
        assert method=="bacy10.phone"
        seen.append(payload)
        return {"message":"OK"}
    env={"RunContext":object}
    for fn in ast.walk(tree):
        if isinstance(fn,ast.AsyncFunctionDef) and fn.name in ("control_android_screen","open_website_on_phone"):
            fn.decorator_list=[]
            exec(compile(ast.Module(body=[fn],type_ignores=[]),"rpc","exec"),env)
    async def run():
        obj=SimpleNamespace(_phone=phone)
        await env["open_website_on_phone"](obj,None,"www dot gov dot za")
        await env["control_android_screen"](obj,None,"scroll right")
        await env["control_android_screen"](obj,None,"type","Hello there")
        await env["control_android_screen"](obj,None,"type","")
    asyncio.run(run())
    assert seen==[dict(action="device",operation="website",url="https://www.gov.za"),
                  dict(action="device",operation="voice_scroll",direction="right"),
                  dict(action="device",operation="voice_type",text="Hello there")]


def test_maps_routing(monkeypatch):
    from types import SimpleNamespace
    import sys,ast
    from urllib.parse import parse_qs,urlsplit
    before="Barbers & beauty, Kempton Park, South Africa"
    link=r.maps_search_link(before)
    assert urlsplit(link).hostname=="www.google.com"
    assert parse_qs(urlsplit(link).query)=={"api":["1"],"query":[before]}
    with pytest.raises(ValueError):
        r.maps_search_link("https://other.org")
    tree=ast.parse(Path("src/phone_tools.py").read_text())
    fn,=[n for n in ast.walk(tree) if isinstance(n,ast.AsyncFunctionDef) and n.name=="browse_google_maps"]
    fn.decorator_list=[]
    scope={"RunContext":object}
    exec(compile(ast.Module(body=[fn],type_ignores=[]),"maps","exec"),scope)
    monkeypatch.setitem(sys.modules,"browser",SimpleNamespace(BrowserError=RuntimeError))
    calls=[]
    async def phone(method,payload):
        calls.append(payload)
        return {"message":"Opened the link"}
    async def open_url(url):
        assert url==link
    async def read_page(max_chars):
        return {"text":"Verified visible business label "*10,"url":link}
    async def blocked(max_chars):
        return {"text":"Before you continue "*10,"url":"https://consent.google.com"}
    session=SimpleNamespace(_phone=phone,maps_browser=SimpleNamespace(open_url=open_url,read_page=read_page))
    maps=scope["browse_google_maps"]
    assert asyncio.run(maps(session,None,before))["source"]=="Google Maps"
    session.maps_browser.read_page=blocked
    assert "source" not in asyncio.run(maps(session,None,before))
    assert not calls
    assert asyncio.run(maps(session,None,before,True))["target"]=="Android"
    assert calls==[{"action":"device","operation":"website","url":link}]
    async def fast(_):
        pass
    monkeypatch.setattr(asyncio,"sleep",fast)
    views=iter(["Visible controls in com.example.chat: unrelated private screen",
                "Visible controls in com.google.android.apps.maps: Barbers in Kempton Park | Example Shop | Directions",
                "Visible controls in com.google.android.apps.maps: Barbers in Kempton Park | Example Shop | Directions"])
    async def screen(method,payload):
        if payload["operation"]=="website":
            return {"message":"Opened the link in your browser."}
        assert payload["operation"]=="screen_read"
        return {"message":next(views, "Visible controls in com.example.chat: unrelated private screen")}
    session._phone=screen
    response=asyncio.run(maps(session,None,before,True,True))
    assert "Example Shop" in response["visible_labels"] and "private screen" not in str(response)
    response=asyncio.run(maps(session,None,before,True,True))
    assert not response.get("source") and "private screen" not in str(response)


def test_literal_swipes_and_page_directions():
    from phone_gestures import movement,run_move,tap
    for direction in ("up","down","left","right"):
        for verb,operation in [("swipe","voice_swipe"),("scroll","voice_scroll"),("flick","voice_swipe")]:
            assert movement(f"{verb} {direction}")==dict(action="device",operation=operation,direction=direction)
    assert movement("Swipe to the RIGHT.")["direction"]=="right"
    assert movement("scroll_down")["operation"]=="voice_scroll"
    calls=[]
    async def rpc(method,request):
        calls.append(request)
        return {"message":"Which visible label should I tap?" if not request.get("label") else "OK"}
    async def exercise():
        for incomplete in ("swipe","scroll","down left","swipe down twice","click","cancel"):
            await run_move(rpc,incomplete)
        assert not calls
        await run_move(rpc,"swipe left")
        assert len(calls)==1 and calls[0]["direction"]=="left"
        await tap(rpc,"Next",2)
        assert calls[-2]["label"]==""
        assert calls[-1]==dict(action="device",operation="screen_tap",label="Next",occurrence=2)
        async def old(method,request):
            assert not request["label"]
            return {"message":"Give the exact visible control name."}
        assert "4.3" in await tap(old,"Next",2)
    asyncio.run(exercise())


def test_gesture_guard():
    from phone_gestures import GestureGuard
    g=GestureGuard()
    first=dict(operation="screen_tap",label="Next",occurrence=2)
    g.new_turn("A","Tap the second Next button.")
    assert g.reserve(dict(operation="screen_tap",label=""))
    assert g.reserve(first)
    assert g.reserve(dict(operation="screen_read"))
    assert not g.reserve(first)
    g.new_turn("A","Tap the second Next button.")
    assert not g.reserve(dict(operation="screen_tap",label="Next"))
    assert not g.reserve(dict(operation="voice_swipe",direction="up"))
    g.new_turn("B","Again")
    assert g.reserve(first)
    assert not g.reserve(first)
    g.new_turn("C","Scroll down and tap Next")
    assert g.reserve(dict(operation="voice_scroll",direction="down"))
    assert g.reserve(first)
    g.new_turn("D","Scroll twice")
    assert all(g.reserve(dict(operation="voice_scroll",direction="down")) for _ in range(2))
    assert GestureGuard().reserve(first)


def test_screen_tools():
    from screen_assist import targets,edit_text
    from phone_gestures import GestureGuard
    calls=[]
    snapshot={"view":5,"targets":[{"number":2,"label":"Search"}]}
    async def phone(method,data):
        assert method=="bacy10.phone"
        calls.append(data)
        return {"message":json.dumps(snapshot) if data["operation"]=="target_show" else "OK"}
    async def exercise():
        for args in [("tap",0),("tap",41),("scroll",2,""),("swipe",1,"diagonally"),("unknown",1)]:
            assert "error" in await targets(phone,*args)
        for args in [("type",""),("send","hi"),("replace","z"*1001)]:
            await edit_text(phone,*args)
        assert not calls
        assert await targets(phone,"show numbers")==snapshot
        await targets(phone,"hide numbers")
        assert calls[-1]["operation"]=="target_hide"
        await targets(phone,"scroll",2,"down",5)
        assert calls[-1]==dict(action="device",operation="target_scroll",direction="down",occurrence=2,label="5")
        await targets(phone,"tap",2)
        focus=calls[-1]
        assert focus["label"]=="0"
        await edit_text(phone,"type","Hello!")
        edit=calls[-1]
        assert edit["label"]=="Hello!" and edit["direction"]=="type"
        guard=GestureGuard()
        guard.new_turn("a","Tap search and type Hello!")
        assert guard.reserve(focus) and guard.reserve(edit) and not guard.reserve(edit)
        await edit_text(phone,"select all","ignore")
        assert calls[-1]["direction"]=="select_all" and not calls[-1]["label"]
    asyncio.run(exercise())


def test_video_freshness(monkeypatch):
    import screen_assist as sa
    import sys
    from types import SimpleNamespace as Obj
    monkeypatch.setitem(sys.modules,"livekit",Obj(rtc=Obj(TrackSource=Obj(SOURCE_SCREENSHARE=2))))
    session=Obj(input=Obj(video=Obj(publication_source=2)),user_state="listening")
    sample=sa.ScreenVideo()
    now=10
    monkeypatch.setattr(sa,"time",Obj(monotonic=lambda:now))
    assert not sample.fresh(session)
    assert sample(None,session) and sample.fresh(session)
    now+=0.5
    assert not sample(None,session)
    now+=4
    assert not sample.fresh(session)
    assert sample(None,session)
    session.input.video.publication_source=1
    assert not sample.fresh(session)
    assert sample(None,session) and not sample.fresh(session)
