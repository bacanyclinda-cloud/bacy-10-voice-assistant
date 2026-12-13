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
