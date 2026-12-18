import asyncio,json
from types import SimpleNamespace as Obj
from pathlib import Path
import speech_output as mod
from selection import VOICES,pick

def test_voice_catalogue():
    assert len(VOICES)==len(json.loads(Path(mod.__file__).with_name('verified.json').read_text()))
    assert len({v['provider'] for v in VOICES.values()})==10
    for region in 'British|American|African American|Indian|German|French|Australian|Scottish|Irish|South African|Canadian|Nigerian'.split('|'):
        pool=pick('Speak English with a '+region+' accent.','voice1',[])
        assert pool and all(VOICES[k]['accent']==region for k in pool)
    deeper=pick('Give me a deeper voice.','voice1',[])
    assert deeper
    older=pick('Switch to an older male voice.','voice1',[])
    assert older and all(VOICES[k]['gender']=='Male' for k in older)
    assert pick('Restore your original voice.',older[0],older)==['voice1']
    assert pick('Try another voice.',older[0],older)[0]==older[1]
    assert not pick('unlisted accent','voice1',[])
    assert not pick('unknown/model:unknown','voice1',[])
    assert pick('Play all available British voices.','voice1',[])==[k for k,v in VOICES.items() if v['accent']=='British']

def test_voice_lifecycle(monkeypatch):
    async def run():
        updates=[]
        async def phone(action,key,message):updates.append((action,key))
        first=next(iter(VOICES))
        session=Obj(context=['original text'])
        out=mod.Output(None,session,'phone','voice1')
        out.phone=phone
        async def unavailable(*a):raise RuntimeError
        monkeypatch.setattr(mod,'sample',unavailable)
        assert 'unavailable' in await out.choose(first)
        assert out.key=='voice1'
        async def success(*a):return True
        monkeypatch.setattr(mod,'sample',success)
        await out.command('Switch to a British accent from the catalogue.')
        assert VOICES[out.key]['accent']=='British'
        key=out.key
        assert updates[-1]==('active',key)
        restored=mod.Output(None,session,'phone',key)
        assert restored.key==key
        await out.command('Try another voice.')
        assert out.key!=key and VOICES[out.key]['accent']=='British'
        await out.command('Restore original voice')
        assert out.key=='voice1'
        assert session.context==['original text']
        assert out.session is session
        assert mod.Output(None,session,'phone','removed').key=='voice1'
    asyncio.run(run())

def test_voice_fallback(monkeypatch):
    async def run():
        keys=list(VOICES)
        out=mod.Output(None,None,'phone',keys[0])
        events=[]
        async def phone(action,key,message):events.append((action,key))
        out.phone=phone
        async def speech():
            yield 'Keep exactly this.'
        async def audio():
            yield 'native frame'
        def unavailable(key):raise RuntimeError('quota')
        monkeypatch.setattr(mod,'engine_for',unavailable)
        settings=object()
        track=out.route_audio(audio(),settings)
        assert [d async for d in out.transcript(speech(),settings)]==['Keep exactly this.']
        assert [d async for d in track]==['native frame']
        await asyncio.sleep(0)
        assert out.key=='voice1' and events==[('active','voice1')]
        out.key=keys[1]
        await out._fallback(keys[0])
        assert out.key==keys[1]
        assert not out.pending
    asyncio.run(run())


def test_accent_selection_tries_matching_backup_only(monkeypatch):
    async def run():
        events,attempts=[],[]
        out=mod.Output(None,None,'phone','voice1')
        async def phone(action,key,message):events.append((action,key))
        out.phone=phone
        pool=pick('Speak English with a German accent.','voice1',[])
        async def sample(key,text):
            attempts.append(key)
            if key==pool[0]:raise RuntimeError('inference unavailable')
            return True
        monkeypatch.setattr(mod,'sample',sample)
        await out.command('Switch to a German accent from the catalogue.')
        assert attempts==pool[:2]
        assert events==[('active',pool[1])]
        assert out.key==pool[1]
        assert all(VOICES[k]['accent']=='German' for k in attempts)
        attempts.clear()
        await out.choose(pool[0])
        assert attempts==pool[:1]
        assert out.key==pool[1]
        assert events[-1]==('notice',pool[1])
    asyncio.run(run())


def test_numbered_voice_commands_and_recommendations(monkeypatch):
    from selection import NUMBERED, VOICE_NUMBERS, numbered_request, recommended, spoken_number
    assert len(NUMBERED)==len(VOICES)
    assert numbered_request('switch to voice number three please')==(True,NUMBERED[2])
    assert numbered_request('voice number eight hundred and thirty three')==(True,NUMBERED[832])
    assert numbered_request('switch to voice #3')==(True,NUMBERED[2])
    assert numbered_request('voice number zero')==(True,None)
    assert numbered_request('voice number nine hundred and ninety nine')==(True,None)
    assert spoken_number('one hundred and sixty seven')==167
    assert pick('voice 3','voice1',[])==['voice3']
    assert all(VOICES[k]['accent']=='British' for k in recommended('best British voice for narration','voice1',[]))
    assert not recommended('best Martian accent','voice1',[])
    async def run():
        out=mod.Output(None,None,'phone','voice1')
        calls=[]
        async def sample(key,text):
            calls.append(key)
            return True
        async def remote(*args):return None
        monkeypatch.setattr(mod,'sample',sample)
        out.phone=remote
        listing=await out.command('list German voices')
        assert 'German' in listing and 'voice number' in listing
        assert calls==[]
        page=await out.command('list voices page two')
        assert 'voice number 6,' in page and 'voice number 10,' in page
        await out.command('switch to voice number three')
        assert out.key==NUMBERED[2] and VOICE_NUMBERS[out.key]==3
        await out.command('best British voice for narration')
        assert VOICES[out.key]['accent']=='British'
        assert len(calls)==2
        await out.command('switch to voice number zero')
        assert len(calls)==2
    asyncio.run(run())

