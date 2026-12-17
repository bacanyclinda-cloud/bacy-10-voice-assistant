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
