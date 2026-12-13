"""Public business discovery and session capability inventory."""
import asyncio
import json
import re
from urllib.parse import urlsplit
from pathlib import Path
from public_research import public_terms, research, get, SearchUnavailable

DIRECTORIES=("facebook.com","instagram.com","tiktok.com","linkedin.com","x.com","yelp.com",
             "tripadvisor.co.za","tripadvisor.com","google.com","maps.google.com","wa.me",
             "brabys.com","snupit.co.za","yellowpages.co.za","cylex.net","cybo.com",
             "africabizinfo.com","zaubee.com","foursquare.com","yellosa.co.za",
             "openstreetmap.org","wikipedia.org","business.site","hellopeter.com",
             "youtube.com","businesslist.co.za","linktr.ee","whatsapp.com","hotfrog.co.za",
             "worldplaces.me","mapcarta.com","worldorgs.com","showaround.com","restaurantguru.com",
             "zomato.com","tripadvisor.co.uk","foursquare.co.za","sa-venues.com","wanderlog.com")

def site_kind(url):
    try:
        u=urlsplit(url)
        host=u.hostname or ""
        if u.scheme not in ("http","https") or not host or host.endswith(".onion") or u.username:
            return "unknown"
        if any(host==suffix or host.endswith("."+suffix) for suffix in DIRECTORIES):
            return "directory or social"
        return "possible site"
    except ValueError:
        return "unknown"


def listings(category, area):
    # One bounded public place search. No contacts, private addresses or bulk export.
    topic=public_terms(category+" in "+area)
    data=json.loads(get("https://nominatim.openstreetmap.org/search",{
        "q":topic,"format":"jsonv2","limit":10,"extratags":1,"namedetails":1,
    }))
    rows=[]
    for row in data:
        if row.get("category") not in ("amenity","shop","craft","office","tourism","leisure","healthcare"):
            continue
        name=(row.get("namedetails") or {}).get("name") or row.get("name")
        if not name or any(p["name"]==name for p in rows):
            continue
        if row.get("osm_type") not in ("node","way","relation") or not str(row.get("osm_id","")).isdigit():
            continue
        tags=row.get("extratags") or {}
        url=tags.get("website") or tags.get("contact:website") or ""
        if site_kind(url)=="possible site":
            continue
        rows.append({"name":name[:120],"area":area,"evidence":"No standalone website listed in this record",
                     "listing":"https://www.openstreetmap.org/"+row["osm_type"]+"/"+str(row["osm_id"])})
    return rows[:5]


async def business(category,area,name):
    area=public_terms(area)
    if name.strip():
        query=public_terms(name+" "+area+" official website")
        try:
            evidence=await asyncio.to_thread(research,query,"web")
        except SearchUnavailable:
            return {"status":"Unknown. Search failed. No conclusion about website ownership."}
        for result in evidence["results"]:
            result["link_type"]=site_kind(result["url"])
        evidence["status"]="Verify name and area on candidate pages. Search snippets alone do not establish ownership or absence."
        return evidence
    category=public_terms(category)
    try:
        candidates=await asyncio.to_thread(listings,category,area)
    except (OSError,ValueError,KeyError,TypeError,AttributeError):
        candidates=[]
    if candidates:
        return {"candidates":candidates,"source":"© OpenStreetMap contributors",
                "next":"Check each by name plus area with this tool before reporting."}
    data=await asyncio.to_thread(research,category+" in "+area,"web")
    data["status"]="Use these to identify local businesses. No website checks yet. Verify each by name."
    return data


def inventory(context,section,term,page):
    db=json.loads(Path(__file__).with_name("bacy_catalog.json").read_text())
    current={}
    agent=getattr(getattr(context,"session",None),"current_agent",None)
    for tool in getattr(agent,"tools",[]) or []:
        info=getattr(tool,"info",None)
        name=getattr(tool,"name",None) or getattr(info,"name",None)
        if isinstance(name,str):
            current[name]=db["functions"].get(name,"Session tool. Consult the current tool schema.")
    funcs=current or db["functions"]
    rows=[]
    if section in ("all","functions"):
        rows.extend({"function":name,"purpose":description} for name,description in sorted(funcs.items()))
    if section in ("all","phone"):
        rows.extend(db["phone"])
    terms=term.casefold().replace("_"," ").split()
    found=[r for r in rows if all(t in " ".join(r.values()).casefold().replace("_"," ") for t in terms)]
    start=max(page-1,0)*18
    return {"source":"live tool names" if current else "build inventory, check availability",
            "functions":len(funcs),"phone_controls":len(db["phone"]),"matched":len(found),
            "items":found[start:start+18],"next_page":page+1 if start+18<len(found) else None}
