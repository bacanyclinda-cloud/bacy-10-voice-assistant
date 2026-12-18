"""Keep the original realtime session. Change only the rendered speech."""
import asyncio
from contextlib import suppress
import json
import re
import unicodedata
from array import array
from selection import VOICES, NUMBERED, VOICE_NUMBERS, numbered_request, pick, recommended, spoken_number, voice_label, words

ACCENTS = ("African American", "South African", "New Zealand", "Northern Irish",
    "British", "American", "Indian", "German", "French", "Australian", "Scottish",
    "Irish", "Welsh", "Canadian", "Nigerian", "Kenyan", "Jamaican", "Spanish",
    "Italian", "Mexican", "Brazilian", "Japanese", "Chinese", "Korean", "Dutch",
    "Russian", "Portuguese", "Ugandan", "Ghanaian", "Pakistani", "Filipino")
LABELS = {**{a.lower(): a for a in ACCENTS}, "uk": "British", "us": "American",
          "usa": "American", "black american": "African American"}

def native_request(q):
    if q in ('reset accent', 'default accent', 'clear accent', 'go back to your usual accent'):
        return 'default'
    if q in ('original only', 'use original voice only', 'use the original voice only'):
        return 'default'
    if q in LABELS:
        return LABELS[q]
    if 'accent' not in q.split() or re.search(r'\b(catalogue|catalog|library|voice number|what|why|explain|describe|compare)\b', q):
        return None
    for label in sorted(LABELS, key=len, reverse=True):
        escaped = re.escape(label)
        if re.search(rf'\b{escaped}\s+(?:english\s+)?accent\b|\baccent\s+(?:to\s+|into\s+)?(?:an?\s+)?{escaped}\b', q):
            return LABELS[label]
    return None

# Independent of any paid speech engine. Gain is relative to the existing speaker.
DELIVERY_GAIN = {'neutral': 1.0, 'quiet': .46, 'gentle': .74, 'bright': 1.12, 'emphatic': 1.3}
CARTESIA_DELIVERY = {
    'quiet': {'speed': .88}, 'gentle': {'speed': .92, 'emotion': 'calm'},
    'bright': {'speed': 1.06, 'emotion': 'excited'}, 'emphatic': {'speed': 1.04},
}
GOOGLE_DELIVERY = {
    'quiet': 'Speak in a genuinely soft, close whisper, unhurried.',
    'gentle': 'Tender and reassuring; lower, slower and warm.',
    'bright': 'Sound visibly delighted: lift the pitch and energy, with a natural smile.',
    'emphatic': 'Emphasize the important words with conviction and strong rhythmic contrast.',
}

def delivery_options(model, style):
    if model in ('cartesia/sonic-3', 'cartesia/sonic-3.6'):
        return CARTESIA_DELIVERY.get(style, {})
    if model in ('google/gemini-3.8-flash-tts', 'google/gemini-3.8-flash-lite-tts') and style in GOOGLE_DELIVERY:
        return {'style': GOOGLE_DELIVERY[style]}
    if model == 'inworld/inworld-tts-2' and style in ('quiet','gentle','bright','emphatic'):
        return {'speaking_rate': .9 if style in ('quiet','gentle') else 1.06,
                'delivery_mode': 'CREATIVE' if style in ('bright','emphatic') else 'BALANCED'}
    return {}

