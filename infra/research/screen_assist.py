"""Session-scoped screen tools. Retain timing only, never keep a frame."""
import json
import time


class ScreenVideo:
    def __init__(self):
        self.last_screen=None
        self.sent=None
        self.kind=None

    @staticmethod
    def sharing(session):
        from livekit import rtc
        video=getattr(getattr(session,"input",None),"video",None)
        return getattr(video,"publication_source",None)==rtc.TrackSource.SOURCE_SCREENSHARE

    def __call__(self,frame,session):
        now=time.monotonic()
        sharing=self.sharing(session)
        if sharing:
            self.last_screen=now
        else:
            self.last_screen=None
        # Default camera cadence. Sample shared screens once per second even in pauses.
        interval=1 if sharing or session.user_state=="speaking" else 1/0.3
        if self.sent is not None and self.kind==sharing and now-self.sent<interval:
            return False
        self.sent=now
        self.kind=sharing
        return True

    def fresh(self,session):
        return self.sharing(session) and self.last_screen is not None and time.monotonic()-self.last_screen<3.5


async def targets(phone,mode,number=0,direction="",view=0):
    mode=mode.strip().lower().replace(" numbers","")
    if mode not in {"hide","show","scan","point","tap","scroll","swipe"}:
        return {"error":"Choose show, hide, scan, point, tap, scroll or swipe."}
    data={"action":"device","operation":"target_"+mode}
    if mode in {"point","tap","scroll","swipe"}:
        if not 1<=number<=40 or view<0:
            return {"error":"Choose a currently visible number."}
        data.update(occurrence=number,label=str(view))
    if mode in {"scroll","swipe"}:
        d=direction.strip().lower()
        if d not in {"up","down","left","right"}:
            return {"error":"Which direction?"}
        data["direction"]=d
    result=await phone("bacy10.phone",data)
    msg=str(result.get("message") or "No confirmation.")
    if "not supported on this device" in msg.lower():
        return {"status":"Open BACY Voice 4.4 and enable its Accessibility service for numbered controls."}
    if mode in {"scan","show","point"} and msg.startswith("{"):
        try:
            parsed=json.loads(msg)
            if isinstance(parsed.get("targets"),list) and isinstance(parsed.get("view"),int):
                return parsed
        except (ValueError,AttributeError):
            pass
    return {"status":msg}


async def edit_text(phone,action,words):
    mode=action.lower().strip().replace(" ","_")
    if mode not in {"type","append","replace","clear","backspace","delete_word","start",
                    "end","left","right","select_all","space","newline"}:
        return "Specify an edit."
    if mode in ("type","append","replace"):
        if not words or len(words)>1000:
            return "Dictate 1 to 1000 characters."
    else:
        words=""
    result=await phone("bacy10.phone",dict(action="device",operation="voice_edit",direction=mode,label=words))
    return str(result.get("message") or "Edit unconfirmed.")