def test_original_accent_has_no_inference_or_reconnect(monkeypatch):
    async def run():
        calls=[]
        original=Obj(context=['Keep the same memory'])
        out=mod.Output(None,original,'phone','voice1')
        async def phone(action,key,message): calls.append((action,key,message))
        async def paid(*args): raise AssertionError('Unexpected paid synthesis')
        monkeypatch.setattr(mod,'sample',paid)
        out.phone=phone
        for line,accent in (('Switch to an Indian accent.', 'Indian'),
                            ('Change accent to German.', 'German'),
                            ('Use a Black American accent.', 'African American'),
                            ('Reset accent', 'default')):
            reply=await out.command(line)
            assert out.key=='voice1' and out.native_accent==accent
            assert accent in reply and 'pronunciation' in reply
        assert all(action=='notice' and key=='voice1' for action,key,_ in calls)
        out.key=next(iter(VOICES))
        await out.command('Speak English with a Scottish accent.')
        assert calls[-2][:2]==('active','voice1')
        assert out.key=='voice1' and out.native_accent=='Scottish'
        assert out.session is original and original.context==['Keep the same memory']
        track=object()
        assert out.route_audio(track,object()) is track
        assert mod.native_request('what is a german accent') is None
        assert mod.native_request('give me a french accent catalogue voice') is None
    asyncio.run(run())

def test_delivery_dynamics_and_provider_limits():
    from array import array
    signal=array('h',[1000,-1000]*300)
    calm=mod.gain_pcm(signal,1.0,mod.DELIVERY_GAIN['quiet'],10)
    loud=mod.gain_pcm(signal,1.0,mod.DELIVERY_GAIN['emphatic'],10)
    assert calm[0]==loud[0]==1000 and calm[-1]==-460 and loud[-1]==-1300
    assert max(mod.gain_pcm([32767]*300,1.0,1.3,10)[10:])<32767
    assert mod.delivery_options('cartesia/sonic-3','bright')['emotion']=='excited'
    assert mod.delivery_options('deepgram/aura-2','quiet')=={}
    out=mod.Output(None,None,'phone','voice1')
    out.set_delivery('quiet')
    assert out.next_delivery=='quiet'
    assert 'Unknown' in out.set_delivery('bad')
    async def blank():
        if False:yield None
    stream=out.route_audio(blank(),object())
    assert out.next_delivery=='neutral'
    asyncio.run(stream.aclose())

def test_original_accent_is_pinned_without_replacing_base_prompt(monkeypatch):
    async def run():
        updates=[]
        class TestAgent:
            instructions='Base prompt including acting, memory and safety.'
            async def update_instructions(self,value):
                updates.append(value)
                self.instructions=value
        session=Obj(current_agent=TestAgent(),context=['original memory'])
        out=mod.Output(None,session,'phone','voice1')
        async def phone(*args):return None
        async def paid(*args):raise AssertionError('Do not use paid synthesis')
        out.phone=phone
        monkeypatch.setattr(mod,'sample',paid)
        await out.command('German')
        assert out.accent_pinned and out.native_accent=='German'
        assert updates[0].startswith('Base prompt including acting, memory and safety.')
        assert 'German English pronunciation' in updates[0]
        assert 'Ask which accent' in await out.command('French or German accent, I am not sure')
        assert 'Ask which accent' in await out.command('I am not sure about French English or German English')
        assert 'not a voice' in await out.command('Act as a French detective')
        assert len(updates)==1 and out.native_accent=='German' and out.key=='voice1'
        await out.command('Play a grumpy chef over a ruined cake')
        assert len(updates)==1 and out.native_accent=='German'
        await out.command('German accent')
        assert len(updates)==1
        await out.command('Reset accent')
        assert len(updates)==2 and 'default British' in updates[-1]
        assert updates[-1].count('Selected pronunciation for this call')==1
        assert 'German English pronunciation' not in updates[-1]
        assert session.context==['original memory']
        assert mod.accent_choices('south african or african american accent')==['South African','African American']
    asyncio.run(run())

def test_german_mode_is_actual_language_and_keeps_original(monkeypatch):
    async def run():
        updates=[]
        notices=[]
        class Agent:
            instructions='English by default, safety rules remain.'
            async def update_instructions(self,value): updates.append(value)
        s=Obj(current_agent=Agent(),context=['remember this'])
        out=mod.Output(None,s,'phone','voice1')
        async def phone(*args): notices.append(args)
        async def paid(*args):raise AssertionError('German must not use the catalogue')
        out.phone=phone
        monkeypatch.setattr(mod,'sample',paid)
        await out.command('German accent')
        assert out.language_mode=='english' and out.native_accent=='German'
        msg=await out.command('German street mode')
        assert 'Sprich' in msg and out.language_mode=='german_street' and out.key=='voice1'
        assert 'Speak actual German' in updates[-1] and 'safety rules remain' in updates[-1]
        assert 'Deutsch-Modus' in await out.command('Indian accent')
        assert out.native_accent=='German'
        assert 'English-only' in await out.command('switch to voice number three')
        assert 'Katalogstimmen' in await out.command('preview a British voice')
        assert out.key=='voice1' and s.context==['remember this']
        await out.command('Zurück zu Englisch')
        assert out.language_mode=='english' and out.native_accent=='German'
        assert 'German English pronunciation' in updates[-1] and 'Speak actual German' not in updates[-1]
        assert all(e[0]=='notice' for e in notices)
    asyncio.run(run())