def gain_pcm(samples, start, target, ramp_samples, channels=1):
    def shape(i, value):
        gain=start+(target-start)*min(1,i//channels/max(1,ramp_samples))
        # Preserve peaks without hard clipping. Negative values remain symmetric.
        scaled=value*gain
        magnitude=abs(scaled)
        if magnitude>29000 and gain>1:
            magnitude=29000+3600*(magnitude-29000)/(magnitude-25400)
        return max(-32768,min(32767,round(magnitude if scaled>=0 else -magnitude)))
    return array('h',(shape(i,s) for i,s in enumerate(samples)))

async def shape_audio(source, style):
    from livekit import rtc
    target=DELIVERY_GAIN[style]
    start=1.0
    remaining=None
    async for frame in source:
        if remaining is None:remaining=round(frame.sample_rate*.035)
        samples=gain_pcm(frame.data,start,target,remaining,frame.num_channels)
        span=frame.samples_per_channel
        start+= (target-start)*min(1,span/max(1,remaining))
        remaining=max(1,remaining-span)
        yield rtc.AudioFrame(data=samples.tobytes(), sample_rate=frame.sample_rate,
                             num_channels=frame.num_channels, samples_per_channel=span)

def language_request(q):
    # Only explicit language commands switch modes. Hearing German or saying
    # "German accent" is not permission to change the language.
    q=re.split(r'\b(?:and then|then|and tell|and say|and act|and continue)\b',q,maxsplit=1)[0].strip()
    if q in ('english mode','switch back to english','back to english','english only','zurück zu englisch',
             'zuruck zu englisch','wieder englisch','sprich englisch'):
        return 'english'
    if re.fullmatch(r'(?:please )?(?:speak|use|talk in|switch to|switch back to) (?:actual )?english(?: please| now)?',q):
        return 'english'
    if q in ('german street mode','german mode','actual german with street slang',
             'german street slang','german gangster language','auf deutsch','sprich deutsch'):
        return 'german_street'
    if 'accent' not in q.split() and re.fullmatch(
            r'(?:please )?(?:speak|use|talk in|switch to) (?:actual |real )?german'
            r'(?: with (?:german )?street slang| street slang| street mode| please| now)?',q):
        return 'german_street'
    return None

def accent_choices(q):
    # Longest labels win, so South African and African American don't double-count.
    pattern=r'\b(?:'+'|'.join(map(re.escape,sorted(LABELS,key=len,reverse=True)))+r')\b'
    return list(dict.fromkeys(LABELS[m.group()] for m in re.finditer(pattern,q)))

def engine_for(key,style='neutral'):
    from livekit.agents import inference, APIConnectOptions
    row=VOICES[key]
    opts=APIConnectOptions(max_retry=0,timeout=5)
    extras=delivery_options(row['model'],style)
    return inference.TTS(model=row['model'],voice=row['id'],language='en',
                         sample_rate=24000,conn_options=opts,disable_system_default_fallback=True,
                         **({'extra_kwargs': extras} if extras else {})),opts

async def sample(key,text):
    engine,opts=engine_for(key)
    try:
        async with asyncio.timeout(10),engine.synthesize(text,conn_options=opts) as chunks:
            audio=[chunk.frame async for chunk in chunks]
        if not any(abs(x)>100 for frame in audio for x in frame.data):
            raise RuntimeError("No audible speech")
        return audio
    finally:
        await engine.aclose()

class Output:
    def __init__(self,room,session,identity,profile):
        self.room,self.session,self.identity=room,session,identity
        self.native=profile if profile in ('voice2','voice3') else 'voice1'
        self.key=profile if profile in VOICES else self.native
        self.pool=[]
        self.pending={}
        self.lock=asyncio.Lock()
        self.preview=None
        self.playing=None
        self.tasks=set()
        self.closed=False
        self.confirmed=None
        self.native_accent='default'
        self.language_mode='english'
        self._accent_prompt_base=None
        self.accent_pinned=False
        self.next_delivery='neutral'

    def register(self):
        @self.room.local_participant.register_rpc_method("bacy10.library")
        async def request(call):
            if not self.identity or call.caller_identity!=self.identity:
                return json.dumps({'ok':False,'message':'Not the connected owner.'})
            try:
                data=json.loads(call.payload)
                action,key=data['action'],data.get('key','')
                if action=='stop':
                    self.stop()
                    message='Previews stopped.'
                elif action=='status':
                    return json.dumps({'ok':True,'voice':self.key,'accent':self.native_accent,
                                       'accent_pinned':self.accent_pinned,'language':self.language_mode})
                elif action=='preview' and key in VOICES:
                    message=self.preview_keys([key])
                elif action=='select' and (key in VOICES or key=='voice1'):
                    message=await self.choose(key)
                else:
                    raise ValueError
                return json.dumps({'ok':True,'message':message})
            except Exception:
                return json.dumps({'ok':False,'message':'Voice request unconfirmed. Check your selection.'})

    async def phone(self,action,key,message):
        response=await self.room.local_participant.perform_rpc(
            destination_identity=self.identity,method='bacy10.voice',
            payload=json.dumps(dict(action=action,voice=key,message=message)),response_timeout=4.0)
        if not json.loads(response).get('ok'):raise RuntimeError('Voice update not confirmed')

    def stop(self):
        if self.preview and not self.preview.done():self.preview.cancel()
        if self.playing and not self.playing.done():
            with suppress(Exception):self.playing.interrupt()

    async def close(self):
        self.closed=True
        self.stop()
        tasks=list(self.tasks)
        if self.preview:tasks.append(self.preview)
        for task in tasks:task.cancel()
        await asyncio.gather(*tasks,return_exceptions=True)
        self.pending.clear()
        self.room.local_participant.unregister_rpc_method("bacy10.library")

    async def choose(self,key,candidates=None):
        async with self.lock:
            self.stop()
            if key==self.key:return 'Already selected.'
            if self.language_mode=='german_street' and key!='voice1':
                return 'The catalogue is English-only. Stay on the original German mode or explicitly switch back to English.'
            if self.native!='voice1' or key in ('voice2','voice3'):
                await self.phone('switch',key,'Switching voice.')
                return 'Phone accepted. This legacy voice change reconnects the call.'
            if key in VOICES:
                # An explicit catalogue selection stays exact. Spoken requests may
                # try other verified voices that match every requested qualifier.
                choices=[key]
                if candidates:
                    choices.extend(k for k in candidates if k!=key and k in VOICES)
                ready=None
                for choice in choices[:3]:
                    if choice==self.key:continue
                    try:
                        await asyncio.wait_for(sample(choice,'Hello.'),2.75 if candidates else 10.5)
                    except Exception:
                        continue
                    ready=choice
                    break
                if ready is None:
                    msg='Voice unavailable or inference allowance reached. Kept your current voice.'
                    with suppress(Exception):await self.phone('notice',self.key,msg)
                    return msg
                key=ready
                row=VOICES[key]
                message=f"Selected {voice_label(key)} by {row['provider']}. Speech uses LiveKit Inference credits."
            elif key=='voice1':message='Original voice restored.'
            else:return 'Unknown voice.'
            await self.phone('active',key,message)
            self.key=key
            self.confirmed=None
            return message

    async def _pin_accent(self,accent):
        agent=getattr(self.session,'current_agent',None)
        update=getattr(agent,'update_instructions',None)
        if update is None:return False
        if self._accent_prompt_base is None:
            self._accent_prompt_base=agent.instructions
        label='default British' if accent=='default' else accent
        if self.language_mode=='german_street':
            directive=(
                '\n\n# Explicit language choice for this call\n'
                'Speak actual German (Deutsch, not English with a German accent). '
                'Use colloquial contemporary German street dialogue: du, natural contractions and occasional '
                'words like Alter, Digga, ey or laber, only where they fit. Keep the original speaker. '
                'Continue in German even on English follow-ups until the owner explicitly asks for English. '
                'Do not translate back or announce the mode. Do not caricature any group. All safeguards remain in force.'
            )
        else:
            directive=(
                '\n\n# Selected pronunciation for this call\n'
                f'Use {label} English pronunciation in the current speaker. This is the active '
                'pronunciation even when a new character, topic, mood or delivery style is requested. '
                'It changes only on a clear accent command. If the next utterance is unclear, ask one '
                'short, specific question and keep this setting. Do not keep announcing it. '
                'This direction changes speech delivery only; all other rules remain in force.'
            )
        try:
            await asyncio.wait_for(update(self._accent_prompt_base+directive),2.5)
        except Exception:
            return False
        return True

    async def original_delivery(self,accent):
        # Use the existing Gemini speaker. Never spin up an Inference engine here.
        if self.language_mode=='german_street':
            return 'Du sprichst noch im Deutsch-Modus. Ein englischer Akzent ändert die Sprache nicht. Sag: Zurück zu Englisch, um wieder Englisch zu sprechen.'
        if self.native!='voice1':
            return await self.choose('voice1')
        async with self.lock:
            self.stop()
            self.pool=[]
            if self.key!='voice1':
                await self.phone('active','voice1','Original voice restored.')
                self.key='voice1'
                self.confirmed=None
            if accent!=self.native_accent or not self.accent_pinned:
                self.accent_pinned=await self._pin_accent(accent)
            self.native_accent=accent
            with suppress(Exception):
                await self.phone('notice','voice1',f'Original voice: {accent} accent requested.')
        return (f'Original Gemini voice active. Use {accent} English pronunciation in your actual audio '
                'starting now and on follow-ups until the owner changes it. Demonstrate the change in '
                'the reply itself. Do not read this direction aloud or merely announce a setting. '
                'Do not claim verified accent fidelity.')

    async def set_language(self,mode):
        if self.native!='voice1':
            # Legacy providers use a different speaker or an English-only synth.
            # Do not spend catalogue credits or silently change them.
            return 'Für Deutsch zuerst die Originalstimme auswählen. Select the original voice first.'
        async with self.lock:
            self.stop()
            self.pool=[]
            if mode=='german_street' and self.key!='voice1':
                await self.phone('active','voice1','Original voice restored.')
                self.key='voice1'
                self.confirmed=None
            changed=mode!=self.language_mode
            self.language_mode=mode
            if changed or not self.accent_pinned:
                self.accent_pinned=await self._pin_accent(self.native_accent)
            with suppress(Exception):
                label='German street dialogue' if mode=='german_street' else 'English'
                await self.phone('notice','voice1',f'Original voice: {label} requested.')
        return ('Sprich ab jetzt wirklich Deutsch mit lockerem Straßenjargon und bleib bei der Originalstimme. '
                'Antworte direkt auf Deutsch, ohne die Einstellung anzukündigen. Deutsch bleibt bis zur ausdrücklichen Rückkehr zu Englisch.'
                if mode=='german_street' else
                'Reply in English again from this line onward, keeping the original voice and the previous English pronunciation setting. Do not announce the setting.')

    async def command(self,request):
        q=words(request)
        language=language_request(words(unicodedata.normalize('NFKD',request).encode('ascii','ignore').decode('ascii')))
        if language:
            return await self.set_language(language)
        if q.startswith(('stop','cancel','end previews')):
            self.stop()
            return 'Previews stopped.'
        preview=q.startswith(('play','preview','sample','listen','hear','audition'))
        listing=q in ('list','catalogue','library','available voices') or q.startswith(('list ','show ','which ','recommend ','give me options','what voices'))
        if listing:
            if ' page ' in f' {q} ':
                page=spoken_number(q.rsplit(' page ',1)[-1]) if ' page ' in q else None
                if page is None or not 1<=page<=(len(NUMBERED)+4)//5:
                    return 'That voice page does not exist. Try "list voices page one".'
                keys=NUMBERED[(page-1)*5:page*5]
            else:
                keys=recommended(request,self.key,self.pool)[:5]
            if not keys:return 'No verified voices match those preferences.'
            return f"{len(VOICES)} verified English voices. " + "; ".join(map(voice_label,keys)) + '. Say "switch to voice number" and the number. Ask for a category or another page for more.'
        if self.language_mode=='german_street' and preview:
            return 'Katalogstimmen sind auf Englisch. Die deutsche Originalstimme bleibt aktiv.'
        is_number,key=numbered_request(request)
        if is_number:
            if key is None:return f'That voice number is not in the catalogue. Choose a number from 1 to {len(NUMBERED)}.'
            if preview:return self.preview_keys([key])
            self.pool=[]
            return await self.choose(key)
        rank=any(word in q.split() for word in ('best','highest','recommend','recommended','top'))
        if not preview and not rank and not re.search(r'\b(catalogue|catalog|library)\b',q):
            choices=accent_choices(q)
            if len(choices)>1:
                return 'Ask which accent the owner wants. Accent unchanged: '+self.native_accent+'.'
            if 'accent' not in q.split() and q.startswith(('act as ','act like ','roleplay ','pretend ','play a ','play an ')):
                return 'This is a character cue, not a voice or accent command. Keep the current voice and accent.'
            accent=native_request(q)
            if accent:
                return await self.original_delivery(accent)
            if 'accent' in q.split():
                return 'Ask which accent the owner wants in one short question. Accent unchanged: '+self.native_accent+'.'
        pool=recommended(request,self.key,self.pool) if rank else pick(request,self.key,self.pool)
        if not pool:return 'No verified match. Ask for a different voice or accent.'
        if preview:
            choices=[key for key in pool if key in VOICES]
            if not choices:return 'For the original voices, select the voice to hear the next reply.'
            return self.preview_keys(choices if 'all' in q.split() else choices[:1])
        self.pool=pool if pool[0] in VOICES else []
        return await self.choose(pool[0], candidates=pool if len(pool)>1 else None)

    def preview_keys(self,keys):
        self.stop()
        self.preview=asyncio.create_task(self._playlist(keys))
        return f'Previewing {len(keys)} voice(s) using inference credits. Say stop previews to finish.'

    async def _playlist(self,keys):
        async def audio(frames):
            for frame in frames:yield frame
        try:
            for i,key in enumerate(keys):
                row=VOICES[key]
                frames=await sample(key,"Hello, I'm "+row['name']+". Good to hear from you.")
                if self.closed:return
                await self.phone('notice',self.key,f"{i+1}/{len(keys)} · {row['name']} · {row['provider']}")
                handle=self.session.say('',audio=audio(frames),add_to_chat_ctx=False,allow_interruptions=True)
                self.playing=handle
                await handle
                if handle.interrupted:return
                await asyncio.sleep(.3)
        except Exception:
            with suppress(Exception):
                await self.phone('notice',self.key,'Preview unavailable or allowance reached. Voice unchanged.')

    # LiveKit 1.9.5 invokes the realtime audio node then the transcription node
    # for each message before it starts reading either iterator. Pair by settings.
    def set_delivery(self, style):
        style=style.strip().lower()
        if style not in DELIVERY_GAIN:
            return 'Unknown delivery. Use neutral, quiet, gentle, bright or emphatic.'
        self.next_delivery=style
        return f'Delivery set to {style} for your next audible reply. Perform it, do not describe it.'

    def route_audio(self,source,settings):
        style=self.next_delivery
        self.next_delivery='neutral'
        stream=source
        if self.key in VOICES:
            queue=asyncio.Queue()
            self.pending[id(settings)]=queue
            stream=self._render(self.key,source,queue,style)
        return shape_audio(stream,style) if style!='neutral' else stream

    def transcript(self,text,settings):
        queue=self.pending.pop(id(settings),None)
        if queue is None:return text
        async def copy():
            try:
                async for delta in text:
                    queue.put_nowait(str(delta))
                    yield delta
            finally:queue.put_nowait(None)
        return copy()

    async def _confirmed(self,key):
        if not self.closed and key==self.key:
            with suppress(Exception):
                await self.phone("notice",key,"Speaking with "+VOICES[key]["name"]+" · "+VOICES[key]["provider"])

    async def _fallback(self,key):
        async with self.lock:
            if self.closed or self.key!=key:return
            self.key=self.native
            with suppress(Exception):
                await self.phone('active',self.native,'Inference unavailable or out of credit. Original voice restored.')

    async def _render(self,key,source,queue,style='neutral'):
        # The native track is the exact same answer and stays available until
        # replacement speech is audible. Never re-run a model turn or a tool.
        engine=None
        native=asyncio.Queue()
        elapsed=0
        async def drain():
            try:
                async for frame in source:await native.put(frame)
            finally:native.put_nowait(None)
        async def feed(stream):
            while True:
                part=await queue.get()
                if part is None:break
                if part:stream.push_text(part)
            stream.end_input()
        pump=asyncio.create_task(drain())
        sender=None
        try:
            engine,opts=engine_for(key,style) if style!='neutral' else engine_for(key)
            async with engine.stream(conn_options=opts) as stream:
                sender=asyncio.create_task(feed(stream))
                first=True
                while True:
                    try:
                        event=await asyncio.wait_for(anext(stream),7 if first else 10)
                    except StopAsyncIteration:
                        if first:raise RuntimeError('No output')
                        break
                    frame=event.frame
                    if first and not any(abs(v)>70 for v in frame.data):continue
                    if first and self.key==key and self.confirmed!=key:
                        self.confirmed=key
                        notice=asyncio.create_task(self._confirmed(key))
                        self.tasks.add(notice)
                        notice.add_done_callback(self.tasks.discard)
                    first=False
                    elapsed+=frame.samples_per_channel/frame.sample_rate
                    yield frame
                await sender
        except Exception:
            task=asyncio.create_task(self._fallback(key))
            self.tasks.add(task)
            task.add_done_callback(self.tasks.discard)
            # On a partial stream resume at a comparable time, never repeat
            # the whole spoken answer. The exact transcript stays on screen.
            skip=elapsed
            while True:
                frame=await native.get()
                if frame is None:break
                if skip>0:
                    skip-=frame.samples_per_channel/frame.sample_rate
                    continue
                yield frame
        finally:
            for t in (pump,sender):
                if t:t.cancel()
            await asyncio.gather(*[t for t in (pump,sender) if t],return_exceptions=True)
            if engine:await engine.aclose()
