"""Parse one requested Android movement. Do not guess or reverse its direction."""
import re


def movement(command):
    words=" ".join(re.sub(r"[_-]+"," ",command.casefold()).split()).strip(" .!?")
    match=re.fullmatch(r"(?:(scroll|swipe|flick|slide|drag) )?(?:(?:to |towards? )(?:the )?)?(up|down|left|right)(?:wards?)?",words)
    if not match:
        return None
    verb,direction=match.groups()
    return {"action":"device","operation":"voice_scroll" if verb in (None,"scroll") else "voice_swipe",
            "direction":direction}


async def run_move(phone,command):
    request=movement(command)
    if request is None:
        return "Which direction, up, down, left or right? No movement sent."
    response=await phone("bacy10.phone",request)
    message=str(response.get("message") or "No phone confirmation.")
    if "not supported on this device" in message.lower() or "unsupported phone action" in message.lower():
        return "Open BACY Voice 4.3 and enable its Accessibility service for this gesture."
    return message


async def tap(phone,label,occurrence=0):
    label=label.strip()
    num=re.fullmatch(r"(?:number +|#)?([1-9][0-9]?)",label.lower())
    if num and label.lower().startswith(("number ","#")):
        from screen_assist import targets
        return (await targets(phone,"tap",int(num[1]))).get("status","Check the current view.")
    if not label or not 0<=occurrence<=99:
        return "Which visible control should I tap?"
    payload={"action":"device","operation":"screen_tap","label":label}
    if occurrence:
        # 4.2 silently ignores occurrence. An empty label cannot tap in either
        # version. Check its validation response before requesting a specific row.
        probe=await phone("bacy10.phone",dict(payload,label=""))
        if "Which visible label" not in str(probe.get("message","")):
            return "Choosing a repeated label needs BACY Voice 4.3 with screen access."
        payload["occurrence"]=occurrence
    reply=await phone("bacy10.phone",payload)
    return str(reply.get("message") or "Tap unconfirmed.")


class GestureGuard:
    """One in-memory guard per voice room, reset on each new user instruction."""
    def __init__(self):
        self.last_turn=None
        self.single=False
        self.repeated=False
        self.sent=set()

    def new_turn(self,turn_id,text):
        if turn_id and turn_id==self.last_turn:
            return
        self.last_turn=turn_id
        self.sent.clear()
        words=re.findall(r"[a-z0-9]+", text.lower())
        self.repeated=bool(set(words)&{"twice","times","double","repeat"})
        self.single=(len(words)<=14 and bool(set(words)&{"tap","click","press","swipe","scroll","slide","flick"})
                     and not set(words)&{"and","then","until","each","after","before"} and not self.repeated)

    def reserve(self,args):
        op=args.get("operation")
        if op not in ("voice_scroll","voice_swipe","screen_tap","target_tap","target_scroll","target_swipe","voice_edit","voice_type"):
            return True
        if op=="screen_tap" and not args.get("label"):
            return True
        if op in ("voice_type","voice_edit"):
            # Keep dictation out of room bookkeeping. Permit focus then type.
            kind=args.get("direction","type")
            key=("edit",kind,hash(args.get("text",args.get("label",""))))
            if key in self.sent and not self.repeated:
                return False
            self.sent.add(key)
            return True
        key=(op,args.get("direction","")," ".join(args.get("label","").casefold().split()),args.get("occurrence",0))
        if self.sent and (self.single or (key in self.sent and not self.repeated)):
            return False
        self.sent.add(key)
        return True
