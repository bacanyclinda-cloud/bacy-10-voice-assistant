"""Only choose catalogue keys that passed the speech check. Language stays English."""
from pathlib import Path
import json
import re

VOICES={r['model']+':'+r['id']:r for r in json.loads(Path(__file__).with_name("verified.json").read_text())}

def words(text):
    return " ".join(re.findall(r"[a-z0-9]+",text.lower()))

def contains(text,term):
    return bool(term) and " "+term+" " in " "+text+" "

REGIONS={words(r['accent']):r['accent'] for r in VOICES.values() if r['accent']!='Unspecified'}
REGIONS.update({'uk':'British','england':'British','britain':'British','british english':'British',
    'usa':'American','us english':'American','australia':'Australian','india':'Indian','scotland':'Scottish',
    'nigeria':'Nigerian','south africa':'South African','canada':'Canadian','ireland':'Irish',
    'african american english':'African American','aave':'African American','nz':'New Zealand','aussie':'Australian',
    'germany':'German','france':'French'})
REGIONS.pop('british english',None)
PROVIDERS={words(r['provider']):r['provider'] for r in VOICES.values()}
PROVIDERS.update({'fish':'Fish Audio','gemini':'Google','assembly ai':'AssemblyAI','x ai':'xAI','deep gram':'Deepgram','in world':'Inworld'})
LEGACY={'original':'voice1','one':'voice1','voice1':'voice1','voice 1':'voice1','first':'voice1',
        'puck':'voice2','second':'voice2','two':'voice2','voice2':'voice2','voice 2':'voice2',
        'florence':'voice3','third':'voice3','three':'voice3','voice3':'voice3','voice 3':'voice3','elevenlabs':'voice3'}

def pick(request,current,previous):
    if request in VOICES:return [request]
    q=words(request)
    if q in LEGACY:return [LEGACY[q]]
    if any(contains(q,v) for v in ['original','restore','reset','default voice']):return ['voice1']
    if q in ('another','another voice','try another voice','next','next voice','different voice','try another','change voice'):
        pool=previous or list(VOICES)
        if len(pool)<2:pool=list(VOICES)
        return rotate(pool,current)
    region=next((REGIONS[k] for k in sorted(REGIONS,key=len,reverse=True) if contains(q,k)),None)
    provider=next((PROVIDERS[k] for k in sorted(PROVIDERS,key=len,reverse=True) if contains(q,k)),None)
    gender=next((v for k,v in [('female','Female'),('woman','Female'),('lady','Female'),('male','Male'),('man','Male'),('masculine','Male'),('feminine','Female')] if contains(q,k)),None)
    deep=bool(re.search(r'\b(deep|deeper|deepest|low pitched|bass|baritone)\b',q))
    older=bool(re.search(r'\b(old|older|elderly|mature|senior)\b',q))
    if 'accent' in q and not region:return []
    pool=[]
    exact=[]
    for key,r in VOICES.items():
        if provider and r['provider']!=provider or gender and r['gender']!=gender or region and r['accent']!=region:continue
        d=r['note'].lower()
        if deep and not re.search(r'\b(deep|low pitched|bass|baritone|deeply resonant|low register)\b',d):continue
        if older and not re.search(r'\b(old|older|elderly|senior|mature|elder)\b',d):continue
        if contains(q,words(r['name'])):exact.append(key)
        if any((region,gender,provider,deep,older)) or q in ('all','all voices','all available voices'):pool.append(key)
    return rotate(exact or pool,current)

def rotate(pool,key):
    if key not in pool:return list(pool)
    i=pool.index(key)+1
    return pool[i:]+pool[:i]

# Catalogue ordinals are independent of the legacy voice1/2/3 commands.
# Keep verified.json in published order when extending it; append new IDs.
NUMBERED=tuple(VOICES)
VOICE_NUMBERS={key:n for n,key in enumerate(NUMBERED,1)}
SMALL=dict(zip('zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen'.split(),range(20)))
TENS=dict(zip('twenty thirty forty fifty sixty seventy eighty ninety'.split(),range(20,100,10)))
NUM_WORDS=set(SMALL)|set(TENS)|{'hundred','and'}
def spoken_number(q):
    if re.fullmatch(r'[0-9]{1,6}',q):return int(q)
    parts=q.split()
    value=0
    if len(parts)>=2 and parts[0] in SMALL and 1<=SMALL[parts[0]]<=9 and parts[1]=='hundred':
        value=SMALL[parts[0]]*100
        parts=parts[2:]
        if parts[:1]==['and']:parts=parts[1:]
        if not parts:return value
    if len(parts)==1 and parts[0] in SMALL:return value+SMALL[parts[0]]
    if len(parts)==1 and parts[0] in TENS:return value+TENS[parts[0]]
    if len(parts)==2 and parts[0] in TENS and 1<=SMALL.get(parts[1],0)<=9:
        return value+TENS[parts[0]]+SMALL[parts[1]]
    return None

def numbered_request(request):
    q=words(request)
    m=re.search(r'\b(?:voice number|voice no|catalogue voice|catalog voice|voice slot)\s*(.*)$',q)
    if not m:
        m=re.search(r'\bvoice\s*#\s*([0-9]+)\s*(?:please)?\s*$',request,re.I)
    if not m:return False,None
    number=spoken_number(re.sub(r' (?:please|now)$','',m.group(1).strip()))
    return True, NUMBERED[number-1] if number is not None and 1<=number<=len(NUMBERED) else None

def recommended(request,current,previous):
    q=words(request)
    candidates=[k for k in pick(request,current,previous) if k in VOICES]
    if not candidates:
        constrained=any(contains(q,k) for k in (*REGIONS,*PROVIDERS,'accent','male','female','man','woman','older','deep','deeper','deepest','elderly','mature','senior','baritone','low pitched'))
        if constrained:return []
        candidates=list(NUMBERED)
    themes={
        'narration':('narrat','story','warm','clear','expressive','smooth'),
        'story':('story','narrat','warm','expressive'),
        'podcast':('conversational','natural','friendly','clear'),
        'professional':('professional','clear','balanced','confident'),
        'calm':('calm','steady','gentle','soft','warm'),
        'energetic':('energetic','expressive','lively','bright'),
    }
    preferences=tuple(k for intent,keys in themes.items() if contains(q,intent) for k in keys)
    qualities=('natural','clear','expressive','conversational','balanced')
    def rank(key):
        row=VOICES[key]
        note=row['note'].lower()
        return (-sum(term in note for term in preferences),-sum(term in note for term in qualities),row['price'],VOICE_NUMBERS[key])
    return sorted(candidates,key=rank)

def voice_label(key):
    row=VOICES[key]
    accent=", "+row['accent'] if row['accent']!='Unspecified' else ''
    return f"voice number {VOICE_NUMBERS[key]}, {row['name']}{accent}"
